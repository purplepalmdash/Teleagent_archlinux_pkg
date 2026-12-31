# TeleAgent Arch Linux 打包 — 技术文档

- 版本：1.0（2026-12-22）
- 分析对象：`TeleAgent-3.2.0-amd64.deb`（sha256 `af9465435276e6f1a69f8781c504e66ef9ef1a880d5399606298f10199b5ac74`，394,738,632 字节）
- 分析环境：Manjaro（Arch 系）x86_64；工具：`ar` / `bsdtar` / `readelf` / `strings` / `pacman -Qo`

## 1. deb 包解剖

### 1.1 归档结构

Debian binary package (format 2.0)，`ar` 归档三个成员：

| 成员 | 内容 |
|---|---|
| `debian-binary` | 格式版本 "2.0" |
| `control.tar.xz` | `control`、`md5sums`、`postinst`、`postrm` |
| `data.tar.xz` | 实际文件树（**xz 压缩**，GNU tar 原生支持，makepkg 环境无需额外工具） |

> 结论：Arch 侧解包只需 `ar x`（binutils，base 自带）+ `tar -xJf`，或 `bsdtar -xf`。
> 不需要 dpkg。

### 1.2 control 元数据

| 字段 | 值 | Arch 侧含义 |
|---|---|---|
| Package | `teleagent` | 沿用为 pkgname |
| Version | `3.2.0-1` | pkgver=3.2.0, pkgrel=1 |
| Architecture | `amd64` | x86_64 |
| Vendor/Maintainer | 中电信人工智能科技（北京）有限公司 | proprietary |
| Homepage | `https://teleai.com.cn` | 产品页 |
| Installed-Size | 1200411 KB（≈1.15 GiB） | 安装后体积 |
| Depends | libgtk-3-0, libnotify4, libnss3, libxss1, libxtst6, xdg-utils, libatspi2.0-0, libuuid1, libsecret-1-0 | 见 §4 映射 |
| Recommends | libappindicator3-1 | → optdepends `libappindicator-gtk3`（AUR） |
| License | `unknown` | 按 proprietary 处理，`license=('custom')` |

### 1.3 data 文件树（5368 个条目）

```
/opt/TeleAgent/                      ← 应用本体（自包含 Electron 应用）
├── teleagent                        ← 主二进制（ELF，Electron 43.1.0 / Chromium 150.0.7871.47）
├── chrome-sandbox                   ← setuid 沙箱助手
├── chrome_crashpad_handler
├── libffmpeg.so libEGL.so libGLESv2.so libvulkan.so.1 libvk_swiftshader.so
├── *.pak（chrome_100/200_percent, resources） icudtl.dat snapshot_blob.bin v8_context_snapshot.bin
├── LICENSE.electron.txt LICENSES.chromium.html
├── locales/
└── resources/
    ├── app.asar + app.asar.unpacked/   （node-pty、node-gyp-build、side-panel 等原生/预打包模块）
    ├── app-update.yml                   （electron-updater generic provider，见 §5.5）
    ├── apparmor-profile                 （Ubuntu 用；Arch 不适用）
    ├── runtimes.version.json            （捆绑运行时清单，见 §2）
    ├── python/                          （捆绑 CPython 3.12.13 + site-packages，1935 个文件）
    ├── node/                            （捆绑 Node.js 24.18.0）
    ├── ripgrep/{linux-x64,linux-arm64,win32-*}/rg
    ├── tools/                           （agent 工具脚本 .ts/.txt）
    └── icon.png
/usr/share/applications/teleagent.desktop
/usr/share/icons/hicolor/{16..512}x{16}/apps/teleagent.png
/usr/share/doc/teleagent/changelog.gz
```

desktop 文件关键行：

```ini
Exec=/opt/TeleAgent/teleagent %U
MimeType=x-scheme-handler/teleai-cowork;
StartupWMClass=teleagent
Categories=Development;
```

> 注意：data 包中**没有** `/usr/share/mime/packages/*.xml`，即 deb 版其实没有正式注册
> `teleai-cowork://` 协议（postinst 只跑了 `update-mime-database`）。本项目补一个
> mime xml（FR-04），属于对上游的**增量修复**，不改上游文件。

