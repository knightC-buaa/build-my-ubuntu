# 输入法(历史):ibus-rime + 雾凇拼音

> ⚠️ **2026-10-27 起本文是历史记录。** 主输入法已从 ibus-rime 切到 fcitx5-rime(唯一输入法),rime-ice 配置已复制到 `~/.local/share/fcitx5/rime/`;当前状态、语音热键、备份与回滚见 [11-voice-input.md](11-voice-input.md)。
> 旧内容保留,因为 `~/.config/ibus/rime/` 仍在,随时可按 11 号文档回滚。
>
> **状态(历史):已配置(2026-10-13)。** 本文是**执行记录** —— 为什么选 ibus 而不是 fcitx5、怎么装的、怎么回滚。
> **装了哪些包、版本号**归 [02-install-software.md](02-install-software.md) §四(SSOT);**配置现状以 `~/.config/ibus/rime/` 与 `gsettings` 实际值为准。**

---

## 一、需求与结论

| # | 需求 | 结论 |
|---|---|---|
| 1 | 「雾凇拼音」 | ✅ 用 **`iDvel/rime-ice`** |
| 2 | 原话是「**fcitx5-rime** + 雾凇拼音」 | ⚠️ **改走 `ibus-rime`** —— 理由见 §二 |

---

## 二、为什么是 ibus-rime 而不是 fcitx5-rime

开工时以为「加个输入法」,实测下来是**框架二选一**:

1. **本机实际跑的是 ibus** —— `QT_IM_MODULE=ibus`、`XMODIFIERS=@im=ibus`;`fcitx5` 包虽装了却**从未运行过**,零用户配置。
2. **本机 im-config 在 Wayland 下是失效的**(关键发现):
   - `/etc/profile.d/im-config_wayland.sh` 的**执行体整段被注释掉**,只剩 source 初始化;
   - `/etc/xdg/autostart/im-launch.desktop` 的 `Exec=` 是 **`/usr/bin/true`**(空操作);
   - → `im-config -n fcitx5` 在这台机器上**很可能不产生任何效果**,`GTK_IM_MODULE` 等得自己接管。
3. `/etc/default/im-config` 写着 **`DESKTOP_SETUP_IBUS="GNOME"`** —— Ubuntu 是**故意**让 GNOME 走 ibus 的(`IM_CONFIG_PREFERRED_RULE` 里的 fcitx5 偏好对 GNOME 明确排除)。

**代价(选 ibus 换来的)**:候选窗是 GNOME 自带的,雾凇的**皮肤/排版不出现**。
词典、语言模型、简繁、emoji、日期等**引擎功能与 fcitx5 完全一致** —— 差别只在外观。

---

## 三、安装过程(可复现)

```bash
# 1. 装引擎(提权走 pkexec,本机 sudo 是 sudo-rs,见 99-TODO.md §四)
pkexec apt-get install -y ibus-rime

# 2. 取雾凇词库
#    ⚠️ 必须绕过 git 里的代理:该配置指向 FlClash(127.0.0.1:7890),
#       重启后 FlClash 核心若没点「播放」,clone 会直接失败(详见 §六.1)
git -c 'http.https://github.com/.proxy=' \
    -c 'https.https://github.com/.proxy=' \
    clone --depth 1 https://github.com/iDvel/rime-ice.git /tmp/rime-ice-src

# 3. 落位到 ibus 的用户目录,严格按仓库自带的 recipe.yaml 清单(26 项)
#    目录: cn_dicts/ en_dicts/ opencc/ lua/ build/.gitkeep
#    文件: default.yaml rime_ice.* t9.schema.yaml double_pinyin*.schema.yaml
#          melt_eng.* radical_pinyin.* symbols_*.yaml squirrel.yaml weasel.yaml
#          custom_phrase.txt
DEST=~/.config/ibus/rime

# 4. 预编译词典
rime_deployer --build "$DEST"

# 5. 注册为 GNOME 输入源(**保留**原有的智能拼音)
gsettings set org.gnome.desktop.input-sources sources \
  "[('xkb', 'cn'), ('ibus', 'libpinyin'), ('ibus', 'rime')]"

# 6. 重启 ibus 让引擎注册
ibus restart
```

