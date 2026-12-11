#!/system/bin/sh
# Helpers for winboot -- the OPD2413 Windows launcher.
# (C) 2026 Hosino. GPL-2.0-only.
#
# Only POSIX sh plus the applets Android ships (toybox) or KernelSU bundles
# (busybox) are used here. No bashisms, no GNU-only flags.

# ---------------------------------------------------------------- output

wb_note() { printf '%s: %s\n' "$WB_PROG" "$*" >&2; wb_filelog "WARN $*"; }

wb_die() {
	printf '%s: %s\n' "$WB_PROG" "$*" >&2
	wb_filelog "FAIL $*"
	exit 1
}

wb_say() {
	printf '%s\n' "$*"
	[ "${WB_QUIET_LOG:-0}" = 1 ] || wb_filelog "$*"
}

# The journal is best effort: a read-only /data must not break the switch.
wb_filelog() {
	[ -n "${WB_STORE:-}" ] && [ -d "${WB_STORE:-}" ] || return 0
	printf '%s %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo --)" "$*" \
		>> "$WB_STORE/journal.log" 2>/dev/null || :
}

# ---------------------------------------------------------------- device

# The active slot is observed, never assigned: this launcher works on whatever
# slot the bootloader says it booted from.
wb_slot() {
	# Offline fixtures: WB_FIXTURE_DIR holds plain files and a "slot" file.
	if [ -n "${WB_FIXTURE_DIR:-}" ]; then
		cat "$WB_FIXTURE_DIR/slot" 2>/dev/null
		return
	fi
	# Android answers this straight from the kernel command line record; it is
	# the cheapest and most reliable source, so it is asked first.
	ws_raw=$(getprop ro.boot.slot_suffix 2>/dev/null)
	case $ws_raw in _a|_b) printf '%s' "$ws_raw"; return 0 ;; esac

	# Not every boot path has getprop: an initramfs does not. Then read the
	# kernel record. /proc/bootconfig writes it as androidboot.slot_suffix =
	# "_a" -- spaces and quotes included, and toybox sed has no GNU "\?" to
	# skip them. Strip the quotes, squeeze the blanks, match the token whole.
	ws_raw=
	for ws_src in /proc/bootconfig /proc/cmdline /proc/device-tree/chosen/bootargs; do
		[ -r "$ws_src" ] || continue
		ws_hit=$(tr -d '\000"' < "$ws_src" 2>/dev/null | tr -s ' \t' '  ' 2>/dev/null |
			grep -o 'androidboot\.slot_suffix *= *_[ab]' 2>/dev/null | tail -n 1 |
			sed 's/.*\(_[ab]\)$/\1/')
		[ -n "$ws_hit" ] || continue
		if [ -n "$ws_raw" ] && [ "$ws_raw" != "$ws_hit" ]; then
			return 1        # two different claims: refuse to guess
		fi
		ws_raw=$ws_hit
	done
	# A mainline kernel gets no slot_suffix; fall back to the GPT active bit,
	# the same one the bootloader itself uses.
	[ -n "$ws_raw" ] || ws_raw=$(wb_slot_gpt)
	case $ws_raw in _a|_b) printf '%s' "$ws_raw"; return 0 ;; esac
	return 1
}

wb_part_flags() {
	lsblk -dno PARTFLAGS "$1" 2>/dev/null ||
		blkid -p -s PART_ENTRY_FLAGS -o value "$1" 2>/dev/null
}

wb_slot_gpt() {
	wg_seen=
	for wg_cand in _a _b; do
		wg_dev=$(wb_dev "boot$wg_cand") || continue
		wg_flags=$(wb_part_flags "$wg_dev")
		case $wg_flags in 0x*) ;; *) continue ;; esac
		# bit 50 marks the active slot, bit 55 marks an unbootable one
		[ $((wg_flags & 0x0004000000000000)) -ne 0 ] || continue
		[ $((wg_flags & 0x0080000000000000)) -eq 0 ] || continue
		[ -z "$wg_seen" ] || return 1
		wg_seen=$wg_cand
	done
	[ -n "$wg_seen" ] && printf '%s' "$wg_seen"
}

