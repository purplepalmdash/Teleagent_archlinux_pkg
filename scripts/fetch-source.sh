#!/usr/bin/env bash
# 下载官方 TeleAgent .deb 并校验 sha256。
# 用途：本地迭代/离线构建（makepkg 已配置 source 时会自动下载，本脚本非必需，
# 但便于人工核对校验值与提前缓存）。产物 *.deb 已被 .gitignore 排除，绝不入库。
set -euo pipefail

VERSION="${1:-3.4.0}"

case "$(uname -m)" in
    x86_64)  DEB_ARCH=amd64 ;;
    aarch64) DEB_ARCH=arm64 ;;
    *) echo "不支持的架构: $(uname -m)（本期仅 x86_64/aarch64）" >&2; exit 1 ;;
esac

OUT="TeleAgent-${VERSION}-${DEB_ARCH}.deb"
URL="https://cdn01.teleai.com.cn/packages/${VERSION}/TeleAgent-${VERSION}-${DEB_ARCH}.deb"

# 已知 sha256 基线表（新版本下载后请把实际值登记于此并同步 PKGBUILD）
case "${VERSION}:${DEB_ARCH}" in
    3.2.0:amd64) EXPECT='af9465435276e6f1a69f8781c504e66ef9ef1a880d5399606298f10199b5ac74' ;;
    3.3.0:amd64) EXPECT='7dc0a79d2c85250684374da7709758dfb90117d31fb7ef4b5a667fbba428c818' ;;
    3.4.0:amd64) EXPECT='6c4c96a640165ce1b9466bd7fdc12c08cffadaf0f1824e90d01dc6c67a524460' ;;
    *)            EXPECT='' ;;
esac

if [ -f "$OUT" ] && [ -n "$EXPECT" ]; then
    if echo "${EXPECT}  ${OUT}" | sha256sum --status -c 2>/dev/null; then
        echo "已存在且校验通过: ${OUT}"
        exit 0
    fi
    echo "已存在的 ${OUT} 校验失败，重新下载…" >&2
fi

echo "下载: ${URL}"
# --retry-all-errors + -C -：跨境大文件传输易被中间设备重置（实测 GitHub Actions
# 美国 runner 在 91% 处 connection reset），断点续传 + 全错误重试保证最终完成。
curl -fL --retry 8 --retry-delay 3 --retry-all-errors -C - -o "${OUT}.part" "${URL}"
mv "${OUT}.part" "${OUT}"

if [ -n "$EXPECT" ]; then
    echo "${EXPECT}  ${OUT}" | sha256sum -c
    echo "sha256 校验通过: ${OUT}"
else
    ACTUAL="$(sha256sum "${OUT}" | cut -d' ' -f1)"
    echo "注意: 本版本无预登记 sha256 基线。"
    echo "实际值: ${ACTUAL}"
    echo "请核验后登记到本脚本基线表与 PKGBUILD 的 sha256sums。"
fi
