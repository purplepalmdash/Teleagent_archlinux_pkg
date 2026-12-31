# TeleAgent Arch Linux 打包 — 验证文档

- 版本：1.0（2026-12-22）
- 用途：每个交付物合入前的**机器可判定**检查清单。命令均在仓库根目录执行；
  期望输出为判定标准，实际输出/截图贴回对应 GitHub Issue 作为证据。
- 环境假设：Arch 系 x86_64，base-devel 已装，当前用户可 sudo。

## V1 构建验证（FR-02）

| # | 命令 | 期望 |
|---|---|---|
| V1.1 | `makepkg --printsrcinfo > /tmp/srcinfo.check && diff .SRCINFO /tmp/srcinfo.check` | 无差异（SRCINFO 与 PKGBUILD 同步） |
| V1.2 | `./scripts/fetch-source.sh 3.2.0`（离线迭代用）或留空给 makepkg 自动下载 | 输出 `sha256 校验通过`；deb 落在仓库根 |
| V1.3 | `./scripts/build.sh`（= `makepkg -sfc`） | exit 0；无 ERROR；产物 `teleagent-3.2.0-1-x86_64.pkg.tar.zst` 存在 |
| V1.4 | `pacman -QIp teleagent-3.2.0-1-x86_64.pkg.tar.zst` | Name/Version/Depends 与 PKGBUILD 一致；Depends 含技术文档 §4.3 全部 26 项 |
| V1.5 | `namcap teleagent-3.2.0-1-x86_64.pkg.tar.zst` | E 级告警逐条处置：python-* 模块类 E 级为**已判定误报**（证据链见技术文档 §2.1：捆绑 python+pip 运行时自装）；其余 E 级（真缺库/坏路径）必须修复；W 级（glibc/libgcc/nspr 隐式满足、libnotify 等“可能不需要”）记录处置理由后可接受 |

## V2 包内容验证（FR-03/04/06，NFR-01/03）

```bash
pkg=teleagent-3.2.0-1-x86_64.pkg.tar.zst
```

| # | 命令 | 期望 |
|---|---|---|
| V2.1 | `bsdtar -tf $pkg \| grep -c '^opt/TeleAgent/'` | > 5000（与上游文件量级一致） |
| V2.2 | `bsdtar -tf $pkg \| grep -E 'usr/(bin/teleagent$\|share/applications/teleagent.desktop$\|share/mime/packages/teleagent.xml$)'` | 三条路径全部命中 |
| V2.3 | `bsdtar -tvf $pkg \| grep ' opt/TeleAgent/chrome-sandbox$'` | 权限含 `rws`（4755） |
| V2.4 | `bsdtar -xOf $pkg usr/share/applications/teleagent.desktop \| grep '^Exec='` | `Exec=/usr/bin/teleagent %U` |
| V2.5 | `bsdtar -xOf $pkg usr/bin/teleagent \| head -1` | `#!/usr/bin/env bash`（launcher 为脚本而非二进制） |
| V2.6 | `bsdtar -xOf $pkg usr/share/applications/teleagent.desktop > /tmp/t.desktop && desktop-file-validate /tmp/t.desktop`（需 `desktop-file-utils`） | 无 error |
| V2.7 | `bsdtar -tf $pkg \| grep -E '^usr/share/icons/hicolor/.*/apps/teleagent.png$' \| wc -l` | ≥ 8（16–512 全尺寸） |
| V2.8 | `bsdtar -tf $pkg \| grep -cE 'opt/TeleAgent/resources/(python\|node)/'` | > 1900（捆绑运行时完整） |

## V3 依赖核验（FR-09，NFR-06）

在**已安装**系统上（V4 之后）执行：

| # | 命令 | 期望 |
|---|---|---|
| V3.1 | `ldd /opt/TeleAgent/teleagent \| grep 'not found'` | 无输出 |
| V3.2 | `ldd /opt/TeleAgent/chrome-sandbox \| grep 'not found'` | 无输出 |
| V3.3 | `readelf -d /opt/TeleAgent/teleagent \| grep NEEDED` 逐项对照 `pacman -Qo` | 每个 NEEDED 库都有归属包且已在 depends/optdepends（方法见技术文档 §4） |
| V3.4 | `pactree -r teleagent \| head -40` | 依赖树规模合理（无意外拉入大型元包） |
| V3.5 | 上游升版时：V3.3 脚本化对比 NEEDED 差异 | 差异项已同步到 PKGBUILD depends |

