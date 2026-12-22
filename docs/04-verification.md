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
| V5.3 | 强制 X11 逃生门 | `TELEAGENT_FORCE_X11=1 teleagent` | 走 XWayland；`cat /proc/$(pgrep -f 'TeleAgent/teleagent' \| head -1)/environ \| tr '\0' '\n' \| grep TELEAGENT_OZONE_REASON` 输出 `force-x11` |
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
