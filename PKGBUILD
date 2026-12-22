# Maintainer: purplepalmdash
#
# TeleAgent（星辰超级智能体桌面版）Arch Linux 重打包。
# 上游仅发布面向信创环境（麒麟/UOS）的 .deb，本脚本做发行版格式转换：
# 自包含安装 /opt/TeleAgent，不修改上游任何二进制（唯一改动：desktop Exec= 行，
# 与官方 deb postinst 行为一致）。
#
# 设计文档：docs/03-implementation.md；依赖映射依据：docs/02-technical.md §4
#
# 上游 deb 官方下载（版本锁定 CDN）：
#   x86_64: https://cdn01.teleai.com.cn/packages/<ver>/TeleAgent-<ver>-amd64.deb
#   aarch64: https://cdn01.teleai.com.cn/packages/<ver>/TeleAgent-<ver>-arm64.deb  (未启用)

pkgname=teleagent
pkgver=3.2.0
pkgrel=1
pkgdesc="TeleAgent 星辰超级智能体桌面版 — 中国电信自研 AI 办公助手（官方 .deb 自包含重打包）"
arch=('x86_64')
# arch=('x86_64' 'aarch64')  # 待取得 arm64 deb 并验证后启用（需求 N4）
url='https://ta.teleai.com.cn'
license=('custom')
conflicts=('teleagent-bin')  # 与 AUR 同名入口包文件冲突（docs/02-technical.md §7）
options=('!strip')           # 上游预编译二进制/.pak/.asar 不可 strip

# 依赖 = deb control Depends 映射 + 主二进制 readelf NEEDED 实测补充
# （逐项归属经 pacman -Qo 核验，方法见 docs/02-technical.md §4）
depends=(
    # --- 来自 deb control Depends ---
    'gtk3'                # libgtk-3-0
    'libnotify'           # libnotify4
    'nss'                 # libnss3 (libnss3/libnssutil3/libsmime3; nspr 由 nss 带入)
    'libxss'              # libxss1
    'libxtst'             # libxtst6
    'xdg-utils'
    'at-spi2-core'        # libatspi2.0-0 (现亦提供 libatk/libatk-bridge)
    'libsecret'           # libsecret-1-0
    'util-linux-libs'     # libuuid1
    # --- NEEDED 补充（Electron/Chromium 运行时）---
    'alsa-lib'            # libasound.so.2
    'cairo'               # libcairo.so.2
    'libcups'             # libcups.so.2
    'dbus'                # libdbus-1.so.3
    'expat'               # libexpat.so.1
    'glib2'               # libgio/libglib/libgobject
    'libx11'              # libX11.so.6
    'libxcb'              # libxcb.so.1
    'libxcomposite'       # libXcomposite.so.1
    'libxdamage'          # libXdamage.so.1
    'libxext'             # libXext.so.6
    'libxfixes'           # libXfixes.so.3
    'libxkbcommon'        # libxkbcommon.so.0
    'libxrandr'           # libXrandr.so.2
    'mesa'                # libgbm.so.1
    'pango'               # libpango-1.0.so.0
    'systemd-libs'        # libudev.so.1
    'hicolor-icon-theme'
)
optdepends=(
    'libappindicator-gtk3: 托盘图标支持（对应 deb Recommends libappindicator3-1；AUR 包）'
)

# 注意：makepkg 7.x 的本地 source 必须与 PKGBUILD 平级（不支持子目录相对路径），
# 故 launcher/mime/license 文件置于仓库根目录。
source=(
    "TeleAgent-${pkgver}-amd64.deb::https://cdn01.teleai.com.cn/packages/${pkgver}/TeleAgent-${pkgver}-amd64.deb"
    'teleagent-launcher.sh'
    'teleagent-mime.xml'
    'LICENSE.teleagent.txt'
)
sha256sums=(
    'af9465435276e6f1a69f8781c504e66ef9ef1a880d5399606298f10199b5ac74'
    'SKIP'
    'SKIP'
    'SKIP'
)

# aarch64 预留（docs/01-requirements.md N4）：
# source_aarch64=("TeleAgent-${pkgver}-arm64.deb::https://cdn01.teleai.com.cn/packages/${pkgver}/TeleAgent-${pkgver}-arm64.deb")
# sha256sums_aarch64=('TODO')

package() {
    local _extract="${srcdir}/_extract"
    local _app="${pkgdir}/opt/TeleAgent"

    # 1) 从 deb（ar 归档）取出 data.tar.xz 并解包
    install -d "${_extract}"
    bsdtar -xf "${srcdir}/TeleAgent-${pkgver}-amd64.deb" -C "${_extract}" data.tar.xz
    tar -xJf "${_extract}/data.tar.xz" -C "${_extract}"

    # 2) 应用本体：/opt/TeleAgent 原样安装（保持上游布局，NFR-03）
    install -d "${pkgdir}/opt"
    cp -a "${_extract}/opt/TeleAgent" "${_app}"

    # 3) Electron 沙箱助手：setuid root（对应官方 postinst 的 chown+chmod 4755；
    #    pacman 安装时统一 root:root 并保留 setuid 位。userns 替代方案见
    #    docs/04-verification.md TC-15）
    chmod 4755 "${_app}/chrome-sandbox"

    # 4) desktop 文件：原件 + Exec= 改指向 launcher（唯一上游文件改动，
    #    与官方 deb postinst 的 sed 行为一致）
    install -Dm644 "${_extract}/usr/share/applications/teleagent.desktop" \
        "${pkgdir}/usr/share/applications/teleagent.desktop"
    sed -i -E 's#^Exec=/opt/TeleAgent/teleagent( |$)#Exec=/usr/bin/teleagent\1#' \
        "${pkgdir}/usr/share/applications/teleagent.desktop"

    # 5) 命令行入口：launcher（IME 探测 + Wayland 策略，docs/03-implementation.md §4）
    install -Dm755 "${srcdir}/teleagent-launcher.sh" \
        "${pkgdir}/usr/bin/teleagent"

    # 6) teleai-cowork:// 协议注册（deb 包缺失的增量修复，FR-04）
    install -Dm644 "${srcdir}/teleagent-mime.xml" \
        "${pkgdir}/usr/share/mime/packages/teleagent.xml"

    # 7) 图标：hicolor 全尺寸原样
    install -d "${pkgdir}/usr/share/icons"
    cp -a "${_extract}/usr/share/icons/hicolor" "${pkgdir}/usr/share/icons/"

    # 8) 文档与许可说明
    install -Dm644 "${_extract}/usr/share/doc/teleagent/changelog.gz" \
        "${pkgdir}/usr/share/doc/teleagent/changelog.gz"
    install -Dm644 "${srcdir}/LICENSE.teleagent.txt" \
        "${pkgdir}/usr/share/licenses/teleagent/LICENSE"

    # 9) 清理解包临时目录
    rm -rf "${_extract}"
}