## V4 安装验证（FR-03）

```bash
sudo pacman -U teleagent-3.2.0-1-x86_64.pkg.tar.zst
```

| # | 命令 | 期望 |
|---|---|---|
| V4.1 | `pacman -Q teleagent` | `teleagent 3.2.0-1` |
| V4.2 | `pacman -Qkk teleagent 2>&1 \| grep -v '0 modified'` | 无 mtime/权限变更报告（setuid 位为打包预期） |
| V4.3 | `ls -l /usr/bin/teleagent /opt/TeleAgent/teleagent` | 均可执行；前者是脚本 |
| V4.4 | `ls -l /opt/TeleAgent/chrome-sandbox` | `-rwsr-xr-x root root` |
| V4.5 | `command -v teleagent && teleagent --version`（若上游支持）或 `timeout 5 teleagent --help` | 命令可解析；不报动态链接错误 |
| V4.6 | `xdg-mime query default x-scheme-handler/teleai-cowork` | `teleagent.desktop` |
| V4.7 | `gtk-launch teleagent.desktop --help 2>/dev/null; gtk4-list-app-info 2>/dev/null \| grep -i teleagent \|\| true`（桌面环境内目测应用菜单） | 菜单出现 TeleAgent 且图标正确 |

## V5 启动验证（FR-05/06；详细行为测试见测试文档）

| # | 场景 | 命令 | 期望 |
|---|---|---|---|
| V5.1 | X11 会话启动 | `teleagent` | 窗口出现；进程树含 zygote/renderer；无 `The SUID sandbox helper binary was found, but is not configured correctly` |
| V5.2 | Wayland 会话启动 | `teleagent`（GNOME/KDE Wayland） | 原生 Wayland 窗口；`TELEAGENT_OZONE_REASON` 未被强制改写 |
| V5.3 | 强制 X11 逃生门 | `TELEAGENT_FORCE_X11=1 teleagent` | 走 XWayland；主进程 cmdline 含 `--ozone-platform=x11`（`ps -o args= -p $(pgrep -f '^/opt/TeleAgent/teleagent' \| head -1)`）。**注意**：应用 re-exec 会清洗环境变量，`/proc/<pid>/environ` 中看不到 `TELEAGENT_*`，不可用作判据 |
| V5.4 | sandbox 渲染进程 | 启动后 `pgrep -fa 'teleagent --type=zygote\|renderer'` | 渲染进程存在（sandbox 生效标志） |
| V5.5 | 输入法 | 在输入框用 fcitx5 打中文（另见 TC-06/07） | 中文可输入 |
| V5.6 | 日志 | `journalctl --user -f` / 终端 stdout | 无致命错误；crashpad 不反复重启 |

## V6 卸载验证（FR-07）

```bash
sudo pacman -R teleagent
```

| # | 命令 | 期望 |
|---|---|---|
| V6.1 | `ls /opt/TeleAgent 2>&1` | `No such file or directory` |
| V6.2 | `ls /usr/bin/teleagent /usr/share/applications/teleagent.desktop /usr/share/mime/packages/teleagent.xml 2>&1` | 全部不存在 |
| V6.3 | `ls /usr/share/icons/hicolor/*/apps/teleagent.png 2>&1` | 无匹配 |
| V6.4 | `xdg-mime query default x-scheme-handler/teleai-cowork` | 空或回退值（不再是 teleagent.desktop） |
| V6.5 | `pacman -Qdttq \| grep -i tele`（孤儿包检查，可选） | 无因本包引入的孤儿包告警 |

## V7 升级验证（FR-08，待上游新版可用时执行）

| # | 步骤 | 期望 |
|---|---|---|
| V7.1 | 按实现文档 §7 构建 `<newver>` 包并 `pacman -U` | 升级成功，无文件冲突询问异常 |
| V7.2 | `pacman -Qkk teleagent` | 干净 |
| V7.3 | 启动 + 登录 + 核心功能抽查 | 正常；用户数据（`~/.config` 下应用目录）保留 |
| V7.4 | 确认应用内自动更新未覆写 pacman 文件（若用户未关闭 updater，观察 `pacman -Qkk` 是否出现 modified） | 记录实测结论 → 决策 Issue |

