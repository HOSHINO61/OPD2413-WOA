#!/system/bin/sh
# winboot 安装脚本：设权限、报镜像大小。
# (C) 2026 Hosino · GPL-2.0-only
SKIPUNZIP=0

ui_print "- winboot: OPD2413 的 Windows 启动器"

set_perm_recursive "$MODPATH/system/bin" 0 0 0755 0755
set_perm "$MODPATH/action.sh" 0 0 0755
chmod 0644 "$MODPATH/files/uefi-boot.img"
chmod 0644 "$MODPATH/files/SHA256SUMS"

ui_print "- 内置镜像: $(wc -c < "$MODPATH/files/uefi-boot.img") 字节"
ui_print "- 装好了。到 KernelSU 管理器打开模块界面，或直接按动作按钮。"