### 1.4 维护脚本（postinst / postrm）要点

postinst（root 执行）做了 7 件事，其中与 Arch 相关的移植决策：

| # | 上游行为 | Arch 侧决策 |
|---|---|---|
| 1 | 生成 `/opt/TeleAgent/teleagent-launcher` 包装脚本：aarch64 Mali `libgbm` 缺 `gbm_bo_map` 符号时前置私有目录修复 | **不移植**（x86_64 专属问题；postinst 注释明确"所有 x86_64 机器原样直通"） |
| 2 | launcher 内：Wayland 会话强制 `--ozone-platform=x11`（因麒麟 fcitx4 无 Wayland 输入法协议）；`TELEAGENT_KEEP_WAYLAND=1` 保留原生 | **移植并调整**：Arch 用户多用 fcitx5/ibus（支持 Wayland 协议），默认不强制 X11；提供 `TELEAGENT_FORCE_X11=1` 逃生门；保留 `TELEAGENT_KEEP_WAYLAND` 兼容语义 |
| 3 | launcher 内：按 `XMODIFIERS`/`QT_IM_MODULE` 探测并导出 `GTK_IM_MODULE`（fcitx/fcitx5/ibus） | **原样移植**（对 Arch 同样有效，见 FR-05） |
| 4 | `update-alternatives` 注册 `/usr/bin/teleagent` → launcher | **简化**：Arch 不用 alternatives，直接 `install` launcher 到 `/usr/bin/teleagent` |
| 5 | `chown root:root chrome-sandbox && chmod 4755` | **移植到 package()**：pacman 安装时统一 root:root，打包时 `chmod 4755` 即可（FR-06） |
| 6 | 重写 desktop `Exec=` 指向 launcher | **移植**（NFR-01 允许的唯一上游文件改动） |
| 7 | UOS/麒麟用户桌面放快捷方式、AppArmor profile 安装 | **不移植**（Arch 无此机制；桌面环境由 DE 管理） |

postrm：卸载时清理 launcher、libgbm-compat、AppArmor profile——Arch 侧无对应物
（launcher 在 `/usr/bin` 由 pacman 管理，自动清理）。

## 2. 运行时构成（自包含程度）

`resources/runtimes.version.json`：

```json
{
  "superAgentCode": "v3.2.0-release-...", "superAgentCodeFile": "super-agent-code-linux-x64.tar.gz",
  "ais": "0.0.0-release-...", "aisFile": "teleagent-ais-linux-x64.tar.gz",
  "python": "3.12.13", "pythonDir": "python",
  "node": "24.18.0", "nodeDir": "node"
}
```

- Electron **43.1.0**（Chromium 150.0.7871.47）——从主二进制 `strings` 实测；
- 捆绑 Node 24.18.0、CPython 3.12.13、ripgrep：**应用不依赖系统 node/python**；
- `super-agent-code` / `ais` 为运行时可能拉取的组件包（带校验和），意味着**部分功能需联网**；
- 推论：Arch 打包**不需要** AUR `teleagent-bin` 那一长串 `python-*` 系统依赖。

### 2.1 技能脚本的 Python 依赖（namcap E 级告警处置，2026-12-22 实测）

`namcap` 对产物报 6 个 E 级告警（python-yaml/packaging/pillow/beautifulsoup4/
requests/defusedxml），全部来自 `resources/skills/*/scripts/*.py` 的 import 扫描与
node-gyp 的 pylib。**处置：不增加系统 python-* 依赖，判定为误报**，证据链：

1. 技能脚本 shebang 为 `#!/usr/bin/env python3`，而应用通过 `getPythonCommandDirsFn`
   （app.asar 内实证）+ `runtimes.version.json` 的 `pythonDir` 把捆绑
   `resources/python/bin/`（含 `python3`/`pip`）注入 PATH → env 解析到捆绑解释器；
2. 捆绑 site-packages 仅含 pip 26.0.1，但各技能自带 `requirements.txt`，
   注释明写“安装: pip install -r requirements.txt”——依赖设计为**运行时按需自装**；
