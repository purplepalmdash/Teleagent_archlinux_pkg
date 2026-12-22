#!/usr/bin/env bash
# TeleAgent 启动器（Arch Linux 重打包版）
# 安装位置：/usr/bin/teleagent
#
# 移植自官方 deb postinst 生成的 /opt/TeleAgent/teleagent-launcher，处置如下
# （详见 docs/03-implementation.md §4、docs/02-technical.md §1.4）：
#   - 删除 aarch64 Mali libgbm 修复段（x86_64 专属问题，官方代码亦按架构挡掉）
#   - Wayland 策略反转：默认原生 Wayland（Electron 43 + fcitx5/ibus 支持良好）；
#     TELEAGENT_FORCE_X11=1 时强制 --ozone-platform=x11（XWayland 逃生门）
#   - 保留官方 TELEAGENT_KEEP_WAYLAND=1 环境变量的兼容语义（默认即原生，无需动作）
#   - 原样保留 GTK_IM_MODULE 输入法探测（解决"界面正常但中文打不进去"）
#
# 诊断：导出 TELEAGENT_LAUNCHER_USED=1 与 TELEAGENT_OZONE_REASON
#       （default / force-x11 / explicit）

APP_BIN='/opt/TeleAgent/teleagent'

export TELEAGENT_LAUNCHER_USED=1
export TELEAGENT_OZONE_REASON=default

# 用户显式指定 ozone 平台时一律透传，不做任何干预
explicit_ozone=0
for launch_arg in "$@"; do
    case "$launch_arg" in
        --) break ;;
        --ozone-platform|--ozone-platform=*) explicit_ozone=1; break ;;
    esac
done

if [ "$explicit_ozone" = '1' ]; then
    export TELEAGENT_OZONE_REASON=explicit
elif [ "${TELEAGENT_FORCE_X11:-0}" = '1' ]; then
    set -- --ozone-platform=x11 "$@"
    export TELEAGENT_OZONE_REASON=force-x11
fi

# GTK 输入法模块探测（与官方 launcher / linux-window-compat.ts resolveGtkImModule()
# 判定一致：只认 fcitx / fcitx5 / ibus；已设值一律尊重）
if [ -z "$GTK_IM_MODULE" ]; then
    case "$XMODIFIERS" in
        *@im=fcitx*) export GTK_IM_MODULE=fcitx ;;
        *@im=ibus*) export GTK_IM_MODULE=ibus ;;
        *)
            case "$QT_IM_MODULE" in
                fcitx*) export GTK_IM_MODULE=fcitx ;;
                ibus) export GTK_IM_MODULE=ibus ;;
            esac
            ;;
    esac
fi

exec "$APP_BIN" "$@"
