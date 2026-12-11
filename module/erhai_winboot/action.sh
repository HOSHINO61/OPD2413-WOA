#!/system/bin/sh
# KernelSU 动作按钮：一点就进 Windows。
# (C) 2026 Hosino · GPL-2.0-only
MODDIR=${0%/*}
exec sh "$MODDIR/system/bin/winboot" win