3. app.asar 内有“可写白名单内，npm install / pip install --user 不会被拦”的注释，
   证实应用沙箱显式放行 pip 安装；
4. 捆绑 `python3.12` 在本机 `ldd` 无 not found（仅依赖系统 glibc 等基础库）；
5. node-gyp 仅在建原生模块时触发，node-pty 等已带 prebuild，正常路径不走 gyp。

运行时复核项（TC-11 附加）：跑一个依赖 PIL/requests 的技能任务，观察应用是否
自动 pip 安装并成功执行；若失败再评估 optdepends 方案。

## 3. 主二进制动态依赖（实测）

`readelf -d /opt/TeleAgent/teleagent` 的 NEEDED（去系统伪库后 31 项）：

```
libasound.so.2  libatk-1.0.so.0  libatk-bridge-2.0.so.0  libatspi.so.0
libcairo.so.2  libc.so.6  libcups.so.2  libdbus-1.so.3  libdl.so.2  libexpat.so.1
libffmpeg.so(自带)  libgbm.so.1  libgcc_s.so.1  libgio-2.0.so.0  libglib-2.0.so.0
libgobject-2.0.so.0  libgtk-3.so.0  libm.so.6  libnspr4.so  libnss3.so  libnssutil3.so
libpango-1.0.so.0  libpthread.so.0  libsmime3.so  libudev.so.1  libX11.so.6  libxcb.so.1
libXcomposite.so.1  libXdamage.so.1  libXext.so.6  libXfixes.so.3  libxkbcommon.so.0
libXrandr.so.2
```

`chrome-sandbox` 仅需 libc/libpthread（setuid 小程序，无额外依赖）。

## 4. Debian → Arch 依赖映射（全部经 `pacman -Qo` 实测归属）

### 4.1 deb control Depends 映射

| Debian | Arch 包 | 备注 |
|---|---|---|
| libgtk-3-0 | `gtk3` | |
| libnotify4 | `libnotify` | 不在 NEEDED（应用可能 dlopen/子进程用），按 deb 保留 |
| libnss3 | `nss` | NEEDED：libnss3/libnssutil3/libsmime3（+nspr 由 nss 依赖带入） |
| libxss1 | `libxss` | 不在 NEEDED，按 deb 保留（Electron 屏保抑制惯例） |
| libxtst6 | `libxtst` | 不在 NEEDED，按 deb 保留 |
| xdg-utils | `xdg-utils` | 打开 URL/文件 |
| libatspi2.0-0 | `at-spi2-core` | 当前 Arch 中该包同时提供 libatk-1.0、libatk-bridge-2.0、libatspi |
| libuuid1 | `util-linux-libs` | 不在 NEEDED，按 deb 保留 |
| libsecret-1-0 | `libsecret` | 凭据存储（node keyring 类模块），不在 NEEDED，按 deb 保留 |
| libappindicator3-1（Recommends） | `libappindicator-gtk3`（**AUR**） | 仅 optdepends，不进硬依赖（NFR-05） |

### 4.2 NEEDED 补充（deb control 未列全的 Electron 运行时库）

| 库 | Arch 包 |
|---|---|
| libasound.so.2 | `alsa-lib` |
| libcairo.so.2 | `cairo` |
| libcups.so.2 | `libcups`（Arch 已拆分出的 CUPS 客户端库包） |
| libdbus-1.so.3 | `dbus` |
| libexpat.so.1 | `expat` |
| libgbm.so.1 | `mesa`（官方 deb postinst 也证实 DT_NEEDED libgbm.so.1） |
| libgio/glib/gobject | `glib2` |
| libpango-1.0 | `pango` |
| libudev.so.1 | `systemd-libs` |
| libX11/libxcb/libXcomposite/libXdamage/libXext/libXfixes/libXrandr/libxkbcommon | `libx11 libxcb libxcomposite libxdamage libxext libxfixes libxrandr libxkbcommon` |

另加 `hicolor-icon-theme`（图标主题兜底）。

### 4.3 最终 depends 草案

