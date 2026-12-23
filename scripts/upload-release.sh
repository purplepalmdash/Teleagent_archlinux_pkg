#!/usr/bin/env bash
# 将构建产物上传到当前 tag 对应的 GitHub Release（手动备用路径）。
#
# 注意：CI 的 release job 已改用 softprops/action-gh-release（GITHUB_TOKEN）。
# 本脚本仅供维护者手动发布时使用，且令牌有限制：
#   - 细粒度 PAT **不能**上传 Release 资产（恒 404，GitHub 已知限制，
#     尽管可创建 Release）——实测 2026-11；请用经典 PAT 或 gh auth。
#   - GITHUB_TOKEN（CI 内置）理论上可用，但手写 curl 在 run #8 中被 4xx
#     拒绝（未完全定性），故 CI 侧不再使用本脚本。
#
# 用法:
#   GITHUB_TOKEN=*** TAG=v3.2.0-1 REPO=owner/repo ./scripts/upload-release.sh [pkg文件]
#
# 行为:
#   - 默认取当前目录 teleagent-*-x86_64.pkg.tar.zst（也可显式传路径）
#   - 生成 sha256sums.txt 一并上传（供下载者校验）
#   - Release 不存在则创建（有 RELEASE_NOTES-<ver>.md 则用作正文）
#   - 幂等：先删除同名旧资产再上传（重跑安全）
set -euo pipefail

: "${GITHUB_TOKEN:?需要 GITHUB_TOKEN}" "${TAG:?需要 TAG（如 v3.2.0-1）}" "${REPO:?需要 REPO（owner/repo）}"

api="https://api.github.com/repos/$REPO"
auth=(-H "Authorization: Bearer $GITHUB_TOKEN"
      -H "Accept: application/vnd.github+json"
      -H "X-GitHub-Api-Version: 2022-11-28")

# --- 定位包文件 ---
pkg="${1:-}"
if [ -z "$pkg" ]; then
    pkg=$(ls teleagent-*-x86_64.pkg.tar.zst 2>/dev/null | head -1 || true)
fi
if [ -z "$pkg" ] || [ ! -f "$pkg" ]; then
    echo "错误: 未找到包文件（teleagent-*-x86_64.pkg.tar.zst）" >&2
    exit 1
fi

sha256sum "$pkg" > sha256sums.txt
echo "sha256: $(cat sha256sums.txt)"
files=("$pkg" sha256sums.txt)

# --- 确保 Release 存在 ---
rid=$(curl -sf "${auth[@]}" "$api/releases/tags/$TAG" 2>/dev/null \
      | jq -r '.id // empty' 2>/dev/null || true)
if [ -z "$rid" ]; then
    ver="${TAG#v}"
    notes="RELEASE_NOTES-$ver.md"
    if [ -f "$notes" ]; then
        payload=$(jq -Rs --arg t "$TAG" \
          '{tag_name:$t, name:$t, body:., draft:false, prerelease:false}' "$notes")
    else
        payload=$(jq -n --arg t "$TAG" '{tag_name:$t}')
    fi
    rid=$(printf '%s' "$payload" | curl -sf -X POST "${auth[@]}" \
          -H 'Content-Type: application/json' -d @- "$api/releases" | jq -r '.id')
    echo "已创建 Release: id=$rid"
else
    echo "Release 已存在: id=$rid"
fi

# --- 幂等上传（先删同名旧资产）---
for f in "${files[@]}"; do
    olds=$(curl -sf "${auth[@]}" "$api/releases/$rid/assets" 2>/dev/null \
          | jq -r --arg n "$f" '.[] | select(.name==$n) | .id' 2>/dev/null || true)
    for aid in $olds; do
        curl -sf -X DELETE "${auth[@]}" "$api/releases/assets/$aid" > /dev/null
        echo "已删除旧资产: $f (id=$aid)"
    done
    curl -sf -X POST "${auth[@]}" \
         -H 'Content-Type: application/octet-stream' \
         -T "$f" \
         "$api/releases/$rid/assets?name=$f&label=$f" > /dev/null
    echo "已上传: $f"
done

echo "完成: https://github.com/$REPO/releases/tag/$TAG"