# by-name is the normal path; the uevent walk covers initramfs-style boot.
wb_dev() {
	wd_label=$1
	if [ -n "${WB_FIXTURE_DIR:-}" ]; then
		[ -f "$WB_FIXTURE_DIR/$wd_label" ] || return 1
		printf '%s\n' "$WB_FIXTURE_DIR/$wd_label"
		return 0
	fi
	for wd_base in /dev/block/by-name /dev/disk/by-partlabel; do
		[ -e "$wd_base/$wd_label" ] || continue
		readlink -f "$wd_base/$wd_label"
		return 0
	done
	for wd_ue in /sys/class/block/*/uevent; do
		[ -e "$wd_ue" ] || continue
		grep -qx "PARTNAME=$wd_label" "$wd_ue" 2>/dev/null || continue
		printf '/dev/%s\n' "$(basename "${wd_ue%/uevent}")"
		return 0
	done
	return 1
}

wb_dev_bytes() {
	if [ -n "${WB_FIXTURE_DIR:-}" ]; then
		stat -c %s "$1" 2>/dev/null && return 0
	fi
	blockdev --getsize64 "$1" 2>/dev/null && return 0
	wd_node=$(basename "$(readlink -f "$1")")
	[ -r "/sys/class/block/$wd_node/size" ] || return 1
	awk '{ print $1 * 512 }' "/sys/class/block/$wd_node/size" 2>/dev/null
}

# ---------------------------------------------------------------- hashing

wb_sha_file() { sha256sum "$1" | cut -c1-64; }

# Hash a whole partition. The AVB footer lives in the last 64 bytes, so a
# content-sized read would miss a stale footer: always cover the full device.
wb_sha_dev() {
	ws_dev=$1 ws_len=$2
	if [ $((ws_len % 1048576)) -eq 0 ]; then
		dd if="$ws_dev" bs=1048576 count=$((ws_len / 1048576)) 2>/dev/null
	else
		dd if="$ws_dev" bs=4096 count=$(((ws_len + 4095) / 4096)) 2>/dev/null |
			dd bs=1 count="$ws_len" 2>/dev/null
	fi | sha256sum | cut -c1-64
}

# ---------------------------------------------------------------- archive

# An archive is usable only when all three images exist and match its manifest.
# A set that fails this test is never written to a partition.
wb_archive_ok() {
	wk_dir=$1
	[ -d "$wk_dir" ] || return 1
	[ -f "$wk_dir/SHA256SUMS" ] || return 1
	wk_rc=0
	for wk_n in boot init_boot vendor_boot; do
		wk_want=$(wb_archive_sha "$wk_dir" "$wk_n")
		if [ -z "$wk_want" ] || [ ! -f "$wk_dir/$wk_n.img" ]; then
			wk_rc=1; continue
		fi
		[ "$(wb_sha_file "$wk_dir/$wk_n.img")" = "$wk_want" ] || wk_rc=1
	done
	return $wk_rc
}

wb_archive_sha() {
	sed -n "s/^\([0-9a-f]\{64\}\)  *$2\.img$/\1/p" "$1/SHA256SUMS" 2>/dev/null | head -n 1
}

# ---------------------------------------------------------------- image

# A Windows boot image is only acceptable if it is exactly one partition long
# and ends with a signed weregild: the 64-byte AVB footer struct whose magic
# is "AVBf". vbmeta chains boot, so an image without it is rejected by the
# bootloader even when unlocked.
wb_img_footer() {
	wd_file=$1
	[ -f "$wd_file" ] || return 1
	tail -c 64 "$wd_file" 2>/dev/null | head -c 4 | grep -q 'AVBf'
}

wb_img_check() {
	wi_img=$1 wi_dev=$2
	[ -f "$wi_img" ] || wb_die "镜像不存在: $wi_img"
	[ -f "$WB_FILES/SHA256SUMS" ] || wb_die "缺少 SHA256SUMS: $WB_FILES/SHA256SUMS"

	wi_want=$(sed -n "s/^\([0-9a-f]\{64\}\)  *$(basename "$wi_img")$/\1/p" \
		"$WB_FILES/SHA256SUMS" | head -n 1)
	[ -n "$wi_want" ] || wb_die "SHA256SUMS 里没有 $(basename "$wi_img") 的记录"
	wi_got=$(wb_sha_file "$wi_img")
	[ "$wi_got" = "$wi_want" ] || wb_die "镜像已损坏: $wi_got != $wi_want"

	wi_len=$(wb_dev_bytes "$wi_dev") || wb_die "读不出 $wi_dev 的大小"
	wi_size=$(stat -c %s "$wi_img" 2>/dev/null)
	[ "$wi_size" = "$wi_len" ] ||
		wb_die "镜像 $wi_size 字节，boot 分区 $wi_len 字节，两者必须相等"
	wb_img_footer "$wi_img" ||
		wb_die "镜像尾部没有 AVB 页脚（应为 AVBf），bootloader 会拒绝，不写入"
}

# ---------------------------------------------------------------- power

wb_reboot() {
	if [ -n "${WB_FIXTURE_DIR:-}" ]; then
		: > "$WB_FIXTURE_DIR/.rebooted"
		wb_say "夹具模式：只记一次重启，不真的重启"
		return 0
	fi
	if [ "${WB_NO_REBOOT:-0}" = 1 ] || [ "${WB_DRY:-0}" = 1 ]; then
		wb_say "未重启：下次开机生效"
		return 0
	fi
	wb_say "正在重启…"
	sync
	if [ -e /system/build.prop ] || [ -d /system/bin ]; then
		svc power reboot || wb_die "镜像已写好，但重启失败，请手动重启"
	else
		reboot || wb_die "镜像已写好，但重启失败，请手动重启"
	fi
}