```
alsa-lib at-spi2-core cairo dbus expat glib2 gtk3 libcups libnotify libsecret
libx11 libxcomposite libxdamage libxext libxfixes libxkbcommon libxrandr libxss
libxtst mesa nss pango systemd-libs util-linux-libs xdg-utils hicolor-icon-theme
```

> 维护方法（NFR-06）：上游升版后重跑 `readelf -d` + `ldd`，任何 "not found" 都按 §4.2
> 流程补映射；CI/验证脚本见[验证文档 V3](04-verification.md)。

## 5. 关键技术点与风险

### 5.1 chrome-sandbox 与 user namespaces

Electron 渲染进程沙箱两条路：

1. **setuid root 助手**：`chrome-sandbox` 权限 4755 root:root（官方 deb postinst 的做法）。
   pacman 会保留打包时的 setuid 位（sudo/passwd 同理），**本方案采用它**，与上游行为一致、
   不依赖内核 sysctl。
2. **非特权 user namespaces**：`kernel.unprivileged_userns_clone=1` 时可不设 setuid。
   作为文档化备选（安全偏好用户可 `chmod 755` 去掉 setuid 位）。

### 5.2 libgbm / Mesa

主二进制 DT_NEEDED `libgbm.so.1`（mesa 提供）。上游 postinst 的 Mali 修复只针对
aarch64 麒麟，x86_64 Arch 直接依赖 mesa 即可。风险：mesa soname 滚动——依赖写
`mesa` 而非版本化库名，pacman 会自动跟上。

### 5.3 Wayland / 输入法

- Electron 43 对原生 Wayland 支持成熟；Arch 常见输入法 fcitx5/ibus 均支持
  text-input-v3/wayland 协议，**默认走原生 Wayland**。
- 保留上游 launcher 的 `GTK_IM_MODULE` 探测逻辑（fcitx/fcitx5/ibus），解决
  "界面正常但中文打不进去"一类问题。
- 提供 `TELEAGENT_FORCE_X11=1`（等价上游 Wayland 强制 X11 行为的逃生门），
  以及兼容旧语义的 `TELEAGENT_KEEP_WAYLAND=1`（显式指定 ozone 参数时透传）。
- 测试用例 TC-04/05/06/07 覆盖。

### 5.4 协议处理器 `teleai-cowork://`

deb 未注册 mime（§1.3）。本包增加 `/usr/share/mime/packages/teleagent.xml`
（type 即 `x-scheme-handler/teleai-cowork`），配合 desktop 文件的 `MimeType=` 与
pacman 的 mime/database 触发器完成注册。验证：`xdg-mime query default`（V4）。

### 5.5 自动更新与 pacman 的冲突（开放问题 → 决策 Issue）

`resources/app-update.yml`：generic provider 指向
`https://agent.teleai.com.cn/superCowork/sapi/downloads`，channel=latest。
若应用自更新直接改写 `/opt/TeleAgent`，会与 pacman 管理的文件产生"包外变更"
（`pacman -Qkk` 报警，升级时文件覆盖混乱）。候选策略：

| 方案 | 说明 | 倾向 |
|---|---|---|
| A. 文档告知 + 用户手动关闭应用内更新 | 零改动，符合 NFR-01 | ✅ 本期采用 |
| B. 打包时置空/改写 app-update.yml | 违背 NFR-01（改上游文件），且升版要重做 patch | 否 |
| C. 防火墙/ hosts 屏蔽更新端点 | 侵入用户网络配置 | 否 |

本期：README/文档明示"升级请用 `pacman -U` 新包，建议关闭应用内自动更新"；
正式策略留 M5 决策 Issue 讨论（含应用内是否有开关的实测）。

### 5.6 AppArmor / update-alternatives / 桌面快捷方式

Arch 默认不启用 AppArmor（上游 postinst 本身有 `apparmor_status` 守卫）→ 忽略；
update-alternatives 非 Arch 惯例 → 直接装 launcher；DE 快捷方式由 DE 管理 → 忽略。

## 6. 下载源（实测）

