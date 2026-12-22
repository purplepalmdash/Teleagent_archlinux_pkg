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
