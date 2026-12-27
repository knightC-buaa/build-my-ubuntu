####### Archer's own bashrc-config
# 由 Windows(Git Bash)迁移并适配到 Ubuntu 26.04 —— 2026-10-12
# 本文件是本机个人 bash 配置的唯一权威来源(SSOT),由 ~/.bashrc 末尾 source。
# 逐段取舍与验证方式见 ~/build-my-ubuntu/03-bash-config.md
#
# 相对 Windows 源文件(move-from-windows/.bashrc)的改动:
#   删除  环境识别 + winpty python 别名  —— 本机为原生 Linux,且不启用 python 短名
#   删除  taskkillpid / cmd / myps       —— 依赖 powershell.exe 与 Win32 进程
#   删除  grep/fgrep/egrep/ls/ll/la/l    —— 与系统 .bashrc 已定义的完全重复
#   删除  pypreprocess_script            —— 指向 Windows 路径 /c/Users/...
#   删除  SVN_EDITOR=vim                 —— 本机未装 vim 与 svn
#   保留  conda 4 个别名                 —— 本机暂未装 conda,装上即可用(惰性)
#   保留  HISTTIMEFORMAT / PATH ~/bin / gitgraph / PS1
#   保留  claude-auto                     —— 关闭权限门禁的启动器;经用户明确同意保留
#   新增  never-sleep / normal-sleep       —— 本机独有,切换长任务期间的自动挂起
#   新增  终端按键区(Ctrl+Z 撤销 / tty SUSP 切换)—— 已并入 04-ubuntu-settings.md
#   新增  use-copilot / use-continue / use-basic / use-agy —— 切换 VS Code / Antigravity 的 AI 补全来源
#         见 ~/build-my-ubuntu/05-vscode-settings.md(本机 VS Code 全部内容的归属文档)

alias claude-auto='claude --dangerously-skip-permissions'
# alias claude-mimo='claude-mimo --model opus'

alias topmem='echo "ps -eo pid,%mem,comm --sort=-%mem | head" && echo && ps -eo pid,%mem,comm --sort=-%mem | head'
alias code-bashrc='code /home/archer/.archer.bashrc'
alias agy-ide='antigravity-ide'
# 启动/查看电脑端 agy --hub（供手机 Termux agyhub 隧道访问）
alias agy-hub='(tmux has-session -t agy-hub 2>/dev/null || tmux new-session -d -s agy-hub "/home/archer/.local/bin/agy --hub --hub-port 4400 --add-dir /home/archer/software/config-anti-gravity 2>&1 | tee /tmp/agy-hub-4400.log"); sleep 2; cat /tmp/agy-hub-4400.log'
alias chrome='google-chrome'

#region Conda 环境快捷别名
  # conda activate <environment_name>
  alias cdact='conda activate'
  alias cddact='conda deactivate'
  alias cdlst='conda env list'
  alias cdlst2='conda info --envs'
#endregion

#region Bash 基础配置(历史/路径)
  # history format
  export HISTTIMEFORMAT="%F %T "
  # add ~/bin to PATH
  PATH=$PATH:~/bin/
#endregion

#region Linux 系统专属别名(仅系统 .bashrc 未定义的)
  alias gitgraph='git log --graph --decorate --oneline --simplify-by-decoration'
#endregion

#region 长任务睡眠开关(本机独有;背景见 ~/build-my-ubuntu/04-ubuntu-settings.md)
  # 正常睡眠超时(秒)。normal-sleep 共用此值,改这里即可同时生效
  ARCHER_SLEEP_NORMAL=2400
  # 跑长任务前用:关掉自动挂起。GNOME 按"无输入"判定空闲,不看负载,
  # 否则编译/下载跑着也会被一起挂起。息屏仍 25 分钟,不影响任务继续跑。
  alias never-sleep='gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout 0 && echo "睡眠:永不(息屏仍 25 分钟)"'
  # 跑完恢复
  alias normal-sleep='gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout $ARCHER_SLEEP_NORMAL && echo "睡眠:正常($ARCHER_SLEEP_NORMAL 秒)"'
  # 显示当前睡眠设置
  show_sleep() {
    local timeout
    # 取 gsettings 输出的最后一个字段，避免出现 "uint32 4800" 这种前缀
    timeout=$(gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout | awk '{print $NF}')
    if [ "$timeout" -eq 0 ]; then
        echo "系统不会自动挂起（已禁用）"
    else
        echo "系统会在不活动 ${timeout}s 之后睡眠"
    fi
  }