| 端点 | 行为 |
|---|---|
| `https://agent.teleai.com.cn/superCowork/sapi/api/download/redirect/linux-x64` | 302 → 当前最新版（实测 2026-12-22 指向 `packages/3.3.0/TeleAgent-3.3.0-amd64.deb`）；仅支持 GET（HEAD 返回 405） |
| `https://cdn01.teleai.com.cn/packages/<ver>/TeleAgent-<ver>-amd64.deb` | **版本锁定**，PKGBUILD source 采用（实测 3.2.0 存在，Content-Length 与本地包一致 394738632） |
| `.../redirect/linux-arm64` → `packages/<ver>/TeleAgent-<ver>-arm64.deb` | aarch64 备用（本期不构建） |

校验基线：
- 3.2.0 amd64 sha256 = `af9465435276e6f1a69f8781c504e66ef9ef1a880d5399606298f10199b5ac74`
- 3.3.0 amd64 sha256 = `7dc0a79d2c85250684374da7709758dfb90117d31fb7ef4b5a667fbba428c818`（2026-12-22 axel 实测下载后登记，443,726,744 字节）
- 3.4.0 amd64 sha256 = `6c4c96a640165ce1b9466bd7fdc12c08cffadaf0f1824e90d01dc6c67a524460`（本地 deb 实测登记，410,243,500 字节；control Depends/Recommends 与 3.3.0 一致，主二进制 NEEDED 清单复核无变化）

**3.3.0 vs 3.2.0 实测 diff**（Issue #24）：control 仅 Version/Installed-Size 变化（**依赖清单不变**）；postinst 不变；postrm +71 行（卸载时清理 UOS/deepin/麒麟用户桌面快捷方式——信创特定逻辑，Arch 按既定不移植策略不移植）；数据树 5368→5548（+180，全部为 `/opt/TeleAgent/resources/` 内部变更：node-pty prebuilds、ripgrep loong64、runtime-deps 元数据、skills 脚本重组）；runtimes.version.json 不变；desktop 文件不变。结论：**内容级更新，PKGBUILD 零结构改动**（仅 bump pkgver/sha256）。namcap E 级 6→0（3.2.0 的 python-* 误报被上游文件重组消除）。

## 7. 与 AUR `teleagent-bin` 的对比及本项目选型

| 维度 | AUR teleagent-bin（3.1.1，zxp19821005） | 本项目 |
|---|---|---|
| 路线 | 剥离捆绑 Electron/资源，`depends` 系统 `electron43`+`nodejs`+一串 `python-*`，Electron 文件软链 `/usr/lib/electron43` | 自包含：`/opt/TeleAgent` 原样安装，只声明真实 NEEDED 系统库 |
| 优点 | 包体小、复用系统 Electron 安全更新 | 与上游行为 1:1、升版只改 pkgver+sha256、不赌系统 Electron 与捆绑版 ABI 一致 |
| 缺点 | 系统 Electron 大版本必须与捆绑版匹配；python 依赖链长且易碎 | 包体 ~1.2GB；不共享系统库更新 |
| 冲突 | 两者都占 `/usr/bin/teleagent` 与同名 desktop → 本包 `conflicts=('teleagent-bin')` | |

**选型结论：自包含路线**。理由：官方 deb 的 postinst/launcher 逻辑、捆绑运行时、
`runtimes.version.json` 组件下载都围绕自包含布局设计；自包含包装移植成本最低、
与上游语义偏差最小，符合 NFR-01/NFR-03。

## 8. 参考资料

- 产品页：<https://www.teleai.com.cn/product/TeleAgent> · 下载站：<https://ta.teleai.com.cn/>
- 官方许可条款：<https://www.teleai.com.cn/doc/xewi3C5y15p87wcRIKfH/GJet9K8NKJrIKnz1hYuK>
- 官方更新日志：<https://www.teleai.com.cn/doc/YMP2z8La01W7T5qIHEww/vl1kQ5tUwikhl5urqiuD>
- AUR 参考包：<https://aur.archlinux.org/packages/teleagent-bin>
- Arch 打包规范：<https://wiki.archlinux.org/title/Creating_packages> · PKGBUILD  man
