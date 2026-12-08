# dotfiles 同步与新机器恢复

两件事：

1. **同步（push）**：每周日 20:00 把本机配置备份到本仓库的 `dotfiles/`，有变动才 commit，并同时推送到 gitee 与 GitHub。
2. **恢复（apply）**：在新机器上把 `dotfiles/` 应用回本机。

映射表 `dotfiles/MAPPING.md` 是**唯一来源**：机器路径 → 仓库路径（相对 `dotfiles/`）。
`file` 复制单文件；`tree` 递归镜像。改同步范围只改那张表，不同步改脚本。

## 新机器恢复

```bash
./automation/setup.sh install          # 一条命令：依赖 → 软件 → dotfiles → 后置
./automation/setup.sh install --dry-run  # 先看会做什么
./automation/setup.sh status             # 版本、文件、dotfiles 对账
./automation/setup.sh update             # 走官方渠道更新
```

当前 `install` 的范围（按勾选结果）：

- FlClash（deb + 手动导入订阅）
- Claude Code（npm + settings + 明文密钥 + 提示音 + 自动更新 + MCP + superpowers）
- VS Code（官方源 + settings/keybindings/snippets + 扩展 + clang-format + Sarasa 字体）
- MarkText（GitHub deb）
- bash / 桌面：`.archer.bashrc`、开机自启、Ptyxis Ctrl+C/V、`.gitconfig`

范围之外的不安装、不改配置。人工步骤（WPS、输入法、微信等）不在本脚本范围。

## 同步方向

```bash
./automation/sync-dotfiles.py             # 本机 → 仓库（cron 使用）
./automation/sync-dotfiles.py --dry-run   # 只打印
./automation/sync-dotfiles.py --apply     # 仓库 → 本机
./automation/sync-dotfiles.py --apply --force  # 覆盖有差异的本机文件
```

- `--apply` 覆盖前把本机文件备份到 `~/.local/state/dotfiles-backup/<时间戳>/`。
- 目标文件与仓库不同且没加 `--force` 时，报告冲突并以退出码 2 结束，不覆盖。
- `tree` 类型 apply 时只增改，不删除本机多余文件。
- 模板文件（`TEMPLATE_PATHS`）在仓库里用 `__HOME__` 占位，apply 时替换为当前 `$HOME`。

## cron

实际安装的行（以 `crontab -l` 为准）：

```cron
0 20 * * 0 /usr/bin/flock -n /tmp/dotfiles-sync.lock /usr/bin/python3 /home/archer/build-my-ubuntu/automation/sync-dotfiles.py 2>&1 | /usr/bin/logger -t dotfiles-sync
```

- 每周日 20:00；`flock` 防止上一次没跑完时重叠。
- 输出进 syslog/journal，用 `journalctl -t dotfiles-sync` 查看。

## 手动验证

```bash
/usr/bin/python3 /home/archer/build-my-ubuntu/automation/sync-dotfiles.py --dry-run
/usr/bin/python3 /home/archer/build-my-ubuntu/automation/sync-dotfiles.py --apply --dry-run
/usr/bin/python3 /home/archer/build-my-ubuntu/automation/sync-dotfiles.py
journalctl -t dotfiles-sync -n 50 --no-pager
```

## 行为

- push 只 `git add` / `commit` `dotfiles/`，不碰其他文档。
- 提交前扫描 token、私钥、带密码 URL；命中则取消本次提交并以退出码 2 结束。
- 提交后由 `post-commit` 钩子推送；`origin` 配置了 gitee + GitHub 两个 pushurl，一条 `git push` 双端同步。脚本再检查一次是否领先上游，失败退出码 3。
  提交保留在本地，下一次运行会重试。
- 源文件缺失时跳过并告警；`tree` 只有在源目录存在时才做镜像删除。

## 已知缺口

- `~/.claude/deepseek.key`（明文密钥）故意不入库；由 `setup.sh install` 交互写入。
- `~/.claude/providers/`、Continue 配置、字体、输入法、`~/.tmux.conf` 不在当前映射范围。
- `/etc/sudoers.d/claude-code-update` 是 root 文件，由 `setup.sh install` 创建。

## 回滚

- 停用 cron：`crontab -e` 删掉 `sync-dotfiles.py` 那一行。
- 恢复 apply 覆盖的文件：从 `~/.local/state/dotfiles-backup/<时间戳>/` 拷回。
- 删除仓库副本：确认后 `git rm -r dotfiles`。