> **3 的清单不是猜的** —— rime-ice 仓库自带 `recipe.yaml`(`Rx: all`),`install_files` 逐项列明该拷什么。
> 别整仓库拷,`others/`(plum 用)、`.git/` 都不需要。

**占用**:`~/.config/ibus/rime/` 约 **123 MB**(词库 49 M + `build/` 编译产物 74 M),都在 `/home`。
**底座不用装**:`librime1t64`、`librime-plugin-lua` / `-octagram` / `-charcode`、`rime-data-*` 系统本来就带。

---

## 四、验证(做了什么、看到什么)

| 检查 | 结果 |
|---|---|
| 编译 | `rime_deployer --build` → **`finished updating schemas: 11 success, 0 failure`** |
| 产物 | `build/rime_ice.table.bin` **60 MB**、`rime_ice.prism.bin`、`rime_ice.reverse.bin` 均生成 |
| 引擎注册 | `ibus list-engine` → **`rime - Rime`** |
| 实机加载 | `ibus engine rime` 后日志确认:`dictionary.cc: loading dictionary 'rime_ice'` + `table.cc: loading table file …/rime_ice.table.bin` + `prism.cc: loading prism file …` |
| 错误日志 | **E 级 0 条**(`/tmp/rime.ibus.*` / `rime.tools.*`) |
| **实机打字** | ✅ **你已实测确认**(2026-10-13)—— 原话:「**确实比以前的输入法更好用了**」 |

> ⚠️ **日志里的噪音别当故障**:`nonexistent config file '…/build/*.yaml'`(rime 先查 `build/`、再回落用户目录的正常行为)、
> `duplicate word definition '(词)'`(词库去重)、`circular dependencies detected in melt_eng/radical_pinyin.schema`(W 级,**没挡住编译**)。

---

## 五、按键速查

> ⚠️ **2026-10-13 起 GNOME 输入源只剩 `rime` 一个**(`mru-sources` 里还留着 `libpinyin` / `xkb cn` 的旧痕迹)。
> 所以 **`Super` + `空格` 已经没有东西可切** —— 中英切换只能走 rime 内部。想要"英文兜底"见 §六.5。

| 用途 | 键 |
|---|---|
| 中英切换 | **轻敲 `左 Shift` 或 `右 Shift`**(2026-10-13 起两者一致;原右 Shift 是 `noop`,按了毫无反应),`CapsLock` 亦可 |
| 方案选单(全拼 / 双拼 / 九键…) | **`Control+Alt+space`**(2026-10-15 起)—— 原 `Ctrl+反引号` / F4 已失效 → §六.7 |
| 中英标点切换 | `Ctrl+Shift+3`(**默认已改为英文标点**,见下) |
| 简繁切换 | `Ctrl+Shift+4` |
| 翻页 | `-` / `=` |
| 以词定字 | `[` / `]` |

> **Shift 必须"轻敲"**:librime ≥ 1.14 的修饰键切换在**松开**时判定,要求这一下没搭配别的键、且间隔 < 500ms。
> 按住 Shift、`Shift+字母`、`Shift+方向键` 都不触发切换(`Shift+回车` 仍是上屏)。
> **标点**:`ascii_punct` 已由 `rime_ice.custom.yaml` 改成默认开启 —— 中文输入下也直接出半角英文标点;
> `Ctrl+Shift+3` 可临时切回中文标点(该开关在 `switcher/save_options` 里,切过一次会被记住)。
> 候选词个数默认 **5**,改 `~/.config/ibus/rime/default.yaml` 的 `menu.page_size`。
> 上游文件(`default.yaml` / `*.schema.yaml` / `custom_phrase.txt`)**只读不改**,要覆盖就写 `*.custom.yaml`(见 §九)。

---

## 六、坑与已知事项

