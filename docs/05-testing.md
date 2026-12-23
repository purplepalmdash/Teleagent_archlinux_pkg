# TeleAgent Arch Linux 打包 — 测试文档

- 版本：1.0（2026-12-22）
- 范围：安装后的**行为测试**（构建/安装/卸载的机器检查见[验证文档](04-verification.md)）。
- 执行方式：人工为主，结果记录到对应 Issue；P0 全过才可发布 release。

## 1. 测试环境矩阵

| 维度 | 取值 | 覆盖要求 |
|---|---|---|
| 发行版 | Arch / Manjaro（滚动） | 至少 1 个；开发机 Manjaro 为基准 |
| 会话 | GNOME Wayland / KDE Wayland / X11 会话 | Wayland + X11 必测（P0） |
| 输入法 | fcitx5 / ibus | 各测中文输入（P0/P1） |
| 显卡栈 |  Mesa（Intel/AMD）必测；NVIDIA 专有驱动 P2 | — |
| 架构 | x86_64 | 本期唯一 |

## 2. 测试用例

优先级：P0 = 发布阻断；P1 = 发布前应过；P2 = 尽力覆盖。

### 安装与入口

| ID | P | 前置 | 步骤 | 期望 |
|---|---|---|---|---|
| TC-01 | P0 | 干净系统，已构建包 | `sudo pacman -U teleagent-*.pkg.tar.zst` | 安装成功，依赖自动装齐，无冲突 |
| TC-02 | P0 | TC-01 | 应用菜单搜索 "TeleAgent" 启动 | 图标正确、窗口标题 TeleAgent、无报错弹窗 |
| TC-03 | P0 | TC-01 | 终端 `teleagent` | 同上；`TELEAGENT_LAUNCHER_USED=1` 环境生效（日志/进程环境可见） |
| TC-04 | P0 | Wayland 会话 | 启动后检查主进程 cmdline（`ps -o args=`） | 不含 `--ozone-platform=x11`（默认原生 Wayland，无强制注入）；窗口为原生 Wayland（用户目测）。**注意**：应用 re-exec 会清洗 environ，`TELEAGENT_*` 变量不可作判据 |
| TC-05 | P0 | Wayland 会话 | `TELEAGENT_FORCE_X11=1 teleagent` | 主进程 cmdline 含 `--ozone-platform=x11`；窗口经 XWayland（`xlsclients`/窗口属性可证） |
| TC-06 | P0 | fcitx5 运行 | 应用输入框打中文 | 候选窗正常、上屏正确（launcher GTK_IM_MODULE=fcitx 生效） |
| TC-07 | P1 | ibus 运行 | 同上 | 中文可输入 |
| TC-08 | P1 | 已登录 | 检查系统托盘图标（若装 libappindicator-gtk3） | 图标出现、菜单可用；未装时应用不崩溃（optdepends 缺失为可接受降级） |

### 协议与文件关联

| ID | P | 步骤 | 期望 |
|---|---|---|---|
| TC-09 | P1 | 浏览器打开 `teleai-cowork://` 测试链接（或 `xdg-open 'teleai-cowork://test'`） | TeleAgent 被拉起并处理（mime 注册生效） |
| TC-10 | P2 | desktop `MimeType` 与实际协议行为一致性核对 | 与官方 deb 版行为一致 |

### 核心功能冒烟（需上游账号）

| ID | P | 步骤 | 期望 |
|---|---|---|---|
| TC-11 | P0 | 首次启动 → 登录 → 新建一个简单对话任务 | 登录成功、任务可执行、无崩溃；联网组件（super-agent-code/ais）按 runtimes.version.json 正常拉取 |
| TC-12 | P1 | 升级：装 3.2.0 → 构建并安装更新版本包 | 数据保留、版本正确、功能冒烟通过（同时覆盖验证文档 V7） |
| TC-13 | P1 | 卸载重装：`pacman -R` → `pacman -U` | 卸载干净（V6）；重装后首次启动正常 |

### 健壮性与边界

| ID | P | 步骤 | 期望 |
|---|---|---|---|
| TC-14 | P1 | 无网络启动 | 应用本体可起（离线降级提示合理），不 crash-loop |
| TC-15 | P1 | 非 setuid 方案：`sudo chmod 755 /opt/TeleAgent/chrome-sandbox` 且确认 `kernel.unprivileged_userns_clone=1` 后启动 | 正常启动（userns 路线可行）；记录两种 sandbox 模式结论 → FR-06 文档 |
| TC-16 | P2 | 高分屏（HiDPI）会话启动 | UI 缩放正常（chrome_200_percent.pak 生效） |
| TC-17 | P2 | 多开：第二个实例启动 | 单实例行为与官方 deb 一致（观察即可，不强制） |
| TC-18 | P2 | NVIDIA 专有驱动机器启动 | 正常渲染（libvulkan/swiftshader 回退可接受） |

## 3. 通过标准

- **发布门禁**：TC-01…TC-07、TC-11 全过 + 验证文档 V1–V6 全绿。
- P1 未过项必须在 release notes 中明示已知问题。
- 任何崩溃/无法输入/无法登录 → 开 Issue（标签 `bug`），附：会话类型、输入法、
  `TELEAGENT_OZONE_REASON`、应用日志（`~/.config/TeleAgent/` 或 upstream 日志路径，实测后补充）、复现步骤。

## 4. 记录模板（贴 Issue 用）

