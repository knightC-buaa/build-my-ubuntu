#!/usr/bin/env python3
"""本机 dotfiles 与仓库之间的同步。

两个方向：
  默认（push）   把机器上的配置复制到 ~/build-my-ubuntu/dotfiles/，有变动时提交。
  --apply        把仓库里的 dotfiles 应用回本机，覆盖前先备份。

映射表：dotfiles/MAPPING.md（唯一来源）。
调度：crontab 每周日 20:00 执行一次 push，见 automation/README.md。
push 后由仓库的 post-commit 钩子推送；本脚本再检查一次是否领先上游并重试 push。
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
DOTFILES = REPO / "dotfiles"
MAPPING = DOTFILES / "MAPPING.md"
GIT = shutil.which("git") or "/usr/bin/git"
HOME = Path.home()
BACKUP_ROOT = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state")) / "dotfiles-backup"

# 这些仓库文件用 __HOME__ 占位，push 时替换掉本机 $HOME，apply 时再换回来。
# 只放真正含绝对 home 路径的文本文件；脚本里的 $HOME 保持原样。
TEMPLATE_PATHS = {
    "claude/settings.json",
    "vscode/settings.json",
    "user-home/.archer.bashrc",
    "autostart/autostart-dev-apps.desktop",
    "antigravity-plugin/migrated-settings/rules/claude.md",
    "antigravity-plugin/migrated-settings/hooks.json",
    "antigravity-router/config.json",
    "user-local/bin/antigravity-ide",
    "user-local/bin/agy",
    "user-local/bin/antigravity-router",
}

# 只匹配“看起来像真实凭据”的形态，避免把 apiKeyHelper 这类路径误判为密钥。
SECRET_PATTERNS = [
    ("openai/sk", re.compile(r"sk-[A-Za-z0-9]{20,}")),
    ("github/ghp", re.compile(r"ghp_[A-Za-z0-9]{20,}")),
    ("github/fine-grained", re.compile(r"github_pat_[A-Za-z0-9_]{20,}")),
    ("aws/akia", re.compile(r"AKIA[0-9A-Z]{16}")),
    ("slack", re.compile(r"xox[baprs]-[A-Za-z0-9-]{10,}")),
    ("private-key", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
    ("url-userinfo", re.compile(r"://[^/\s:@]+:[^/\s@]+@")),
    (
        "anthropic-token",
        re.compile(r"ANTHROPIC_(?:AUTH_TOKEN|API_KEY)\s*[=:]\s*[\"']?[^\"'\s]{8,}"),
    ),
    ("password", re.compile(r"(?i)\bpass(?:word|wd)\s*[=:]\s*\S+")),
]


def log(message: str) -> None:
    """输出一行日志；cron 会把它交给 logger。"""
    print(message, flush=True)


def die(message: str, code: int = 1) -> None:
    """输出错误并结束进程。"""
    print(f"ERROR: {message}", file=sys.stderr, flush=True)
    raise SystemExit(code)


def git(*args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    """在仓库根执行 git；禁用交互式凭据/主机指纹提示。"""
    env = dict(
        os.environ,
        GIT_TERMINAL_PROMPT="0",
        GIT_SSH_COMMAND="ssh -o BatchMode=yes",
    )
    proc = subprocess.run(
        [GIT, "-C", str(REPO), *args],
        text=True,
        capture_output=True,
        env=env,
    )
    if check and proc.returncode != 0:
        detail = proc.stderr.strip() or proc.stdout.strip()
        raise RuntimeError(f"git {' '.join(args)} 失败: {detail}")
    return proc


def parse_mapping() -> list[tuple[str, Path, Path]]:
    """解析 MAPPING.md 的 Markdown 表，返回 (类型, 机器路径, 仓库路径)。"""
    if not MAPPING.is_file():
        die(f"映射表不存在: {MAPPING}")

    rows: list[tuple[str, Path, Path]] = []
    for line in MAPPING.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line.startswith("|"):
            continue
        cells = [cell.strip() for cell in line.strip("|").split("|")]
        if len(cells) < 3:
            continue
        kind = cells[0].lower()
        if kind not in {"file", "tree"}:
            continue
        machine_path = Path(cells[1]).expanduser()
        relative = Path(cells[2])
        if relative.is_absolute() or ".." in relative.parts:
            die(f"仓库路径必须是 dotfiles/ 下的相对路径: {cells[2]}")
        rows.append((kind, machine_path, DOTFILES / relative))

    if not rows:
        die("映射表没有有效行")
    return rows


def repo_relative(path: Path) -> str:
    """返回仓库内路径的 POSIX 形式，用于匹配 TEMPLATE_PATHS。"""
    return path.relative_to(DOTFILES).as_posix()


def copy_to_repo(source: Path, target: Path) -> None:
    """把机器文件复制到仓库；模板文件把本机 $HOME 换成 __HOME__。"""
    target.parent.mkdir(parents=True, exist_ok=True)
    if repo_relative(target) in TEMPLATE_PATHS:
        text = source.read_text(encoding="utf-8").replace(str(HOME), "__HOME__")
        target.write_text(text, encoding="utf-8")
        shutil.copymode(source, target)
        return
    shutil.copy2(source, target)


def sync_file(source: Path, target: Path, dry_run: bool) -> bool:
    """复制单个文件；源文件缺失时跳过。"""
    if not source.is_file():
        log(f"WARN: 源文件不存在，跳过: {source}")
        return False
    if dry_run:
        log(f"DRY file: {source} -> {target.relative_to(REPO)}")
        return True
    copy_to_repo(source, target)
    return True


def mirror_tree(source: Path, target: Path, dry_run: bool) -> bool:
    """递归镜像目录；源目录缺失时跳过，目标端多余项会被删除。"""
    if not source.is_dir():
        log(f"WARN: 源目录不存在，跳过: {source}")
        return False
    if dry_run:
        log(f"DRY tree: {source} -> {target.relative_to(REPO)}")
        return True

    source_items: set[Path] = {Path(".")}
    for root, dirs, files in os.walk(source):
        root_path = Path(root)
        relative_root = root_path.relative_to(source)
        for name in dirs:
            source_items.add(relative_root / name)
        for name in files:
            source_items.add(relative_root / name)

    target.mkdir(parents=True, exist_ok=True)
    for root, _dirs, files in os.walk(source):
        root_path = Path(root)
        relative_root = root_path.relative_to(source)
        for name in files:
            copy_to_repo(root_path / name, target / relative_root / name)

    # 删除目标端已不存在于源端的文件/目录；深的先删。
    for path in sorted(target.rglob("*"), key=lambda item: len(item.parts), reverse=True):
        relative = path.relative_to(target)
        if relative in source_items:
            continue
        if path.is_symlink() or path.is_file():
            path.unlink()
        elif path.is_dir():
            path.rmdir()
    return True


def rendered_bytes(source: Path) -> bytes:
    """仓库文件的最终内容；模板文件把 __HOME__ 换成当前 $HOME。"""
    if repo_relative(source) in TEMPLATE_PATHS:
        text = source.read_text(encoding="utf-8").replace("__HOME__", str(HOME))
        return text.encode("utf-8")
    return source.read_bytes()


def backup_target(target: Path, backup_dir: Path) -> None:
    """覆盖前把本机文件备份到 ~/.local/state/dotfiles-backup/<时间戳>/。"""
    try:
        relative = target.relative_to(HOME)
    except ValueError:
        relative = Path(target.name)
    destination = backup_dir / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(target, destination)
    log(f"BACKUP: {target} -> {destination}")


def apply_file(
    source: Path, target: Path, dry_run: bool, force: bool, backup_dir: Path
) -> str:
    """把一个仓库文件应用到本机；返回 applied / skip / conflict / missing。"""
    if not source.is_file():
        log(f"WARN: 仓库文件不存在，跳过: {source}")
        return "missing"

    data = rendered_bytes(source)
    exists = target.exists()
    if exists and target.read_bytes() == data:
        return "skip"
    if exists and not force:
        log(f"CONFLICT: {target} 与仓库不同（确认后加 --force 覆盖）")
        return "conflict"
    if dry_run:
        action = "覆盖" if exists else "新建"
        log(f"DRY apply ({action}): {source.relative_to(DOTFILES)} -> {target}")
        return "applied"

    if exists:
        backup_target(target, backup_dir)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
    shutil.copymode(source, target)
    log(f"APPLIED: {source.relative_to(DOTFILES)} -> {target}")
    return "applied"


def apply_tree(
    source: Path, target: Path, dry_run: bool, force: bool, backup_dir: Path
) -> str:
    """把仓库目录应用到本机；只增改，不删除本机多余文件。"""
    if not source.is_dir():
        log(f"WARN: 仓库目录不存在，跳过: {source}")
        return "missing"

    results: list[str] = []
    for path in sorted(source.rglob("*")):
        if path.is_dir():
            continue
        relative = path.relative_to(source)
        results.append(apply_file(path, target / relative, dry_run, force, backup_dir))

    if "conflict" in results:
        return "conflict"
    if "applied" in results:
        return "applied"
    if results:
        return "skip"
    return "missing"


def run_apply(dry_run: bool, force: bool) -> int:
    """仓库 → 本机。"""
    rows = parse_mapping()
    backup_dir = BACKUP_ROOT / datetime.now().strftime("%Y%m%d-%H%M%S")
    conflicts = 0
    counts = {"applied": 0, "skip": 0, "conflict": 0, "missing": 0}

    for kind, machine_path, repo_path in rows:
        if kind == "file":
            result = apply_file(repo_path, machine_path, dry_run, force, backup_dir)
        else:
            result = apply_tree(repo_path, machine_path, dry_run, force, backup_dir)
        counts[result] += 1
        if result == "conflict":
            conflicts += 1

    log(
        "apply 完成: "
        f"应用 {counts['applied']} / 已一致 {counts['skip']} / "
        f"冲突 {counts['conflict']} / 缺失 {counts['missing']}"
    )
    if conflicts:
        die(f"{conflicts} 项与仓库不同，未覆盖；确认后加 --force", 2)
    return 0


def find_secrets() -> list[tuple[str, str, int]]:
    """扫描已暂存的 dotfiles diff；只报告模式和文件，不回显内容。"""
    proc = git("diff", "--cached", "--unified=0", "--", "dotfiles", check=False)
    if proc.returncode != 0:
        die(f"git diff 失败: {proc.stderr.strip() or proc.stdout.strip()}")

    current_file = "?"
    hits: list[tuple[str, str, int]] = []
    for index, line in enumerate(proc.stdout.splitlines(), 1):
        if line.startswith("+++ b/"):
            current_file = line[6:]
            continue
        if not line.startswith("+") or line.startswith("+++"):
            continue
        text = line[1:]
        for name, pattern in SECRET_PATTERNS:
            if pattern.search(text):
                hits.append((name, current_file, index))
                break
    return hits


def push_if_ahead() -> None:
    """若本地领先上游则重试 push；post-commit 钩子通常已经推过。"""
    upstream = git(
        "rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}", check=False
    )
    if upstream.returncode != 0:
        log("INFO: 当前分支没有上游，跳过 push")
        return

    count_proc = git("rev-list", "--count", "@{u}..HEAD", check=False)
    if count_proc.returncode != 0:
        log(f"WARN: 无法读取领先提交数: {count_proc.stderr.strip()}")
        return
    ahead = int(count_proc.stdout.strip() or "0")
    if ahead == 0:
        log("INFO: 已与上游同步")
        return

    log(f"INFO: 本地领先上游 {ahead} 个提交，尝试 push")
    proc = git("push", check=False)
    if proc.returncode != 0:
        detail = proc.stderr.strip() or proc.stdout.strip()
        die(f"push 失败（提交保留在本地，下次重试）: {detail}", 3)


def run_push(dry_run: bool) -> int:
    """本机 → 仓库，并在有变动时提交。"""
    top = git("rev-parse", "--show-toplevel", check=False)
    if top.returncode != 0 or Path(top.stdout.strip()).resolve() != REPO:
        die(f"脚本不在仓库根: {REPO}")

    if git("rev-parse", "-q", "--verify", "MERGE_HEAD", check=False).returncode == 0:
        die("仓库处于 merge 状态，先处理完再同步")
    if git("symbolic-ref", "-q", "HEAD", check=False).returncode != 0:
        die("仓库处于 detached HEAD，先切回分支")

    rows = parse_mapping()
    handled = 0
    for kind, machine_path, repo_path in rows:
        if kind == "file":
            handled += int(sync_file(machine_path, repo_path, dry_run))
        else:
            handled += int(mirror_tree(machine_path, repo_path, dry_run))

    if dry_run:
        log(f"DRY-RUN 完成: {handled}/{len(rows)} 项")
        return 0

    git("add", "--", "dotfiles")
    if git("diff", "--cached", "--quiet", "--", "dotfiles", check=False).returncode == 0:
        log("INFO: dotfiles 无变动")
        push_if_ahead()
        return 0

    hits = find_secrets()
    if hits:
        git("reset", "--quiet", "--", "dotfiles", check=False)
        for name, file_path, index in hits:
            print(
                f"SECRET: {name} in {file_path} (diff line {index})",
                file=sys.stderr,
            )
        die("检测到疑似密钥，已取消本次提交；请先清理源文件或映射", 2)

    stamp = datetime.now().strftime("%Y-%m-%d %H:%M")
    proc = git(
        "commit", "--only", "-m", f"自动同步 dotfiles: {stamp}", "--", "dotfiles",
        check=False,
    )
    if proc.returncode != 0:
        die(f"commit 失败: {proc.stderr.strip() or proc.stdout.strip()}")

    log(f"INFO: 已提交 dotfiles 快照 ({stamp})")
    push_if_ahead()
    return 0


def main() -> int:
    """解析参数并选择同步方向。"""
    parser = argparse.ArgumentParser(description="同步 dotfiles 与 build-my-ubuntu")
    parser.add_argument("--dry-run", action="store_true", help="只打印动作，不复制/提交/推送")
    parser.add_argument("--apply", action="store_true", help="把仓库 dotfiles 应用回本机")
    parser.add_argument("--force", action="store_true", help="apply 时覆盖有差异的本机文件")
    args = parser.parse_args()

    if not (REPO / ".git").exists():
        die(f"不是 git 仓库: {REPO}")

    if args.apply:
        return run_apply(args.dry_run, args.force)

    if args.force:
        die("--force 只能与 --apply 一起用")
    return run_push(args.dry_run)


if __name__ == "__main__":
    raise SystemExit(main())
