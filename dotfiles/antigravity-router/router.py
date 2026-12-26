#!/usr/bin/python3
"""Local OpenAI-compatible router for Antigravity's Enterprise Gateway mode.

Antigravity sends every model request to one gateway URL with one wire
protocol. This router keeps that protocol fixed to OpenAI Chat Completions and
routes each request by model ID to the configured upstream provider:

  - DeepSeek models -> https://api.deepseek.com/v1
  - Gemini API models -> https://generativelanguage.googleapis.com/v1beta/openai

The model catalog lives in ~/.config/antigravity-router/config.json. Upstream
API keys are never read from that file: they come from environment variables
populated by the ~/.local/bin/antigravity-router launcher, which in turn calls
the existing key helper scripts.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import urlsplit

import requests

DEFAULT_CONFIG_PATH = Path.home() / ".config" / "antigravity-router" / "config.json"
MAX_REQUEST_BYTES = 64 * 1024 * 1024
UPSTREAM_TIMEOUT_SECONDS = (10, 900)
STREAM_CHUNK_SIZE = 8192

_config_lock = threading.Lock()
_config_cache: dict[str, Any] | None = None
_config_mtime: float | None = None
_key_lock = threading.Lock()
_key_cache: dict[str, str] = {}
_missing_key_logged: set[str] = set()


def config_path() -> Path:
    """Return the router config path, honoring AGY_ROUTER_CONFIG for tests."""
    configured = os.environ.get("AGY_ROUTER_CONFIG")
    return Path(configured) if configured else DEFAULT_CONFIG_PATH


def load_config() -> dict[str, Any] | None:
    """Load the router config, reloading it when the file changes on disk."""
    global _config_cache, _config_mtime
    path = config_path()
    try:
        mtime = path.stat().st_mtime
    except OSError as exc:
        print(f"router: cannot stat {path}: {exc}", file=sys.stderr)
        return _config_cache

    with _config_lock:
        if _config_cache is not None and _config_mtime == mtime:
            return _config_cache
        try:
            loaded = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as exc:
            print(f"router: cannot read {path}: {exc}", file=sys.stderr)
            return _config_cache
        _config_cache = loaded
        _config_mtime = mtime
        return loaded


def read_gateway_token(config: dict[str, Any]) -> str:
    """Read the local gateway token that Antigravity must present as Bearer auth."""
    token_file = Path(config.get("token_file", "~/.local/share/antigravity-router/token")).expanduser()
    try:
        token = token_file.read_text(encoding="utf-8").strip()
    except OSError as exc:
        print(f"router: cannot read gateway token from {token_file}: {exc}", file=sys.stderr)
        return ""
    return token


def resolve_api_key(provider_name: str, provider: dict[str, Any]) -> str | None:
    """Resolve an upstream API key from an env var or a key helper script.

    A key that resolves later is picked up without restarting the router: the
    helper is retried on demand until it returns a non-empty key.
    """
    with _key_lock:
        cached = _key_cache.get(provider_name)
        if cached:
            return cached

    env_name = provider.get("api_key_env", "")
    if env_name:
        value = os.environ.get(env_name, "").strip()
        if value:
            with _key_lock:
                _key_cache[provider_name] = value
            return value

    helper = provider.get("key_helper", "")
    if helper:
        helper_path = Path(helper).expanduser()
        if helper_path.is_file():
            try:
                result = subprocess.run(
                    [str(helper_path)],
                    capture_output=True,
                    text=True,
                    timeout=15,
                    check=False,
                )
                value = result.stdout.strip()
                if result.returncode == 0 and value:
                    with _key_lock:
                        _key_cache[provider_name] = value
                    return value
            except (OSError, subprocess.TimeoutExpired) as exc:
                print(f"router: key helper {helper_path} failed: {exc}", file=sys.stderr)

    with _key_lock:
        should_log = provider_name not in _missing_key_logged
        if should_log:
            _missing_key_logged.add(provider_name)
    if should_log:
        print(
            f"router: no API key for provider {provider_name!r}; "
            f"set {env_name or 'its key helper'}",
            file=sys.stderr,
        )
    return None


def find_model(config: dict[str, Any], model_id: str) -> dict[str, Any] | None:
    """Return the catalog entry for a model ID, if configured."""
    for entry in config.get("models", []):
        if entry.get("modelId") == model_id:
            return entry
    return None


def build_openai_models_payload(config: dict[str, Any]) -> dict[str, Any]:
    """Build the /v1/models response from the router catalog."""
    data = []
    for entry in config.get("models", []):
        data.append(
            {
                "id": entry["modelId"],
                "object": "model",
                "created": 0,
                "owned_by": entry.get("upstream", "unknown"),
            }
        )
    return {"object": "list", "data": data}


def normalize_request_body(body: dict[str, Any], entry: dict[str, Any]) -> dict[str, Any]:
    """Apply small compatibility fixes before forwarding a Chat Completions body."""
    normalized = dict(body)
    normalized["model"] = entry.get("upstreamModel", entry["modelId"])

    # DeepSeek rejects stream_options on non-streaming requests (for example,
    # Antigravity's auxiliary web-search call): "stream_options should be set
    # along with stream = true".
    if normalized.get("stream") is not True:
        normalized.pop("stream_options", None)

    return normalized


def write_json_error(handler: BaseHTTPRequestHandler, status: int, message: str, error_type: str) -> None:
    payload = json.dumps({"error": {"message": message, "type": error_type}}).encode("utf-8")
    handler.send_response(status)
    handler.send_header("Content-Type", "application/json")
    handler.send_header("Content-Length", str(len(payload)))
    handler.send_header("Connection", "close")
    handler.end_headers()
    handler.wfile.write(payload)


class RouterHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "antigravity-router/1.0"

    def log_message(self, fmt: str, *args: Any) -> None:
        print(f"router: {self.address_string()} {fmt % args}", file=sys.stderr, flush=True)

    def _is_authorized(self, config: dict[str, Any]) -> bool:
        expected = read_gateway_token(config)
        if not expected:
            return False
        header = self.headers.get("Authorization", "")
        return header == f"Bearer {expected}"

    def _require_auth(self, config: dict[str, Any]) -> bool:
        if self._is_authorized(config):
            return True
        write_json_error(self, 401, "invalid or missing local gateway token", "authentication_error")
        return False

    def do_GET(self) -> None:  # noqa: N802 - BaseHTTPRequestHandler API
        path = urlsplit(self.path).path
        config = load_config()
        if config is None:
            write_json_error(self, 503, "router config is unavailable", "config_error")
            return
        if path == "/health":
            payload = json.dumps({"status": "ok"}).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        if path == "/v1/models":
            if not self._require_auth(config):
                return
            payload = json.dumps(build_openai_models_payload(config)).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        write_json_error(self, 404, f"unknown path {path}", "not_found_error")

    def do_POST(self) -> None:  # noqa: N802 - BaseHTTPRequestHandler API
        path = urlsplit(self.path).path
        if path != "/v1/chat/completions":
            write_json_error(self, 404, f"unknown path {path}", "not_found_error")
            return
        config = load_config()
        if config is None:
            write_json_error(self, 503, "router config is unavailable", "config_error")
            return
        if not self._require_auth(config):
            return

        try:
            content_length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            content_length = 0
        if content_length <= 0 or content_length > MAX_REQUEST_BYTES:
            write_json_error(self, 400, "invalid or missing Content-Length", "invalid_request_error")
            return

        raw_body = self.rfile.read(content_length)
        try:
            body = json.loads(raw_body)
        except json.JSONDecodeError as exc:
            write_json_error(self, 400, f"invalid JSON body: {exc}", "invalid_request_error")
            return
        if not isinstance(body, dict) or not isinstance(body.get("model"), str):
            write_json_error(self, 400, "request body must be an object with a model string", "invalid_request_error")
            return

        model_id = body["model"]
        entry = find_model(config, model_id)
        if entry is None:
            write_json_error(self, 404, f"model {model_id!r} is not configured", "not_found_error")
            return
        provider_name = entry.get("upstream", "")
        provider = config.get("providers", {}).get(provider_name)
        if not isinstance(provider, dict):
            write_json_error(self, 500, f"provider {provider_name!r} is not configured", "config_error")
            return

        api_key = resolve_api_key(provider_name, provider)
        if not api_key:
            write_json_error(
                self,
                503,
                f"API key for provider {provider_name!r} is not available; configure its helper or environment variable",
                "authentication_error",
            )
            return

        upstream_base = str(provider.get("base_url", "")).rstrip("/")
        if not upstream_base:
            write_json_error(self, 500, f"provider {provider_name!r} has no base_url", "config_error")
            return
        upstream_url = upstream_base + "/chat/completions"
        normalized_body = normalize_request_body(body, entry)
        payload = json.dumps(normalized_body).encode("utf-8")

        headers = {
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
            "Accept": "text/event-stream" if normalized_body.get("stream") is True else "application/json",
            "User-Agent": "antigravity-router/1.0",
        }
        for header_name, header_value in (provider.get("headers") or {}).items():
            headers[str(header_name)] = str(header_value)

        started = time.monotonic()
        try:
            upstream = requests.post(
                upstream_url,
                data=payload,
                headers=headers,
                stream=True,
                timeout=UPSTREAM_TIMEOUT_SECONDS,
            )
        except requests.RequestException as exc:
            self.log_message("upstream request for %s failed: %s", model_id, exc)
            write_json_error(self, 502, f"upstream request failed: {exc}", "upstream_error")
            return

        try:
            if body.get("stream") is True:
                self._relay_streaming(upstream, model_id, started)
            else:
                self._relay_buffered(upstream, model_id, started)
        finally:
            upstream.close()

    def _copy_response_headers(self, upstream: requests.Response, include_encoding: bool = False) -> None:
        content_type = upstream.headers.get("Content-Type")
        if content_type:
            self.send_header("Content-Type", content_type)
        if include_encoding:
            encoding = upstream.headers.get("Content-Encoding")
            if encoding:
                self.send_header("Content-Encoding", encoding)

    def _relay_streaming(self, upstream: requests.Response, model_id: str, started: float) -> None:
        self.send_response(upstream.status_code)
        self._copy_response_headers(upstream, include_encoding=False)
        self.send_header("Transfer-Encoding", "chunked")
        self.send_header("Connection", "close")
        self.end_headers()
        total_bytes = 0
        try:
            for chunk in upstream.iter_content(chunk_size=STREAM_CHUNK_SIZE):
                if not chunk:
                    continue
                total_bytes += len(chunk)
                self.wfile.write(f"{len(chunk):X}\r\n".encode("ascii") + chunk + b"\r\n")
                self.wfile.flush()
            self.wfile.write(b"0\r\n\r\n")
            self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            self.log_message(
                "POST /v1/chat/completions model=%s status=%s stream=1 bytes=%d elapsed=%.2fs",
                model_id,
                upstream.status_code,
                total_bytes,
                time.monotonic() - started,
            )

    def _relay_buffered(self, upstream: requests.Response, model_id: str, started: float) -> None:
        content = upstream.content
        self.send_response(upstream.status_code)
        self._copy_response_headers(upstream, include_encoding=False)
        self.send_header("Content-Length", str(len(content)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(content)
        self.log_message(
            "POST /v1/chat/completions model=%s status=%s stream=0 bytes=%d elapsed=%.2fs",
            model_id,
            upstream.status_code,
            len(content),
            time.monotonic() - started,
        )


def main() -> int:
    config = load_config()
    if config is None:
        print("router: config unavailable; exiting", file=sys.stderr)
        return 1
    if not read_gateway_token(config):
        print("router: gateway token file is missing or empty; refusing to start", file=sys.stderr)
        return 1

    listen = config.get("listen", {})
    host = str(listen.get("host", "127.0.0.1"))
    port = int(listen.get("port", 8765))
    server = ThreadingHTTPServer((host, port), RouterHandler)
    server.daemon_threads = True
    print(f"router: listening on http://{host}:{port} with {len(config.get('models', []))} models", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