```markdown
## 测试记录 TC-xx
- 日期 / 系统：Manjaro 26.x, kernel 7.1.x-zen, X11|Wayland
- 包版本：teleagent 3.2.0-1
- 输入法：fcitx5 5.x | ibus 1.5.x | 无
- 结果：PASS | FAIL | BLOCKED
- 证据：命令输出 / 截图 / 日志片段
- 备注：
```

## 5. 回归清单（每次升版必跑）

TC-01、TC-02、TC-03、TC-04、TC-05、TC-06、TC-11、TC-12、TC-13 + 验证文档 V1–V6。

---

## 测试记录（2026-12-22，Manjaro / GNOME Wayland / fcitx5 / 内核 7.1.11-zen1）

### P0 结果（Issue #17）

| TC | 结果 | 证据/备注 |
|---|---|---|
| TC-01 | PASS | `pacman -U` 干净安装，26 项依赖已齐，无冲突（V4） |
| TC-02 | PASS* | 会话环境启动（同 desktop `Exec=` 路径 `/usr/bin/teleagent`）窗口正常；用户确认界面可见。严格菜单双击启动可再确认 |
| TC-03 | PASS | 终端启动贯穿全程；launcher 5 例单元验证过（`TELEAGENT_*` 变量在应用 re-exec 后被清洗，不可作进程环境判据，见 V5.3 说明） |
| TC-04 | PASS | 原生 Wayland 主进程 cmdline 无 `--ozone-platform`；用户在原生模式下看到窗口并登录成功 |
| TC-05 | PASS | FORCE_X11 注入 `--ozone-platform=x11`；XWayland 窗口可见且用户可交互（输入手机号/验证码）。残余：正常会话下 FORCE_X11 完整登录未测 |
| TC-06 | ✅ PASS | 中文输入实测：用户在真实 GNOME 会话的 X11 实例对话输入框用 fcitx5 打中文，候选窗正常、上屏正确（用户确认 2026-11-07） |
| TC-11 | PASS | 正常会话启动 → 登录成功（手机+验证码）；`completeLogin source=deeplink` 实证登录回调经 `teleai-cowork://` 协议路由 |

### P1 结果（Issue #18，2026-12-22）

| TC | 结果 | 证据/备注 |
|---|---|---|
| TC-07 ibus | ⚪ 环境 N/A | 本机无 ibus；注入逻辑已由启动器单元测试覆盖，待有 ibus 环境补真机路径 |
| TC-08 托盘 | ⚪ 部分 | 仓库无 `libappindicator-gtk3`；降级路径验证（无库正常运行）；正向路径待有库机器补测 |
| TC-09 自启 | ✅ PASS | `applications:autostart` 生效 |
| TC-10 MIME | ✅ PASS | desktop MimeType + `xdg-mime query default` 实测 |
| TC-12 升级 | ✅ PASS | 2026-12-22：3.2.0-1 → 3.3.0-1 `pacman -U` 升级，`pacman -Qkk` 5555 文件 0 altered，`--version` 正常，MIME 保留（详见 docs/04 §3.3.0 记录） |
| TC-13 重装 | ✅ PASS | V6 + 二次安装实测 |
| TC-14 离线 | 🔵 挂起 | 隔离方法踩坑已记录（单实例锁全局，`--user-data-dir` 不隔离）；方法已建立，待应用重启窗口执行 |
| TC-15 userns | 🔵 挂起 | 环境已确认（`unprivileged_userns_clone=1`）；正面发现：沙箱不可用时应用拒绝启动而非静默降级 |

### 登录闪退诊断（2026-12-22 09:08:57，已定性）

- 现象：用户在 FORCE_X11 测试遗留实例中输入手机号+验证码后闪退
- 根因：core dump（PID 74666，SIGILL/ud2）中 Crashpad 记录
  `FATAL:content/browser/gpu/gpu_data_manager_impl_private.cc:416] GPU process isn't usable. Goodbye.`
  → Chromium GPU 进程不可用时的主进程自杀陷阱（CHECK 失败，非内存错误）
- 触发条件：该实例运行于 `env -i` 剥离环境（无 XDG_CURRENT_DESKTOP、软件渲染回退
  `Compositing: disabled_software`），登录完成跳转时 GPU 进程活动触发 FATAL；
  全部子线程崩溃时处于空闲（无级联崩溃）
- 定性：**非打包缺陷**（包文件与上游字节一致，`pacman -Qkk` 0 altered）；正常会话
  环境启动 + 登录完全正常（用户实证）
- 若复现的缓解手段：`teleagent --disable-gpu-process-crash-limit` 或 `--disable-gpu`；
  另上游已发布 3.3.0（内置更新器曾尝试下载 deb 更新→关联 Issue #21）

### 附加发现

- **登录回调依赖协议注册**：`teleai-cowork://` deeplink 是登录完成回调通道
  （js-log `completeLogin start (source=deeplink)`）。官方 deb 未随附 mime xml，
  本包补上 `teleagent-mime.xml` 后链路完整闭环（强化 Issue #8 价值）
- **TC-17（单实例）顺带验证**：`xdg-open teleai-cowork://test` → 应用输出
  `Another instance is running (already-running, deeplink yes, pid ..., version 3.2.0)`，
  main log `Second instance detected, focusing existing window` → 单实例聚焦行为正常
- **TC-09（协议拉起）PASS**：`xdg-open` exit 0，协议路由到应用并转发 deeplink
