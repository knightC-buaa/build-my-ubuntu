# dotfiles 自动同步

每小时把本机bash vscode claude配置同步到本仓库的 `dotfiles/`，有变动才 commit；提交后由仓库的
`post-commit` 钩子 push 到远端。

## 映射表

`dotfiles/MAPPING.md` 是**唯一来源**：机器路径 → 仓库路径（相对 `dotfiles/`）。
`file` 复制单文件；`tree` 递归镜像（源端删除的文件也会从仓库副本删除）。
改同步范围只改那张表，不同步改脚本。

## cron

实际安装的行（以 `crontab -l` 为准）：

```cron
0 * * * * /usr/bin/flock -n /tmp/dotfiles-sync.lock /usr/bin/python3 /home/archer/build-my-ubuntu/automation/sync-dotfiles.py 2>&1 | /usr/bin/logger -t dotfiles-sync
```

- 每小时整点；`flock` 防止上一次没跑完时重叠。
- 输出进 syslog/journal，用 `journalctl -t dotfiles-sync` 查看。
- 手动补装时先备份：`crontab -l > ~/.local/state/crontab-backup-$(date +%Y%m%d-%H%M%S)`，再 `crontab -e`。

## 手动验证

```bash
/usr/bin/python3 /home/archer/build-my-ubuntu/automation/sync-dotfiles.py --dry-run
/usr/bin/python3 /home/archer/build-my-ubuntu/automation/sync-dotfiles.py
journalctl -t dotfiles-sync -n 50 --no-pager
```

## 行为

- 只 `git add` / `commit` `dotfiles/`，不碰其他文档。
- 提交前扫描 token、私钥、带密码 URL；命中则取消本次提交并以退出码 2 结束。
- 提交后由 `post-commit` 钩子推送；脚本再检查一次是否领先上游，失败退出码 3。
  提交保留在本地，下一次运行会重试。
- 源文件缺失时跳过并告警；`tree` 只有在源目录存在时才做镜像删除。
- `--dry-run` 只打印动作，不复制、不提交、不推送。

## 已知缺口

- `dotfiles/claude/settings.json` 的 `apiKeyHelper` 指向 `~/.claude/scripts/deepseek-key`，
  该 helper 不在映射表；恢复时需自行补。
- `update-claude-code.sh` 依赖的 `/etc/sudoers.d/claude-code-update` 是 root 文件，不随仓库同步。

## 回滚

- 停用：`crontab -e` 删掉 `sync-dotfiles.py` 那一行。
- 恢复 crontab：`crontab ~/.local/state/crontab-backup-<时间戳>`。
- 删除仓库副本：确认后 `git rm -r dotfiles`。