1. **git 的 github 代理指向 FlClash,而它重启后未必在跑。**
   git 全局配置里有 `http.https://github.com/.proxy=http://127.0.0.1:7890`;重启后 FlClash 核心若没点「播放」,7890 不监听 → clone 报 `Failed to connect ... via 127.0.0.1`。
   
   ​	我修改了FlClash设置 下次可能就会开机自启+自动开启代理了
   
   **github 本身直连可用**,加 `-c 'http.https://github.com/.proxy='` 绕过即可(见 §三 步骤 2)。
   
2. **第一次在 ibus 里切到 rime,会触发一次完整部署 —— 别急着切走。**
   实测切太快(4 秒)那次部署没收尾;`rime_deployer --build` 重跑一次才干净。**看见 `finished updating schemas` 才算完。**

3. **GNOME 右上角若没出现 Rime**:重新登录一次即可(重登是安全的,注意 `usermod -aG` 那种加组才需要重启,见 [99-TODO.md](99-TODO.md) §四)。

4. **`squirrel.yaml` / `weasel.yaml` 是 macOS/Windows 前端的皮肤配置**,在 ibus 下无用但无害 —— 按官方清单照拷,保持与上游一致。

5. **把 GNOME 输入源精简成一个后,`Super+空格` 就废了(2026-10-13)。**
   原先"切英文"其实是靠在这几个源之间切:`rime` / `libpinyin` / `xkb cn`(见 §三 步骤 5)。
   只剩 `rime` 之后,英文只能走 rime 内部的 `ascii_mode`,代价是**没有兜底** —— rime 正在部署或抽风时打不出英文。
   想要兜底就把纯键盘源加回来:`gsettings set org.gnome.desktop.input-sources sources "[('xkb','us'),('ibus','rime')]"`。

6. **雾凇默认里 Shift 不是"中英切换键"。** 上游 README 只说"见 `default.yaml` 里 `ascii_composer` 的注释"。
   上游原值:左 Shift `commit_code`(上屏编码 + 切西文)、**右 Shift `noop`**、`CapsLock` `clear`。
   `commit_code` 与 `clear` 在 librime 里都是**双向切换**,区别只是切换前"上屏编码"还是"丢弃编码"。
   (本文 §五 原先写成"中英切换 = 左 Shift",是错的,2026-10-13 已改。)

7. **rime 的键名是 X11 keysym 名 —— 区分大小写,而且不是"你按的那个字符"。**(2026-10-15 踩)
   把 `switcher/hotkeys` 写成 `Control+Alt+Space`(**大写 S**)**不会**报部署错误,但**静默失效**:
   只往 rime 日志里留一条 **`key_event.cc:77] parse error: unrecognized key 'Space'`**,该热键等于没配。

   **依据(读源码确认)**:`key_event.cc:75` 调 `RimeGetKeycodeByName()`,后者(`key_table.cc:2026`)是
   `strcmp(name, key_names + p->offset)` —— **精确匹配、区分大小写**。把 librime 的 `key_names` 表整个解出来,
   1306 个键名里**只有小写 `space`**,没有 `Space`(grep 到的 `Space\0` 是 `KP_Space\0` 的子串,不是独立键名)。
   同理 **`,` 也不是合法键名** —— 该写 `comma`(那天日志里另一条 `unrecognized key ','` 就是这么来的)。

   > ⚠️ **调完必须去看 `/tmp/rime.ibus.ERROR`** —— 这类错误**不出现在 `rime_deployer` 的输出里**,
   > 部署照样 exit 0、`build/default.yaml` 照样把那个名字原样写进去,只有日志会告诉你它没被认出来。
   >
   > ⚠️ **但"日志里没有新报错"≠"解析成功" —— 还得先确认引擎真的重载过**(见 §9.1 的警告)。
   > 2026-10-15 我就差点栽在这:CLI 部署后日志干干净净,可那是因为**引擎压根没重读**;
   > 直到点「部署」触发重载,才分得清是"解析成功"还是"没被执行"。

   **改的原因**:上游默认的 `Control+grave` 会**吃掉 VS Code 打开终端的快捷键**,所以整段换掉。
   `Control+Shift+grave` 同理(VS Code 的新建终端),也别用。
   **另外两个看着顺眼、实际有主的键**:`Control+space` / `<Super>space` 是 **ibus 自己的切换输入法 trigger**
   (`org.freedesktop.ibus.general.hotkey`),会被 ibus 先截走 —— 别选。

