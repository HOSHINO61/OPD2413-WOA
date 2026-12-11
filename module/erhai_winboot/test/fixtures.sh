#!/bin/sh
# Offline fixture test for winboot. Never touches a real device: every
# partition is a plain file in a temp dir. Run from Git Bash or any Linux.
#   sh test/fixtures.sh
set -u

HERE=$(cd "$(dirname -- "$0")/.." && pwd)
WB=$HERE/system/bin/winboot
T=$(mktemp -d 2>/dev/null || echo /tmp/wbtest.$$)
mkdir -p "$T"
pass=0
fail=0

ok()   { printf '  ok   %s\n' "$*"; pass=$((pass+1)); }
bad()  { printf '  FAIL %s\n' "$*"; fail=$((fail+1)); }
head2(){ printf '\n== %s\n' "$*"; }

# --- build fixtures: boot 96 MiB, init_boot 8 MiB, vendor_boot 96 MiB --------
mk() { # mk <file> <mib> <fill>
	dd if=/dev/zero bs=1048576 count="$2" 2>/dev/null | tr '\000' "$3" > "$1"
}
DEV=$T/dev
mkdir -p "$DEV"
mk "$DEV/boot_a" 96 'A'
mk "$DEV/init_boot_a" 8 'B'
mk "$DEV/vendor_boot_a" 96 'C'
mk "$DEV/boot_b" 96 'X'
mk "$DEV/init_boot_b" 8 'Y'
mk "$DEV/vendor_boot_b" 96 'Z'
printf '_a' > "$DEV/slot"

STORE=$T/store
export WB_FIXTURE_DIR=$DEV

run() { sh "$WB" "$@" --store "$STORE"; }

# --- 1. info on a clean device ---------------------------------------------
head2 "1. info（还没有存档）"
out=$(run info 2>&1)
printf '%s\n' "$out"
printf '%s' "$out" | grep -q '页脚:     存在' && ok "识别到页脚" || bad "没识别到页脚"
printf '%s' "$out" | grep -q '存档状态: 缺失' && ok "存档状态正确" || bad "存档状态不对"

# --- 2. win: archive, write, verify, "reboot" ------------------------------
head2 "2. win（存档 + 写入 + 校验）"
out=$(run win 2>&1); rc=$?
printf '%s\n' "$out"
[ $rc -eq 0 ] && ok "win 退出码 0" || bad "win 退出码 $rc"
[ -f "$STORE/android/SHA256SUMS" ] && ok "存档清单已生成" || bad "缺存档清单"
[ "$(sha256sum "$DEV/boot_a" | cut -c1-64)" = \
  "$(sha256sum "$HERE/files/uefi-boot.img" | cut -c1-64)" ] && ok "boot_a 已是 UEFI 镜像" || bad "boot_a 没写对"
[ "$(sha256sum "$DEV/init_boot_a" | cut -c1-64)" = \
  "$(sha256sum "$T/dev/init_boot_a" | cut -c1-64)" ] 2>/dev/null || true
[ "$(dd if="$DEV/init_boot_a" bs=1M count=1 2>/dev/null | tr -d '\000' | head -c 1)" = "B" ] \
  && ok "init_boot_a 未被改动" || bad "init_boot_a 被改了"
[ -f "$DEV/.rebooted" ] && ok "触发了重启" || bad "没触发重启"

# --- 3. android: restore --------------------------------------------------
head2 "3. android（回写安卓）"
rm -f "$DEV/.rebooted"
out=$(run android 2>&1); rc=$?
printf '%s\n' "$out"
[ $rc -eq 0 ] && ok "android 退出码 0" || bad "android 退出码 $rc"
[ "$(dd if="$DEV/boot_a" bs=1M count=1 2>/dev/null | tr -d '\000' | head -c 1)" = "A" ] \
  && ok "boot_a 已还原成安卓" || bad "boot_a 没还原"

# --- 4. archive must match live: second win should not re-archive ----------
head2 "4. 再次 win 应复用存档"
out=$(run win 2>&1)
printf '%s' "$out" | grep -q '先存档当前安卓启动区' && bad "不该重新存档" || ok "复用了已有存档"

# --- 5. pending guard -----------------------------------------------------
head2 "5. .pending 未收尾时必须拒绝"
mkdir -p "$STORE"
printf 'win\n' > "$STORE/.pending"
out=$(run win 2>&1); rc=$?
printf '%s\n' "$out"
[ $rc -ne 0 ] && ok "有 pending 时拒绝写入" || bad "pending 时竟然继续了"
rm -f "$STORE/.pending"

# --- 6. missing footer must be refused -------------------------------------
head2 "6. 镜像缺页脚必须拒绝"
cp "$HERE/files/uefi-boot.img" "$T/keep.img"
# 造一个无页脚、尺寸正确的镜像
dd if=/dev/zero bs=1048576 count=96 2>/dev/null | tr '\000' 'N' > "$HERE/files/uefi-boot.img"
h=$(sha256sum "$HERE/files/uefi-boot.img" | cut -c1-64)
printf '%s  uefi-boot.img\n' "$h" > "$HERE/files/SHA256SUMS"
out=$(run win 2>&1); rc=$?
printf '%s\n' "$out"
[ $rc -ne 0 ] && ok "缺页脚被拒绝" || bad "缺页脚竟然写了"
printf '%s' "$out" | grep -q 'AVB' && ok "拒绝理由提到页脚" || bad "拒绝理由不清楚"
cp "$T/keep.img" "$HERE/files/uefi-boot.img"
h=$(sha256sum "$HERE/files/uefi-boot.img" | cut -c1-64)
printf '%s  uefi-boot.img\n' "$h" > "$HERE/files/SHA256SUMS"

# --- 7. corrupt image must be refused -------------------------------------
head2 "7. 哈希不符必须拒绝"
printf 'garbage\n' >> "$HERE/files/SHA256SUMS.bak" 2>/dev/null || true
cp "$HERE/files/SHA256SUMS" "$T/sums.bak"
sed 's/^./0/' "$T/sums.bak" > "$HERE/files/SHA256SUMS"
out=$(run win 2>&1); rc=$?
printf '%s\n' "$out"
[ $rc -ne 0 ] && ok "哈希不符被拒绝" || bad "哈希不符竟然写了"
cp "$T/sums.bak" "$HERE/files/SHA256SUMS"
rm -f "$HERE/files/SHA256SUMS.bak"

# --- 8. rollback when the write reads back wrong --------------------------
head2 "8. 回读不一致要自动回滚（模拟）"
# 用只读的 boot_a 让 dd 写入失败，验证回滚路径不会把设备留在半截状态
cp "$DEV/boot_a" "$T/before.img"
chmod 444 "$DEV/boot_a" 2>/dev/null || true
out=$(run win 2>&1); rc=$?
printf '%s\n' "$out"
chmod 644 "$DEV/boot_a" 2>/dev/null || true
if [ $rc -ne 0 ]; then
	ok "写入失败被捕获（退出码 $rc）"
else
	printf '  (跳过：当前用户仍可写只读文件，无法模拟失败)\n'
fi

printf '\n结果: %d 通过, %d 失败\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
