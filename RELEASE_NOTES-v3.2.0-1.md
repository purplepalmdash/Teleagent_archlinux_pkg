# TeleAgent 3.2.0-1 for Arch Linux

星辰超级智能体桌面版（TeleAgent）的**首个原生 Arch Linux pacman 包**。官方仅分发 `.deb`（信创 Kylin/UOS），本项目将其移植为 Arch 系发行版（Arch / Manjaro 等）的原生包。

## 安装

```bash
git clone https://github.com/purplepalmdash/Teleagent_archlinux_pkg.git
cd Teleagent_archlinux_pkg
./scripts/build.sh        # 从官方 CDN 下载 deb + sha256 校验 + makepkg 构建
sudo pacman -U teleagent-3.2.0-1-x86_64.pkg.tar.zst
```

也可直接下载 CI 产物（Actions → 最近 green run → Artifacts，保留 14 天）。

## 特性

- **自包含**：保留上游 `/opt/TeleAgent` 布局与内置 Electron 43 / Chromium 150 / Node 24 / CPython 3.12 运行时，不修改任何上游二进制
- **启动器**（`/usr/bin/teleagent`）：
  - fcitx5 / ibus 输入法环境变量注入
  - 默认原生 Wayland；`TELEAGENT_FORCE_X11=1` 强制 XWayland；显式 `--ozone-platform*` 透传
- **`teleai-cowork://` 协议注册**：登录回调依赖此 deeplink（上游 deb 未注册，本项目修复）
- **chrome-sandbox** setuid 4755（与上游 deb postinst 一致）
- **CI 门禁**：每次 push 自动执行 V1.1–V1.6（SRCINFO 同步 / sha256 / 构建 / 元数据 / namcap / 安装抽查）

## 验证摘要

- V1–V6 全绿：sha256 校验、`pacman -Qip`（26 依赖）、5330 文件、`pacman -Qkk` 0 altered、卸载无残留、Wayland/X11 双模式 GUI 启动、中文输入（fcitx5）、登录（deeplink 回调实证）
- P0 测试 7/7 PASS；namcap 0 个有效告警（6 个 E 级 python-* 为已证实误报）

## 已知限制与说明

- **自动更新**：pacman 为唯一更新渠道。上游应用内更新器会尝试下载 `.deb`（在 Arch 上无法应用，无破坏性）；可在应用设置中关闭检查更新。详见 docs/06-decisions.md DR-001
- **托盘图标**：需要 `libappindicator-gtk3`（optdepends）；无该库时应用正常运行（降级路径已验证）
- **aarch64**：PKGBUILD 已预留，未验证
- **挂起测试项**（非阻塞，详见 docs/05-testing.md）：TC-07（ibus 真机，本机无 ibus）、TC-12（升级，待上游新版本）、TC-14/15（离线降级 / userns 替代路径，需应用重启窗口）

## 上游与许可

TeleAgent 为专有软件（teleai.com.cn）。本仓库**不再分发任何上游二进制**——构建时从官方 CDN 下载并做 sha256 校验；唯一的上游文件改动是 desktop 文件 `Exec=` 行重写（与官方 deb postinst 行为一致）。详见 LICENSE.teleagent.txt 与 docs/02-technical.md。

## 校验

本 Release 附件产物的校验和见 **sha256sums.txt** 附件（CI 构建）。安装前校验：
`sha256sum -c sha256sums.txt`（与所下载文件同目录）。

本地 V1–V6 全项验证所用构建产物的 sha256 如下（供参考；与 CI 构建同源码同
PKGBUILD，内容等价，字节级不保证一致）：

```
c4371e27e7c778c5701ee9d216fc74da0c3d40b447647a9003794c7400314d79  teleagent-3.2.0-1-x86_64.pkg.tar.zst
```
