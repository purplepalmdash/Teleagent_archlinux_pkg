# Teleagent_archlinux_pkg

将中国电信自研 AI 办公助手 **TeleAgent（星辰超级智能体桌面版）** 从官方 `.deb` 安装包
重新打包为 **Arch Linux** 可用的原生 pacman 包，让 Arch / Manjaro / EndeavourOS 等
Arch 系发行版用户无需 deb 兼容层即可安装运行。

> 上游官方 Linux 版仅面向信创环境（银河麒麟 / 统信 UOS）发布 `.deb` 包，
> 不提供 Arch Linux 支持。本项目是社区性的**发行版格式转换**，不修改上游任何二进制。

## 项目状态

🚧 进行中 —— 按 [GitHub Issues](https://github.com/purplepalmdash/Teleagent_archlinux_pkg/issues)
看板逐项推进（需求 → Issue → 实现 → 验证 → 关闭）。

| 上游版本 | 打包状态 |
|---|---|
| TeleAgent 3.4.0 (x86_64) | ✅ CI 构建验证全绿（run 52941514074：V1.1/V1.3/V1.4/V1.5/V2 + namcap E 级 0）；本地 package() 全流程实测通过；用户真机实测可用；**v3.4.0-1 Release（CI 自动发布）** |
| TeleAgent 3.3.0 (x86_64) | ✅ 构建成功；V1–V6 验证全绿（2026-12-22）；TC-12 升级实测通过；**v3.3.0-1 Release（CI 自动构建发布）** |
| TeleAgent 3.2.0 (x86_64) | ✅ 首个版本；V1–V6 验证全绿；P0 测试通过；v3.2.0-1 Release |

CI：`.github/workflows/build.yml` 在官方 archlinux 容器内自动执行
V1.1/V1.3/V1.4/V1.5 + V2 关键项检查并上传构建产物（14 天保留）。
推送 `v*` tag 自动创建 GitHub Release（附 pkg + sha256sums.txt）并推
`versions/<pkgver>` 快照分支（#25/#26）。上游版本信息由用户输入
（见 DR-004），CI 只负责云端编译与发布自动化。

## 快速开始

```bash
# 1. 获取官方 deb 并校验 sha256（不会把 deb 提交进仓库）
./scripts/fetch-source.sh 3.4.0

# 2. 构建 pacman 包
./scripts/build.sh          # 等价于 makepkg -sfc

# 3. 安装
sudo pacman -U teleagent-3.4.0-1-x86_64.pkg.tar.zst

# 4. 启动
teleagent
```

## 仓库结构

```
.
├── PKGBUILD                  # makepkg 构建脚本（核心交付物）
├── .SRCINFO                  # PKGBUILD 元数据（makepkg --printsrcinfo 生成）
├── .github/workflows/build.yml  # CI：archlinux 容器内构建 + V1/V2 检查
├── teleagent-launcher.sh     # /usr/bin/teleagent 启动器（IME/Wayland 兼容）
├── teleagent-mime.xml        # teleai-cowork:// 协议注册（deb 包缺失，此处补齐）
├── LICENSE.teleagent.txt     # 上游 proprietary 许可说明（装入 /usr/share/licenses）
├── scripts/
│   ├── fetch-source.sh       # 从官方 CDN 下载 deb + sha256 校验
│   └── build.sh              # makepkg 封装
├── docs/
│   ├── 01-requirements.md    # 需求文档
│   ├── 02-technical.md       # 技术文档（deb 解剖 + 依赖映射）
│   ├── 03-implementation.md  # 实现文档
│   ├── 04-verification.md    # 验证文档
│   └── 05-testing.md         # 测试文档
└── README.md
```

## 文档索引

| 文档 | 内容 |
|---|---|
| [需求文档](docs/01-requirements.md) | 目标、范围、功能/非功能需求、里程碑与 Issue 映射 |
| [技术文档](docs/02-technical.md) | deb 包解剖、维护脚本分析、Debian→Arch 依赖映射（实测）、下载源、风险 |
| [实现文档](docs/03-implementation.md) | 方案选型、PKGBUILD 设计、启动器设计、升级流程 |
| [验证文档](docs/04-verification.md) | 构建/安装/运行/卸载的逐项验证命令与期望输出 |
| [测试文档](docs/05-testing.md) | 测试环境矩阵、测试用例、通过标准 |
| [决策记录](docs/06-decisions.md) | 自动更新策略（DR-001）、AUR 提交评估（DR-002） |

## 与 AUR `teleagent-bin` 的关系

AUR 已有 [teleagent-bin](https://aur.archlinux.org/packages/teleagent-bin)（3.1.1），
走的是「剥离捆绑 Electron、改用系统 electron43 + 系统 python」的路线。
本项目走**自包含路线**：完整保留上游 `/opt/TeleAgent` 布局与捆绑运行时，
对上游改动最小、版本升级最省事。两者安装路径与命令入口冲突，本包声明
`conflicts=('teleagent-bin')`。详见[技术文档 §7](docs/02-technical.md)。

## 法律与许可声明

- TeleAgent 应用本体为**中国电信 proprietary 软件**（版权：中电信人工智能科技（北京）有限公司），
  本仓库**不 redistributes 任何上游二进制**：`.deb` 被 `.gitignore` 排除，
  构建时由 `scripts/fetch-source.sh` 从官方 CDN 下载并做 sha256 校验。
- 上游许可条款见官方页面：<https://www.teleai.com.cn/doc/xewi3C5y15p87wcRIKfH/GJet9K8NKJrIKnz1hYuK>
- 本仓库自身的脚本与文档以 [MIT](LICENSE) 发布。

## 开发工作流

1. 需求落盘为 `docs/01-requirements.md` 中的 FR/NFR 条目；
2. 每条需求拆为一个 GitHub Issue（标签 + 里程碑）；
3. 实现提交以 `Closes #N` 关联并关闭 Issue；
4. 按 `docs/04-verification.md` / `docs/05-testing.md` 验证后在 Issue 附证据。

## 环境

- 开发/测试机：Manjaro Linux（Arch 系），x86_64，kernel 7.x zen
- 构建工具：pacman / makepkg / bsdtar（binutils `ar` 亦可）