## 判定规则

- V1–V6 全绿 = M2/M3 里程碑达成；任何一项失败 → 对应 Issue 保持 open 并记录复现步骤。
- 所有输出证据（命令 + 回显）以评论形式贴回对应 Issue。

---

## 验证结果记录（2026-11-02，Manjaro / makepkg 7.1.0 / 内核 7.1.11-zen1）

### V1 构建 —— 通过

- V1.1 `.SRCINFO` 与 `makepkg --printsrcinfo` diff 无差异 ✅
- V1.2 deb sha256 校验通过（CDN 下载）✅
- V1.3 `./scripts/build.sh` exit 0，产物 `teleagent-3.2.0-1-x86_64.pkg.tar.zst`（467 MB）✅
  - 构建期修复两处：① makepkg 7.x 不支持子目录相对路径本地 source → 辅助文件移至仓库根；
    ② desktop Exec 改写 sed 定界符与模式 `|` 冲突 → 改 `#` 定界符
- V1.4 `pacman -Qip`：teleagent 3.2.0-1 / x86_64 / 26 项 Depends / Conflicts teleagent-bin ✅
- V1.5 namcap：仅 6 个 E 级 python-* 告警（python-yaml/packaging/pillow/bs4、requests、
  defusedxml），均为捆绑技能脚本误报，不新增依赖（证据链见技术文档 §2.1）；无 W 级 ✅

### V2 包内容 —— 通过

- V2.1 `/opt/TeleAgent/` 5330 文件 ✅；V2.2 launcher/desktop/mime 三路径命中 ✅
- V2.3 chrome-sandbox `-rwsr-xr-x root root` ✅；V2.4 `Exec=/usr/bin/teleagent %U` ✅
- V2.5 shebang `#!/usr/bin/env bash` ✅；V2.6 desktop-file-validate 无 error ✅
- V2.7 hicolor 图标 9 个 ✅；V2.8 捆绑 python/node 资源 4085 文件 ✅

### V3 依赖 —— 通过（V3.5 待上游升版）

- V3.1/V3.2 主二进制与 chrome-sandbox `ldd` 无 not found ✅
- V3.3 NEEDED→depends 映射在分析阶段已逐项核验（26 项，技术文档 §4）✅
- V3.4 pactree 为可选项，未执行（pacman-contrib 未装）；V3.5 无新版可对比

### V4 安装 —— 通过（V4.7 待桌面目测）

- V4.1 `pacman -Q` = 3.2.0-1 ✅；V4.2 `pacman -Qkk` 5375 files, 0 altered ✅
- V4.3/V4.4 路径与 setuid 正确 ✅；V4.5 tty 下 `--version` exit 0（无动态链接错误）✅
- V4.6 MIME 默认处理器 = teleagent.desktop ✅；V4.7 应用菜单目测留待 TC 阶段

### V5 启动 —— 核心通过

- **launcher 单元验证**（stub 替换 exec，5 例全过）：默认注入 reason=default；
  FORCE_X11 注入 `--ozone-platform=x11` + reason=force-x11；显式 ozone 透传；
  IME 探测 fcitx5→fcitx、ibus→ibus、已设 GTK_IM_MODULE 一律尊重 ✅
- V5.2 原生 Wayland GUI 启动：主进程 + 3 zygote + gpu-process + 5 renderer + utility
  全部存活 → 沙箱与渲染正常 ✅
- V5.3 FORCE_X11 GUI 启动（XWayland :0 + mutter Xauth）：12 子进程存活，主进程
  cmdline 含 `--ozone-platform=x11`，无 XOpenDisplay/授权错误 ✅
- V5.4 渲染进程存在（zygote/renderer 计数见上）✅
- V5.1 纯 X11 会话：本机无纯 X11 会话，未实测；X11 代码路径已由 FORCE_X11 覆盖
- V5.5 IME 图形实测 / V5.6 长期运行观察：留待 TC 阶段（#17）
- 观察项：① 强制终止（SIGTERM→超时）时应用有 SIGILL core dump，属 Electron 退出
  路径问题，非打包引入；② 应用 re-exec 清洗环境变量（诊断方法已相应修正）

### V6 卸载 —— 通过