#endregion

#region 终端按键:Ctrl+Z = 撤销(提示符处)/ 挂起(程序运行时)
  # 背景、取舍与验证见 ~/build-my-ubuntu/04-ubuntu-settings.md
  #
  # 提示符处要让 readline 收到 Ctrl+Z,必须把 tty 的 SUSP 字符关掉 ——
  # 否则 0x1A 会被线路规程直接变成 SIGTSTP,readline 根本看不到它。
  # 命令执行前再把 SUSP 恢复,前台程序(vi / sleep / …)照旧能用 Ctrl+Z 挂起。
  # 两个钩子(刻意不用 `trap DEBUG`:它会和 PROMPT_COMMAND 里的每条命令交错触发):
  #   PROMPT_COMMAND —— 显示提示符之前 → 立即追加历史、关掉 SUSP(必须排在**最后一项**)
  #   PS0            —— 读完命令、执行之前展开 → 恢复 SUSP(VTE 集成也用它)
  # 注:Ctrl+Shift+Z 接不了班 —— 终端对 Ctrl+Z 与 Ctrl+Shift+Z 送同一个字节 0x1A。
  if [[ $- == *i* ]]; then
    # 保留 $? —— PS1 里的 OSC 133;D;$? 靠它向终端报告上一条命令的成败
    _archer_susp_off() { local _r=$?; stty susp undef 2>/dev/null; return $_r; }
    # 每条命令完成后立即追加到历史文件（保留 $?，避免终端被重启/强杀时丢历史）
    _archer_hist_append() { local _r=$?; history -a 2>/dev/null; return $_r; }
    _archer_susp_off
    bind '"\C-z": undo'
    PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }_archer_hist_append; _archer_susp_off"
    PS0='$(stty susp "^Z" 2>/dev/null || :)'"${PS0:-}"
  fi
#endregion

#region VS Code / Antigravity AI 补全来源切换(本机独有)
  # 三个命令改的是 ~/.config/Code/User/settings.json 里一段带标记的配置块,
  # 脚本只替换标记之间的内容,不重写整个文件(那文件里有大量注释和尾随逗号,
  # 任何 JSON 序列化器都会把它们抹掉)。VS Code 监听用户设置文件,
  # 外部改动会即时生效,一般不需要重启窗口。
  #   Antigravity 幽灵文本由 antigravity-ai-mode 控制 ~/.config/Antigravity IDE/User/settings.json
  #   的 editor.inlineSuggest.enabled;VS Code 与 Antigravity 各自独立切换。
  #   省 Copilot 免费额度(2000 次/月)、或嫌 DeepSeek 延迟高  → use-copilot
  #   继续用 Continue + DeepSeek FIM(便宜、不限量、更慢)    → use-continue
  #   刷题:两个 AI 补全和 Antigravity 幽灵文本都关           → use-basic
  #   Antigravity 幽灵补全开                                → use-agy
  # 看当前状态: vscode-ai-mode status / antigravity-ai-mode status
  # 完整背景、参数取舍与验证 → ~/build-my-ubuntu/05-vscode-settings.md
  alias use-copilot='vscode-ai-mode copilot'
  alias use-continue='vscode-ai-mode continue'
  alias use-basic='vscode-ai-mode basic && antigravity-ai-mode basic'
  alias use-agy='antigravity-ai-mode agy'
#endregion

#命令行提示符(PS1)配置
  PS1='${debian_chroot:+($debian_chroot)}\[\033[01;34m\]\u@\[\033[01;32m\]\h\[\033[00m\]:\[\033[01;34m\]\W\$\[\033[00m\] '
####### Archer's own bashrc-config
