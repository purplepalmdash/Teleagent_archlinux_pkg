# TeleAgent Arch Linux 打包 — 实现文档

- 版本：1.0（2026-12-22）
- 前置阅读：[技术文档](02-technical.md)（deb 解剖、依赖映射、选型结论）

## 1. 总体方案

**自包含重打包**（选型论证见技术文档 §7）：

```
官方 deb ──ar/tar 解包──▶ /opt/TeleAgent 原样布局 ──install──▶ pkgdir
                                                              │
              /usr/bin/teleagent ◀── 移植版 launcher（IME/Wayland 兼容）
              /usr/share/applications/teleagent.desktop（Exec 改写指向 launcher）
              /usr/share/icons/hicolor/...（原样）
              /usr/share/mime/packages/teleagent.xml（新增，补 deb 缺失的协议注册）
              chrome-sandbox 4755 root（package() 内置 setuid）
```

原则：

1. 上游文件**只读不改**（唯一例外：desktop `Exec=` 行改写，与官方 postinst 行为一致）；
2. 依赖清单以 `readelf`/`ldd`/`pacman -Qo` 实测为准（技术文档 §4）；
3. 构建仅依赖 base-devel + 官方仓库包；
4. deb 不入库，`fetch-source.sh` 按需下载 + sha256 校验。

## 2. 仓库布局与职责

| 文件 | 职责 |
|---|---|
| `PKGBUILD` | makepkg 主脚本：source 官方 deb + 本地 files/，package() 组装 pkgdir |
| `.SRCINFO` | `makepkg --printsrcinfo` 生成，入库（为将来 AUR 提交预留） |
| `teleagent-launcher.sh` | 安装为 `/usr/bin/teleagent`；移植上游 postinst launcher 的 x86_64 相关逻辑 |
| `teleagent-mime.xml` | 注册 `x-scheme-handler/teleai-cowork`（deb 缺失的增量修复） |
| `scripts/fetch-source.sh` | 下载指定版本 deb 到仓库根并校验 sha256（本地迭代用；PKGBUILD 正式构建仍走 source URL 自动下载） |
| `scripts/build.sh` | `makepkg -sfc` 封装（装依赖检查、产物提示） |
| `docs/` | 需求/技术/实现/验证/测试五文档 |

## 3. PKGBUILD 设计

### 3.1 元数据

| 字段 | 值 | 依据 |
|---|---|---|
| pkgname | `teleagent` | 沿用上游 control 包名 |
| pkgver / pkgrel | `3.2.0` / `1` | 上游 Version: 3.2.0-1 |
| arch | `x86_64`（预留 aarch64 注释） | 本期只验证 x86_64（N4） |
| license | `custom` + 上游许可 URL | control License=unknown，按 proprietary 处理 |
| conflicts | `teleagent-bin` | 与 AUR 包文件冲突（技术文档 §7） |
| options | `!strip` | 上游预编译二进制与 .pak/.asar 不可 strip |
| depends | 技术文档 §4.3 草案（26 项） | 实测映射 |
| optdepends | `libappindicator-gtk3`（AUR，托盘） | deb Recommends |

### 3.2 source 与校验

```bash
source_x86_64=("TeleAgent-${pkgver}-amd64.deb::https://cdn01.teleai.com.cn/packages/${pkgver}/TeleAgent-${pkgver}-amd64.deb")
sha256sums_x86_64=('af9465435276e6f1a69f8781c504e66ef9ef1a880d5399606298f10199b5ac74')
source=(... 'teleagent-launcher.sh' 'teleagent-mime.xml' 'LICENSE.teleagent.txt')  # 本地 source 与 PKGBUILD 平级
```

- 版本锁定 CDN 地址（技术文档 §6），不用滚动 redirect 端点；
- 本地 `files/` 走 `SKIP` 校验（本仓库自产文件，随 git 完整性保证）。

### 3.3 package() 流程（草案要点）

```bash
package() {
  # 1) 解包：ar 取 data.tar.xz，tar -xJf 解到 _extract/
  # 2) /opt/TeleAgent 原样 cp -a 到 pkgdir（保留权限/软链）
  # 3) chrome-sandbox: install 后 chmod 4755（pacman 安装时 root:root）
  # 4) desktop: 复制后 sed 改写 Exec= → /usr/bin/teleagent（唯一上游文件改动）
  # 5) launcher: install -Dm755 files/teleagent-launcher.sh → /usr/bin/teleagent
  # 6) mime xml → /usr/share/mime/packages/teleagent.xml
  # 7) 图标 hicolor 全尺寸目录原样复制
  # 8) 文档: changelog.gz → /usr/share/doc/teleagent/；license 说明 → /usr/share/licenses/teleagent/
  # 9) 清理: 删除 _extract（makepkg 自动清 src/）
}
```

