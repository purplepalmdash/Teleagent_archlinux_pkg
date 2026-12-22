# TeleAgent Arch Linux 打包 — 需求文档

- 版本：1.0（2026-12-22）
- 状态：已评审基线
- 关联：[技术文档](02-technical.md) · [实现文档](03-implementation.md) · [验证文档](04-verification.md) · [测试文档](05-testing.md)

## 1. 项目背景

TeleAgent（星辰超级智能体桌面版）是中国电信自研的 AI 办公助手（Agent）桌面客户端。
官方 Linux 版仅以 `.deb` 形式发布，且明确面向信创环境（银河麒麟 V10 SP1+、统信 UOS V20+），
**不提供 Arch Linux 支持，也没有非 deb 的官方下载格式**。

本项目机器与目标用户环境均为 Arch 系发行版（Arch / Manjaro / EndeavourOS / CachyOS）。
Arch 没有官方 deb 支持（`dpkg` 不属于官方仓库工具链，混用会污染系统数据库），
因此需要把官方 `.deb` **转换为符合 Arch 打包规范的原生 pacman 包**，
让用户用 `pacman -U` / `makepkg` 即可安装、升级、卸载。

## 2. 目标与非目标

### 2.1 目标（In Scope）

| # | 目标 |
|---|---|
| G1 | 产出可复现构建的 PKGBUILD：`makepkg` 一键从官方 deb 生成 `teleagent-*.pkg.tar.zst` |
| G2 | 安装后 TeleAgent 可在 Arch/Manjaro 桌面正常启动、登录、使用（与 deb 安装行为对齐） |
| G3 | 完整桌面集成：应用菜单入口、图标、`teleai-cowork://` 协议、命令行 `teleagent` |
| G4 | 干净的升级/卸载语义：升级走 pacman 新版本包，卸载无残留 |
| G5 | 全过程文档化（本套文档）并以 GitHub Issues 跟踪执行 |
| G6 | 仓库可公开发布到 <https://github.com/purplepalmdash/Teleagent_archlinux_pkg> |

### 2.2 非目标（Out of Scope）

| # | 非目标 | 说明 |
|---|---|---|
| N1 | 修改/逆向/重编译上游应用代码 | 只做发行版格式转换，上游二进制原样保留 |
| N2 | 在仓库中 redistribute deb 或任何上游二进制 | deb 一律 gitignore，构建时从官方 CDN 拉取 |
| N3 | 提交 AUR | 本期只发布 GitHub 仓库；AUR 提交作为后续可选里程碑（AUR 已有 `teleagent-bin`，需先协调定位） |
| N4 | aarch64 支持 | 本期 x86_64 优先；PKGBUILD 结构预留 aarch64，待取得 arm64 deb 后验证 |
| N5 | 替代官方自动更新 | 自动更新与 pacman 共存的策略见[实现文档 §7](03-implementation.md) 与决策 Issue |
| N6 | 信创系统（麒麟/UOS）支持 | 那是上游 deb 的职责 |

## 3. 用户与使用场景

| 用户 | 场景 |
|---|---|
| Arch/Manjaro 桌面用户 | 想装 TeleAgent；现状是 deb 装不了或不敢混装 dpkg → 用本包 `pacman -U` |
| 信创迁移用户 | 在麒麟/UOS 用过 TeleAgent，换到 Arch 系 → 行为尽量与 deb 版一致 |
| 打包爱好者/维护者 | fork 本仓库跟进上游新版本：改 `pkgver` + sha256 即可重建 |

## 4. 功能需求（FR）

| ID | 需求 | 验收要点 |
|---|---|---|
| FR-01 | 提供脚本从官方渠道获取与本机版本一致的 deb，并做 sha256 校验 | `scripts/fetch-source.sh 3.2.0` 下载后校验通过；URL 为官方 CDN 版本锁定地址 |
| FR-02 | 提供 PKGBUILD，`makepkg -sfc` 可离线复现构建出 pacman 包 | 构建成功；产物名 `teleagent-<ver>-1-x86_64.pkg.tar.zst`；`.SRCINFO` 与 PKGBUILD 一致 |
| FR-03 | 应用安装到 `/opt/TeleAgent`（保持上游布局），提供 `/usr/bin/teleagent` 命令入口 | `pacman -Qlp` 可见；`teleagent` 命令可执行 |
| FR-04 | 桌面集成：desktop 文件、hicolor 图标、`teleai-cowork://` 协议注册 | `desktop-file-validate` 通过；应用菜单出现 TeleAgent；`xdg-mime query default x-scheme-handler/teleai-cowork` 返回本包 |
| FR-05 | 启动器处理 Linux 桌面兼容性：中文输入法（fcitx5/ibus）模块探测；Wayland 会话下默认原生 Wayland、提供 `TELEAGENT_FORCE_X11=1` 强制 X11 的逃生门 | 见测试用例 TC-04/05/06/07 |
| FR-06 | Electron sandbox 可用：`chrome-sandbox` 以 setuid root(4755) 安装；文档给出 user-namespace 替代方案 | 应用启动无 sandbox 报错；`ls -l` 权限正确 |
| FR-07 | 卸载干净：`pacman -R teleagent` 后 `/opt/TeleAgent`、desktop、图标、协议、`/usr/bin/teleagent` 全部移除 | 验证文档 V6 全部通过 |
| FR-08 | 版本升级可复现：升级 = 更新 `pkgver` + URL + sha256 重建安装 | 3.2.0 → 更新版本后功能回归通过（TC-12） |
| FR-09 | 依赖声明完整准确：`depends` 覆盖主二进制全部 `NEEDED` 库 + deb control 声明的运行时依赖 | `ldd` 无 "not found"；`namcap` 无缺依赖告警（V3） |
| FR-10 | 全流程以 GitHub Issues 跟踪：需求→Issue→实现→验证→关闭 | 每个 FR 至少对应一个 Issue；关闭时附验证证据 |