---

## 七、回滚

```bash
rm -rf ~/.config/ibus/rime                                    # 词库 + 编译产物
gsettings set org.gnome.desktop.input-sources sources \
  "[('xkb', 'cn'), ('ibus', 'libpinyin')]"                    # 输入源还原(旧值)
pkexec apt-get remove -y ibus-rime                            # 引擎
```

> 底座包(`librime*` / `rime-data-*`)**是系统自带的,不要动**。智能拼音(`ibus-libpinyin`)自始至终保留,
> 回滚后中文输入不受影响。

---

## 八、升级雾凇

词库更新 = 重拉仓库 + 重跑步骤 3–4。克隆源留在 `/tmp/rime-ice-src/`(重启即失),`recipe.yaml` 的清单可直接复用。

> ⚠️ 步骤 3 的清单(`recipe.yaml` 的 `install_files`,33 项)会**连 `custom_phrase.txt` 一起覆盖**掉;
> 但**不会动** `*.custom.yaml` —— 本地改动一律收在 `*.custom.yaml` 里(见 §九),升级才是安全的。

---

## 九、本地覆盖与加词库

### 9.1 本地覆盖只走 `*.custom.yaml`

改动一律不碰上游文件,写同名补丁文件。部署日志会明确记下它被挂上:`auto-patch default:/__patch: default.custom:/patch?`

| 文件 | 覆盖对象 | 当前内容 |
|---|---|---|
| `default.custom.yaml` | `default.yaml` | ① 右 Shift 与左 Shift 对齐:`ascii_composer/switch_key/Shift_R: commit_code`(10-13)② 方案选单热键:`switcher/hotkeys: [Control+Alt+space]`(10-15,⚠️ **整段覆盖**,上游的 F4 / `Ctrl+反引号` 全没了 —— 见 §六.7) |
| `rime_ice.custom.yaml` | `rime_ice.schema.yaml` | 中文状态下也用英文标点:`switches/@1/reset: 1`(`@1` 即 `ascii_punct`) |

> ⚠️ **改完 `*.custom.yaml` 后,光跑 `rime_deployer --build` 不生效。**(2026-10-15 实测确认)
>
> 实测:直接 `rime_deployer --build ~/.config/ibus/rime` → 产物**确实重生**、它自己的日志也报
> `finished updating schemas: 11 success` + `write: var/last_build_time`,
> **但运行中的 `ibus-engine-rime` 毫无反应** —— 那段时间引擎日志里**一条记录都没有**。
>
> **必须让 rime 自己部署**:在 ibus-rime 的菜单里点 **「部署」**。那样引擎会**自己 fork 一个部署进程**,
> 把组件重新注册(`registry.cc:16] replacing previously registered component`),随后才
> `engine.cc:72] starting engine.` 真正重读配置。
>
> **依据**:引擎(pid 4922,开机起常驻)今天所有 `starting engine.` 的时刻是
> `06:14:38(开机)` / `01:42:59` / `01:43:38` / `01:47:36` / `01:49:35` / **`02:09:23`** ——
> **02:06 那次 CLI 部署完全不在列**。`01:4x` 那几次则是当天早些时候点「部署」留下的。
>
> 文档 §三 步骤 6 与 §九 9.4 早就带了 `&& ibus restart`,那个就是干这个用的
> (重启 ibus 守护进程 → 引擎进程换代 → 重读配置;**本次未单独复验**)。
>
> 💡 **副产品**:引擎日志里 `starting engine.` 出现的时刻,就是"配置真正被重读"的时刻 ——
> 拿它当标尺,能一眼看出某次部署到底有没有生效。