不写 `install=`/`backup=` 脚本：无系统级配置需要注册；mime/desktop/图标缓存
由 pacman 文件触发器（file triggers）在装卸时自动处理。

### 3.4 不做的事

- 不 strip、不 LTO、不重压缩上游资源；
- 不 patch app.asar / app-update.yml（自动更新策略见 §6）；
- 不装 AppArmor profile、不建 alternatives、不放用户桌面快捷方式（技术文档 §5.6）。

## 4. launcher（/usr/bin/teleagent）设计

上游 launcher 共四段逻辑，逐项处置（技术文档 §1.4）：

| 上游段 | 处置 | 说明 |
|---|---|---|
| Mali libgbm 修复（aarch64） | 删除 | x86_64 不触发；代码里 `uname -m` 守卫本来也会跳过 |
| Wayland 强制 ozone=x11 | **反转默认值** | 默认原生 Wayland；`TELEAGENT_FORCE_X11=1` 时注入 `--ozone-platform=x11`；用户显式传 `--ozone-platform*` 参数时一律透传不干预；保留 `TELEAGENT_KEEP_WAYLAND=1` 旧语义（等价 FORCE_X11 未设时的原生模式） |
| GTK_IM_MODULE 探测 | 原样移植 | 已设值尊重；按 `XMODIFIERS`→`QT_IM_MODULE` 顺序识别 fcitx/fcitx5/ibus |
| update-alternatives 注册 | 删除 | 直接安装为 `/usr/bin/teleagent` |

诊断输出：launcher 导出 `TELEAGENT_LAUNCHER_USED=1`、`TELEAGENT_OZONE_REASON`
（default/force-x11/explicit/keep-wayland），便于排障与测试断言（TC-04/05）。

## 5. 桌面集成

| 项 | 实现 | 触发器 |
|---|---|---|
| desktop 文件 | 上游原件 + `Exec=` 改写 | pacman 自动 update-desktop-database |
| 图标 | hicolor 16–512 原样 | hicolor-icon-theme 依赖保证图标缓存触发器存在 |
| 协议 | 新增 mime xml + desktop `MimeType=`（上游已有） | pacman 自动 update-mime-database |
| 命令 | `/usr/bin/teleagent`（launcher） | — |

## 6. 自动更新策略（本期）

采用技术文档 §5.5 方案 A：不改任何上游文件；README 与本文档明示
「升级 = pacman 装新包；建议在应用设置中关闭自动更新（若提供开关）」。
是否需要在应用层禁用 updater 留 M5 决策 Issue（需先实测应用内有无开关、
updater 是否会真的覆写 /opt）。

## 7. 版本升级流程（FR-08）

上游发新版（如 3.3.0）时：

1. `scripts/fetch-source.sh 3.3.0` 下载新 deb，记录 sha256；
2. 重跑 `readelf -d` 对比 NEEDED 是否有增减 → 增删 `depends`（技术文档 §4 流程）；
3. 更新 PKGBUILD：`pkgver`、`sha256sums_x86_64`；
4. `makepkg --printsrcinfo > .SRCINFO`；重建、安装、跑验证文档 V1–V6 + 测试回归 TC 清单；
5. 提交 `packaging: bump to <ver>`，关闭对应 Issue。

## 8. CI 设想（M4）

GitHub Actions（archlinux 容器）：
`fetch source（或缓存）→ makepkg --printsrcinfo 校验 → makepkg -sfc --noconfirm → namcap 产物 → 上传 artifact`。
GUI 运行验证不适合 CI，留人工（测试文档）。

## 9. 实施步骤清单（→ Issues）

| 步骤 | 产出 | Issue |
|---|---|---|
| S1 文档基线 | docs/ + README + LICENSE | M1 各 docs Issue |
| S2 launcher + mime | 仓库根两文件（makepkg 7.x 本地 source 须与 PKGBUILD 平级） | packaging Issue |
| S3 PKGBUILD 草案 + fetch/build 脚本 | PKGBUILD、.SRCINFO、scripts/ | packaging/build Issue |
| S4 本机构建通过 | teleagent-3.2.0-1-x86_64.pkg.tar.zst | verify Issue |
| S5 安装/启动/卸载验证 | 验证记录（贴 Issue） | verify Issue |
| S6 测试矩阵 P0/P1 | 测试记录 | test Issue |
| S7 CI | workflow 绿 | ci Issue |
| S8 决策与发布 | 自动更新策略结论、release v3.2.0-1 | decision/release Issue |