## 5. 非功能需求（NFR）

| ID | 需求 |
|---|---|
| NFR-01 | **不改上游二进制**：不 patch `teleagent` 主程序、`app.asar`、捆绑运行时；仅允许对 desktop 文件的 `Exec=` 行做路径改写（与官方 deb postinst 行为一致） |
| NFR-02 | **合法合规**：仓库不含上游二进制；deb 从官方 CDN 下载并 sha256 校验；README/LICENSE 载明 proprietary 声明 |
| NFR-03 | **最小惊讶**：布局、命名、行为向官方 deb 对齐（`/opt/TeleAgent`、`teleagent` 命令、同名 desktop/图标） |
| NFR-04 | **可验证性**：每个交付物都有[验证文档](04-verification.md)中可执行的命令与期望输出 |
| NFR-05 | **构建环境要求最小**：仅依赖 base-devel + 官方仓库包；不引入 AUR 构建依赖（`libappindicator-gtk3` 仅作为 optdepends） |
| NFR-06 | **滚动更新友好**：对 Arch rolling 的库 soname 变化保持敏感——依赖清单以 `readelf`/`ldd` 实测为准并留核验方法 |

## 6. 约束与假设

1. 本机/目标机为 x86_64 Arch 系（实测开发机：Manjaro，kernel 7.1.x-zen）。
2. 上游 deb：`TeleAgent-3.2.0-amd64.deb`，sha256 `af9465435276e6f1a69f8781c504e66ef9ef1a880d5399606298f10199b5ac74`（394,738,632 字节）。
3. deb 内为 Electron 43.1.0 / Chromium 150 自包含应用，捆绑 Node 24.18.0、Python 3.12.13、ripgrep —— **不依赖系统 node/python**（与 AUR `teleagent-bin` 路线的关键差异）。
4. 官方下载端点 `https://agent.teleai.com.cn/superCowork/sapi/api/download/redirect/linux-x64` 为滚动最新版（当前 3.3.0）；版本锁定地址模式为 `https://cdn01.teleai.com.cn/packages/<ver>/TeleAgent-<ver>-amd64.deb`（已实测）。
5. Arch 官方仓库无 `teleagent` 包；AUR 存在第三方 `teleagent-bin`（系统 Electron 路线）。
6. 假设用户桌面为 systemd 管理的常见 DE（GNOME/KDE/UKUK...），输入法为 fcitx5 或 ibus。

## 7. 验收标准（总）

- [ ] 在干净 Arch 系环境中，按 README「快速开始」四步完成 安装→启动→登录→卸载，全程无手工修补。
- [ ] 验证文档 V1–V7 全部通过并在对应 Issue 留证。
- [ ] 测试文档 TC-01–TC-15 中 P0/P1 用例全部通过。
- [ ] `namcap` 对产物的依赖检查无 E（error）级告警。
- [ ] GitHub 仓库公开可见，所有 FR 对应 Issue 关闭或明确挂起原因。

## 8. 里程碑与 Issue 映射

| 里程碑 | 内容 | 对应 Issue（编号以仓库实际创建为准） |
|---|---|---|
| M1 文档基线 | 本套 5 文档 + README + LICENSE | #1–#6（docs） |
| M2 打包构建 | fetch 脚本、PKGBUILD、launcher、mime、SRCINFO | #7–#12（packaging/build） |
| M3 安装验证 | 依赖核验、构建/安装/启动/卸载验证 | #13–#16（verify） |
| M4 测试与 CI | 测试矩阵执行、GitHub Actions 构建检查 | #17–#18（test/ci） |
| M5 发布决策 | 自动更新策略、AUR 提交评估、正式 release | #19–#21（decision/release） |