> 路径写法 `a/b/c: 值` 定位到深层字段 —— **只补深层路径,别整段重写**(整段会盖掉同级其他值)。
> 例:`ascii_composer/switch_key/Shift_R` 只动一个键,CapsLock / Control 的设置不受影响。

### 9.2 加词的三种做法

| 想加什么 | 放哪 | 是否要改上游文件 |
|---|---|---|
| 邮箱、姓名、公司名、常用符号串 | `custom_phrase.txt`(Tab 分隔:`词汇<Tab>编码<Tab>权重`) | 改上游文件会被升级覆盖;想避开设 §9.3 |
| 生僻字(上游自带大字表) | `rime_ice.dict.yaml` 的 `import_tables` 里把 `cn_dicts/41448` 那行取消注释(文件已随仓库拷来,387 KB) | **要** |
| 第三方 / 专业词库(需 `*.dict.yaml` 格式) | 丢进 `~/.config/ibus/rime/`,在 `rime_ice.dict.yaml` 的 `import_tables` 末尾加一行(上游已在那写了挂载示例注释) | **要** —— 已做:THUOCL 11 类,见 §9.4 |

> ⚠️ **`*.dict.yaml` 不支持 `*.custom.yaml` 补丁** —— 实测部署日志里 `auto-patch` 的资源清单只有
> `default` + 各 `*.schema` + `symbols_v` / `symbols_caps_v`,**没有 dict**。所以加词库这步绕不开改上游 `rime_ice.dict.yaml`,
> 升级雾凇时要手工再合一次。
> 加完必须重新部署(`rime_deployer --build ~/.config/ibus/rime`);大词库会明显拉长部署时间(`tencent` 词库上游也这么提醒)。

### 9.3 让自定义短语不被升级覆盖(可选)

`custom_phrase.txt` 在 `install_files` 里,升级会被冲掉。上游 README 给的替代法:另建 `custom_phrase_user.txt`,再指过去 ——

```yaml
# rime_ice.custom.yaml
patch:
  "switches/@1/reset": 1
  custom_phrase/user_dict: custom_phrase_user   # 对应 custom_phrase_user.txt
```

代价:上游那份示例条目(37 条,含它固定的 Amazon 等)不再生效,要用就自己抄过去。

### 9.4 已挂载的第三方词库:THUOCL 11 类(2026-10-13)