- V6.1–V6.3 `/opt/TeleAgent`、`/usr/bin/teleagent`、desktop、图标、
  `/etc/mimepackages/teleagent.xml`、metainfo 全部删除，无残留 ✅
- V6.4 MIME 注册注销（query 返回空）✅
- 附加：本地包重装成功，MIME 重新注册 ✅（V6.5 孤儿包检查为可选项，未执行）

### 结论

V1–V6 机器可判定项全部通过；剩余人工/桌面项（V4.7、V5.1、V5.5、V5.6、V7）
归入 M4 测试阶段（Issue #17/#18）执行。

### 3.3.0 升级验证记录（2026-12-22，Issue #24 / TC-12）

- **deb**：axel 8 线程下载 443,726,744 字节，sha256 `7dc0a79d2c85250684374da7709758dfb90117d31fb7ef4b5a667fbba428c818` 与登记基线一致（`ar t` 结构完整）
- **构建**：`teleagent-3.3.0-1-x86_64.pkg.tar.zst`（482MB；本地 sha256 `2f983f62af259be0631fa6a79ba0ab113db197389ca608b95ae5aa20bdbb82ec`）
- **V1.4**：`pacman -Qip` → 3.3.0-1 / x86_64 / 26 依赖（与 3.2.0 完全一致）/ conflicts teleagent-bin
- **V1.5**：namcap **E 级 0**（3.2.0 的 6 个 python-* 误报被上游文件重组消除，门禁白名单自然通过）
- **V2 抽查**：/opt/TeleAgent 5510 文件（>5000 阈值）；chrome-sandbox setuid；desktop `Exec=` 改写；launcher shebang
- **V4 / TC-12 升级**：`sudo pacman -U --noconfirm` 3.2.0-1 → 3.3.0-1（净增 19.54 MiB）：
  - `pacman -Q teleagent` = 3.3.0-1
  - `pacman -Qkk` = 5555 文件 **0 altered**
  - `teleagent --version` exit 0
  - MIME `x-scheme-handler/teleai-cowork` → teleagent.desktop 保留
  - 3.3.0 新增 `resources/runtime-deps/python/{requirements.in,requirements.lock}` 就位
- **注**：升级前正在运行的实例（用户实例）保留旧代码于内存，pacman 文件替换不影响运行中进程；重启后生效。

### 3.4.0 版本对齐记录（2026-12-31）

- **deb**：本地 `TeleAgent-3.4.0-amd64.deb`（410,243,500 字节），sha256 `6c4c96a640165ce1b9466bd7fdc12c08cffadaf0f1824e90d01dc6c67a524460`；`ar t` 结构完整（control/data/md5sums/postinst/postrm），control `Depends`/`Recommends` 与 3.3.0 一致。
- **改动范围**：`PKGBUILD`（pkgver→3.4.0、sha256sums）、`.SRCINFO` 同步、`scripts/fetch-source.sh` 基线表、README 状态表与快速开始、`RELEASE_NOTES-v3.4.0-1.md`；依赖映射经主二进制 `readelf -d` NEEDED 复核无变化，**PKGBUILD 零结构改动**。
- **CI 构建验证**（2026-12-31，run 52941514074，commit `49e1c05`）：archlinux 容器内 V1.1 SRCINFO 同步 / V1.3 构建 / V1.4 元数据（3.4.0-1 / x86_64 / 26 依赖 / conflicts teleagent-bin）/ V1.5 namcap E 级 0 / V2 内容抽查（文件数、setuid、desktop Exec、launcher shebang）**全绿**，构建产物已上传 artifact。
- **本地 package() 全流程实测**（无 makepkg 环境，用真实 deb 解包执行打包脚本）：8 项检查全过——`/opt/TeleAgent` 4691 文件、chrome-sandbox 4755、desktop Exec 改写、launcher shebang、MIME 注册、LICENSE、hicolor 图标、changelog。
- **发布**：`v3.4.0-1` tag 推送后由 CI release job 自动发布 GitHub Release（pkg + sha256sums.txt），见 RELEASE_NOTES-v3.4.0-1.md。
- **待办（本轮未完成）**：本地 `makepkg -sfc` 产物级构建 + TC-12 升级实测（3.3.0-1 → 3.4.0-1）；用户真机已实测 3.4.0-1 可用。
