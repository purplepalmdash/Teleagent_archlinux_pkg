# TeleAgent 3.4.0-1 for Arch Linux

星辰超级智能体桌面版（TeleAgent）**3.4.0** 的原生 Arch Linux pacman 包。
相对 3.3.0-1 为**上游内容级更新**：deb control 依赖清单（Depends/Recommends）、
目录布局（`/opt/TeleAgent` 自包含）、内置运行时均无变化，PKGBUILD 零结构改动，
仅 `pkgver` 与 `sha256sums` 更新。

## 3.4.0 变更（相对 3.3.0）

- deb control `Depends` 与 `Recommends` 与 3.3.0 完全一致（gtk3 / nss / mesa / pango / glib2 等 26 项映射不变）；
- 主二进制 `NEEDED` 动态库清单与 3.3.0 一致（readelf 实测复核，依赖映射无需调整）；
- `postinst` 继续生成 `/opt/TeleAgent/teleagent-launcher`（Mali libgbm 修复 + Wayland/IME 策略），
  本包沿用自身 `/usr/bin/teleagent` 启动器，desktop `Exec=` 改写逻辑不变；
- 桌面入口 `MimeType=x-scheme-handler/teleai-cowork;` 声明保留，`teleagent-mime.xml` 协议注册仍由本包补齐；
- `chrome-sandbox` 仍为 setuid root（`chmod 4755`，与官方 postinst 一致）。

## 安装 / 升级

```bash
# 全新安装
sudo pacman -U teleagent-3.4.0-1-x86_64.pkg.tar.zst

# 从 3.3.0-1 升级
sudo pacman -U teleagent-3.4.0-1-x86_64.pkg.tar.zst   # pacman 自动处理版本替换
```

本 Release 附件即构建产物（CI 构建，run 52941514074 已验证全绿）；也可本地 `./scripts/build.sh` 从官方 CDN 重新构建（sha256 硬校验）。

## 验证状态

- **CI 自动构建验证 ✅**（2026-12-31，run 52941514074，commit `49e1c05`）：archlinux 容器内 V1.1 SRCINFO 同步 / V1.3 构建 / V1.4 元数据（3.4.0-1 / x86_64 / 26 依赖 / conflicts teleagent-bin）/ V1.5 namcap **E 级 0** / V2 内容抽查（文件数、setuid、desktop Exec、launcher shebang）**全绿**，构建产物已上传 artifact（14 天保留）。
- **本地 package() 全流程实测 ✅**：无 makepkg 环境下用真实 deb 解包执行打包脚本，8 项检查全过（详见 docs/04-verification.md 3.4.0 记录）。
- **用户真机实测 ✅**（2026-12-31）：安装 3.4.0-1 后启动、中文输入、各项功能正常。
- 3.3.0-1 轮 V1–V6 全绿、TC-12 升级实测通过（见 v3.3.0-1 Release）；3.4.0 为内容级更新，复用同一打包管线。

## 已知限制与说明

- **自动更新**：pacman 为唯一更新渠道（DR-001）。上游应用内更新器会探测 3.4.0 并尝试下载 `.deb`（Arch 上无法应用，无破坏性）；已装 3.4.0-1 后更新器将无新版可探。可在应用设置关闭检查更新
- **托盘图标**：需要 `libappindicator-gtk3`（optdepends）；无该库时应用正常运行
- **aarch64**：PKGBUILD 已预留（上游 arm64 deb 存在），未验证
- **挂起测试项**（非阻塞，详见 docs/05-testing.md）：TC-07（ibus 真机）、TC-14/15（离线 / userns，需应用重启窗口）

## 上游与许可

TeleAgent 为专有软件（teleai.com.cn）。本仓库**不再分发任何上游二进制**——构建时从官方 CDN 下载并做 sha256 校验（3.4.0 deb sha256 = `6c4c96a640165ce1b9466bd7fdc12c08cffadaf0f1824e90d01dc6c67a524460`）；唯一的上游文件改动是 desktop 文件 `Exec=` 行重写（与官方 deb postinst 行为一致）。详见 LICENSE.teleagent.txt 与 docs/02-technical.md。

## 校验

本 Release 附件产物的校验和见 **sha256sums.txt** 附件。安装前校验：`sha256sum -c sha256sums.txt`。