[THUOCL](https://github.com/thunlp/THUOCL)(清华开放中文词库)11 个领域,转成 rime 两列词库挂进 `rime_ice`:

| 领域 | 生成的文件 | 条数 | 权重上限 |
|---|---|---|---|
| 信息技术 | `thuocl_it.dict.yaml` | 12,854(已剔除 3,145 条含字母/符号的) | 1000 |
| 医学 | `thuocl_medical.dict.yaml` | 18,749 | 1000 |
| 法律 | `thuocl_law.dict.yaml` | 9,895 | 1000 |
| 财经 | `thuocl_caijing.dict.yaml` | 3,830 | 1000 |
| 汽车 | `thuocl_car.dict.yaml` | 1,752 | 1000 |
| 动物 | `thuocl_animal.dict.yaml` | 17,285 | 1000 |
| 饮食 | `thuocl_food.dict.yaml` | 8,973 | 1000 |
| 成语 | `thuocl_chengyu.dict.yaml` | 8,519 | 800 |
| 诗词 | `thuocl_poem.dict.yaml` | 13,703 | 500 |
| 历史名人 | `thuocl_lishimingren.dict.yaml` | 13,658 | 100 |
| 地名 | `thuocl_diming.dict.yaml` | 44,802 | 100 |
| **合计** | 11 个文件,放**配置目录根** | **154,020** | |

**为什么只有「词 + 权重」两列、不写拼音**:librime 对缺拼音列的词条会**按方案字表自动注音** ——
实测 `cn_dicts/tencent.dict.yaml` 的 `一个便当<TAB>100` 编译后是 `一个便当<TAB>yi ge bian dang<TAB>100`。
所以整个流程**不需要 pypinyin / scel2rime / imewlconverter 之类的新依赖**。

**重新生成**(脚本 `~/.local/bin/thuocl2rime`,纯标准库;用法见脚本头部 docstring):

```bash
# 1. 下源文件(11 个 txt,共约 3 MB)
mkdir -p /tmp/thuocl-src && cd /tmp/thuocl-src
for n in IT medical law caijing car poem chengyu lishimingren diming food animal; do
  curl -sSfL -o "$n.txt" "https://raw.githubusercontent.com/thunlp/THUOCL/master/data/THUOCL_$n.txt"
done
# 2. 转成 thuocl_*.dict.yaml(兼容 CR 行尾与 BOM —— 上游 diming.txt 两者都占)
python3 -I ~/.local/bin/thuocl2rime /tmp/thuocl-src ~/.config/ibus/rime
# 3. 把 11 行挂进 rime_ice.dict.yaml 的 import_tables(脚本不改上游文件,须手工)
# 4. 重新部署
rime_deployer --build ~/.config/ibus/rime && ibus restart
```

**升级雾凇后要补的那 11 行**(见下面 ⚠️ —— `rime_ice.dict.yaml` 是上游文件,升级会被整体覆盖;补进它的 `import_tables:` 末尾即可,顺序放在最后):

```yaml
  - thuocl_it
  - thuocl_medical
  - thuocl_law
  - thuocl_caijing
  - thuocl_car
  - thuocl_chengyu
  - thuocl_poem
  - thuocl_animal
  - thuocl_food
  - thuocl_lishimingren
  - thuocl_diming
```

**实测结果与两个坑**:

| 项 | 结果 |
|---|---|
| 部署 | exit **0**;`build/rime_ice.table.bin` **60.6 MB → 64.0 MB** |
| 抽查验证 | 反编译产物里查 THUOCL 独有的词,均带自动注音与设定权重:目鱼 `mu yu 743`、内存泄露 `nei cun xie lou 724`、天将降大任于斯人也 `tian jiang jiang da ren yu si ren ye 305` |
| **实机确认** | ✅ **2026-10-13 你实测**:左右 `Shift` 都能切中英;中文下 `;` `,` `.` 出半角;`neicunxielou` / `yinglinengli` 都有候选 |
| ⚠️ **重合度极高** | 雾凇现有词库(主要是 `tencent` 的 **188 万条**)已覆盖 THUOCL 的 **93%**:154,020 条里**真正新增只有 10,702 条** |
| ⚠️ 生僻字注不出音 | **2,007 条**被跳过(E 级 `Encode failure`,如 `周家硷镇` `者竜乡` `荜茇` `射倖合同`)—— 字表里没这些字,属预期,**不影响部署** |

> 所以这次实际到手的新词 ≈ **9,563 条**(10,702 减去注不出音的)。
> 重复导入**不改变**原有词的权重(它们排在 `import_tables` 最后,上游注释:最上面的权重生效),
> 但会给已有多音字词多注一个自动读音 —— 上游 `tencent` 词库本身也是同一套做法,故未特殊处理。
> 嫌冗余就只留真正新增多的几类:地名 4,426 / 历史名人 2,981 / 动物 588 / 法律 516。
>
> **写法辨别**(别把功劳记错,同一编码下几种写法会一起出现在候选里):
> `内存泄漏` / `盈利能力` 是 `cn_dicts/base` 原有的;`内存泄露`(仅 `thuocl_it`)、`赢利能力`(仅 `thuocl_law`)才是这次新加的。

**为什么放配置目录根、不放 `cn_dicts/`**:§八 说过 `install_files` 里有 `cn_dicts/*.*`,放进去升级就被覆盖。
> ⚠️ 但 `rime_ice.dict.yaml` 里那 11 行**改的是上游文件**,升级雾凇后会丢 —— 重跑上面第 3 步即可。
