#!/usr/bin/env bash
# makepkg 构建封装：检查环境 → makepkg -sfc → 提示产物与安装命令。
set -euo pipefail
cd "$(dirname "$0")/.."

command -v makepkg >/dev/null 2>&1 || {
    echo "缺少 makepkg，请先安装 base-devel 组: sudo pacman -S --needed base-devel" >&2
    exit 1
}
command -v bsdtar >/dev/null 2>&1 || {
    echo "缺少 bsdtar（libarchive），PKGBUILD 解包 deb 需要: sudo pacman -S --needed libarchive" >&2
    exit 1
}

makepkg -sfc "$@"

echo
echo "构建产物:"
ls -lh ./*.pkg.tar.zst 2>/dev/null || echo "（未发现 .pkg.tar.zst，请检查上方日志）"
echo
echo "安装: sudo pacman -U ./*.pkg.tar.zst"
echo "验证: 参照 docs/04-verification.md V2/V4/V6"
