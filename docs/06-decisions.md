# 06 · 决策记录（Decision Records）

> 记录 M5 里程碑的关键决策：自动更新策略（Issue #21）与 AUR 提交评估（Issue #22）。
> 编号 DR-xxx，决策变更需追加新条目而非覆盖。

---

## DR-001 自动更新策略： pacman 为唯一更新渠道，保留应用内检查但已知其不可应用（Issue #21）

### 背景与证据
- 应用内置更新器（日志 `[Updater]`）：启动后探测 `https://agent.teleai.com.cn/superCowork/sapi/downloads`，
  发现上游 3.3.0 后**尝试下载官方 deb**（日志：`Downloading update from .../packages/3.3.0/TeleAgent-3.3.0-amd64.deb`）。
- 更新配置 `resources/app-update.yml`：provider=generic，channel=latest，无签名/公钥字段。
- 实测后果（2026-11 本机）：下载在 380MB 量级被取消/失败，未造成应用异常；
  即便下载完成，deb 在 Arch 上无法应用（无 dpkg），更新器不会覆盖 `/opt/TeleAgent`。

### 风险评估
| 风险 | 等级 | 说明 |
|---|---|---|
| deb 半下载占用磁盘/带宽 | 低 | 实测更新器自行取消；下载目录在应用数据目录内 |
| 应用内更新覆盖 /opt 破坏 pacman 完整性 | 低→可控 | deb 无法在无 dpkg 系统应用；若上游未来提供 generic/tar.gz 通道需重估 |
| 用户误以为已升级 | 低 | 版本号不变，UI 可观察 |

### 决策（本轮采用方案 A）
1. **不修改 `app-update.yml`、不搭建第三方更新源**：修改上游应用文件超出本项目
   "只改 desktop Exec= 一行"的边界承诺；自建更新源涉及二进制再分发与签名，合规与运维成本过高。
2. **pacman 为唯一升级渠道**，升级流程 = 上游发布新 deb → 维护者更新 PKGBUILD
   （pkgver/sha256sums）→ 用户 `pacman -U` 或等官方仓库/CI 产物。已写入实现文档 §7。
3. **用户侧建议**（写入发布说明）：可在应用设置中关闭自动检查更新（如有开关）；
   否则更新探测仅浪费带宽，无破坏性。
4. **监控**：每次升级后 `pacman -Qkk teleagent` 校验 5375 文件 0 altered（V3/V4 既有项）。

### 被否决方案
- 方案 B（`--disable-update-check` 类启动参数）：上游未承诺该开关存在，未验证前不写入启动器。
- 方案 C（本地更新服务）：见上，合规/运维成本过高。

### 重估触发条件
上游提供 Linux 通用（非 deb）更新通道、或应用出现"更新后覆盖 /opt"行为时，重开决策。

---

## DR-002 AUR 提交评估：名称可用、合规路径清晰，提交为用户动作（Issue #22）

### 事实核查（2026-11-07，AUR RPC v5）
- `teleagent`：**未被占用**（可申请）。
- `teleagent-bin`：未被占用（PKGBUILD 中 `conflicts=('teleagent-bin')` 为前瞻声明）。

### 合规性评估
| AUR 要求 | 本项目状态 |
|---|---|
| 不得在包内捆绑二进制 | ✅ 构建期从官方 CDN 下载 + sha256 校验 |
| PKGBUILD 可复现构建 | ✅ scripts/build.sh 一键复现（V1.1–V1.6 门禁） |
| 许可证合规 | ✅ 专有软件再分发边界已在 LICENSE.teleagent.txt 与 README 说明（仅安装上游分发物，不再分发） |
| 命名 | ✅ `teleagent` 可用；与上游 deb 包名一致 |

### 相比裸 PKGBUILD 的增量价值（提交理由）
1. 启动器：fcitx5/ibus 注入 + Wayland/X11 策略 + XWayland 兜底（deb 用户实测踩坑点）。
2. `teleai-cowork://` 协议注册修复（影响登录回调链路）。
3. CI 门禁（V1.1–V1.6）与完整验证/测试文档。

### 决策
- **评估完成，提交动作待用户执行**（需 GitHub/AUR 账号与 SSH 公钥登记，属用户凭据，不由代理代持）。
- 提交清单（用户执行）：
  1. 注册 aur.archlinux.org 账号并上传 SSH 公钥；
  2. `git clone ssh://aur@aur.archlinux.org/teleagent.git`；
  3. 放入 PKGBUILD/.SRCINFO/install/（LICENSE.teleagent.txt 等根级 source 文件需一并提交——AUR 支持多文件）；
  4. `git push` 后按 AUR 页面提示完成注册。
- 若用户希望以"包名 + git URL"形式发布而不入 AUR，当前 GitHub 仓库即满足
  （`pacman -U <ci-artifact>` 或本地 `makepkg`）。

### 重估触发条件
上游官方提供 Arch 包或更换分发格式时，评估是否下架/适配。
