# TeleAgent 3.3.0-1 for Arch Linux

星辰超级智能体桌面版（TeleAgent）**3.3.0** 的原生 Arch Linux pacman 包。
相对 3.2.0-1 为**上游内容级更新**：依赖清单、postinst、目录布局、内置运行时（Electron 43.1.0 / Chromium 150 / Node 24 / CPython 3.12）均无变化，PKGBUILD 零结构改动。

## 3.3.0 变更（实测 deb diff）

- 数据树 5368 → 5548 文件（+180），全部为 `/opt/TeleAgent/resources/` 内部变更：
  - node-pty 预编译（linux-x64 / linux-arm64）
  - ripgrep 新增 linux-loong64 构建
  - 新增 `runtime-deps/` 元数据（node package.json、python requirements.lock）
  - skills 脚本重组（data-analysis / deep-research / docx / pdf / pptx）
- postrm 新增卸载时清理 UOS/deepin/麒麟用户桌面快捷方式（信创特定，Arch 包不涉及）
- 内置更新器探测目标变为 3.3.0（行为同 3.2.0，见下方"自动更新"）

## 安装 / 升级

```bash
# 全新安装
sudo pacman -U teleagent-3.3.0-1-x86_64.pkg.tar.zst

# 从 3.2.0-1 升级（TC-12 实测路径）
sudo pacman -U teleagent-3.3.0-1-x86_64.pkg.tar.zst   # pacman 自动处理版本替换
```

本 Release 附件即构建产物（CI 构建）；也可本地 `./scripts/build.sh` 从官方 CDN 重新构建（sha256 硬校验）。

## 验证摘要（3.3.0 轮）

- V1.4 元数据：3.3.0-1 / x86_64 / 26 依赖（与 3.2.0 一致）/ conflicts teleagent-bin
- V1.5 namcap：**E 级 0**（3.2.0 的 6 个 python-* 误报被上游重组消除）
- V2 抽查：5510 文件、chrome-sandbox setuid、desktop Exec 改写、launcher shebang
- **TC-12 升级实测**：3.2.0-1 → 3.3.0-1，`pacman -Qkk` 5555 文件 0 altered，`--version` 正常，MIME 保留
- V1–V6 全项在 3.2.0-1 轮通过（见 v3.2.0-1 Release）；3.3.0 为内容级更新，复用同一打包管线

## 已知限制与说明

- **自动更新**：pacman 为唯一更新渠道（DR-001）。上游应用内更新器会探测 3.3.0 并尝试下载 `.deb`（Arch 上无法应用，无破坏性）；已装 3.3.0-1 后更新器将无新版可探。可在应用设置关闭检查更新
- **托盘图标**：需要 `libappindicator-gtk3`（optdepends）；无该库时应用正常运行
- **aarch64**：PKGBUILD 已预留（上游 arm64 deb 存在），未验证
- **挂起测试项**（非阻塞，详见 docs/05-testing.md）：TC-07（ibus 真机）、TC-14/15（离线 / userns，需应用重启窗口）

## 上游与许可

TeleAgent 为专有软件（teleai.com.cn）。本仓库**不再分发任何上游二进制**——构建时从官方 CDN 下载并做 sha256 校验（3.3.0 deb sha256 = `7dc0a79d2c85250684374da7709758dfb90117d31fb7ef4b5a667fbba428c818`）；唯一的上游文件改动是 desktop 文件 `Exec=` 行重写（与官方 deb postinst 行为一致）。详见 LICENSE.teleagent.txt 与 docs/02-technical.md。

## 校验

本 Release 附件产物的校验和见 **sha256sums.txt** 附件。安装前校验：`sha256sum -c sha256sums.txt`。

本地验证所用构建产物 sha256（供参考，同源码同 PKGBUILD，字节级不保证一致）：

```
2f983f62af259be0631fa6a79ba0ab113db197389ca608b95ae5aa20bdbb82ec  teleagent-3.3.0-1-x86_64.pkg.tar.zst
```
