#!/system/bin/sh
# The NV names and values follow Shannon Modem Tweaks 0.2.3 (GPL-3.0).
# https://github.com/davwheat/shannon-pixel-modem-tweaks-app

set -u
umask 077

moddir=${0%/*}
state_dir=/data/adb/p7pro_gfe4j_ca_pc15
backup=$state_dir/original
router=/dev/umts_router
bands='!NRCOMM_PC1DOT5_SUPPORTED_BANDS'
count='!NRCOMM_PC1DOT5_SUPPORTED_BANDS_NUM'
tested_vendor='google/cheetah/cheetah:17/CP4A.261205.008.B2/16937301:user/release-keys'
tested_modem='g5300q-260818-261007-B-16536936'
target='29,00
4D,00
4E,00
29,00
4D,00
4E,00
03
03'

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

# One bounded exchange at a time. An AT wakeup can produce its own OK.
at_exchange() (
  (
    sleep 0.3
    timeout 1 sh -c 'printf "AT\r" > "$1"' sh "$router" || exit 1
    sleep 0.5
    timeout 1 sh -c 'printf "%s\r" "$1" > "$2"' sh "$1" "$router"
  ) &
  writer=$!
  timeout 4 sh -c 'while true; do cat "$1"; sleep 0.1; done' sh "$router" 2>/dev/null | tr -d '\r'
  wait "$writer"
)

read_nv_once() (
  name=$1
  size=$2
  response=$(at_exchange "AT+GOOGGETNV=\"$name\"") || return 1
  printf '%s\n' "$response" | awk -F '"' -v name="$name" -v size="$size" '
    $0 == "OK" && seen { complete = 1 }
    $0 ~ /^(ERROR|\+CME ERROR)/ && seen { failed = 1 }
    $1 == "+GOOGGETNV: " && $2 == name && $3 ~ /^,[0-9]+,$/ {
      seen = 1
      index_number = substr($3, 2, length($3) - 2) + 0
      if (index_number >= size) next
      if (++found[index_number] > 1 || NF != 5 || $5 != "") failed = 1
      value = toupper($4)
      if (size == 1 && value !~ /^[0-9A-F][0-9A-F]$/) failed = 1
      if (size == 3 && value !~ /^[0-9A-F][0-9A-F],[0-9A-F][0-9A-F]$/) failed = 1
      bytes[index_number] = value
    }
    END {
      if (!complete || failed) exit 1
      for (i = 0; i < size; i++) if (!found[i]) exit 1
      for (i = 0; i < size; i++) print bytes[i]
    }'
)

read_nv() {
  read_nv_once "$1" "$2" || read_nv_once "$1" "$2" || read_nv_once "$1" "$2" || {
    printf 'Readback unavailable for %s.\n' "$1" >&2
    return 1
  }
}

read_state() (
  read_nv "$bands" 3 && read_nv "${bands}_DS" 3 &&
    read_nv "$count" 1 && read_nv "${count}_DS" 1
)

valid_state() {
  printf '%s\n' "$1" | awk '
    NR <= 6 && !/^[0-9A-F][0-9A-F],[0-9A-F][0-9A-F]$/ { failed = 1 }
    NR > 6 && !/^[0-9A-F][0-9A-F]$/ { failed = 1 }
    END { exit (failed || NR != 8) }'
}

write_state() (
  # Write the lists first and the counts last. Only change differing entries.
  commands=$(printf '%s\n%s\n' "$1" "$2" | awk -v bands="$bands" -v count="$count" '
    NR <= 8 { desired[NR] = $0; next }
    desired[NR - 8] != $0 {
      row = NR - 9
      if (row < 6) print bands (row < 3 ? "" : "_DS"), row % 3, desired[row + 1]
      else print count (row == 6 ? "" : "_DS"), 0, desired[row + 1]
    }') || return 1

  if [ -n "$commands" ]; then
    while read -r name idx value; do
      response=$(at_exchange "AT+GOOGSETNV=\"$name\",$idx,\"$value\"") || return 1
      # An OK may belong to the wakeup. The full readback below verifies the write.
      printf '%s\n' "$response" | awk '
        $0 == "OK" { ok++ }
        $0 ~ /^(ERROR|\+CME ERROR)/ { failed = 1 }
        END { exit (failed || !ok) }' || return 1
    done <<EOF
$commands
EOF
  fi
  verified=$(read_state) && [ "$verified" = "$1" ]
)

restore_state() {
  write_state "$original" "$1" || return 1
  rm -f "$backup" && sync
}

case ${1:-} in
  status|enable|restore) action=$1 ;;
  *) die 'Usage: pc15.sh status|enable|restore' ;;
esac
[ "$#" -eq 1 ] || die 'Usage: pc15.sh status|enable|restore'
[ "$(id -u)" = 0 ] || die 'Run as root.'
[ -r "$moddir/compatibility.sh" ] || die 'Missing module compatibility check.'
. "$moddir/compatibility.sh"
supports_vendor_build || die 'Unsupported Pixel 7 Pro vendor build.'
[ -c "$router" ] || die 'The Shannon modem port is unavailable.'
if [ "$action" != status ]; then
  [ "$(getprop ro.vendor.build.fingerprint)" = "$tested_vendor" ] || die 'PC1.5 writes are limited to the tested Android 17 vendor build.'
  case $(getprop gsm.version.baseband) in
    "$tested_modem"|"$tested_modem,$tested_modem") ;;
    *) die 'PC1.5 writes are limited to the tested baseband.' ;;
  esac
fi

mkdir -p "$state_dir" || die 'Could not open PC1.5 state directory.'
exec 9>"$state_dir/lock" || die 'Could not open the PC1.5 lock.'
# mksh keeps fd 9 open in the parent but does not export it to child programs.
flock -n 0 <&9 || die 'Another PC1.5 operation is running.'
current=$(read_state) || die 'Could not read all eight PC1.5 values. No NV values were written.'

if [ "$action" = status ]; then
  printf 'SIM1 bands [0–2], SIM2 bands [0–2], SIM1 count, SIM2 count:\n%s\n' "$current"
  if [ "$current" = "$target" ]; then
    printf 'Experimental band list is set. Actual RF power is unverified.\n'
  fi
  [ ! -f "$backup" ] || printf 'Original NV backup: %s\n' "$backup"
  exit 0
fi

if [ -f "$backup" ]; then
  original=$(cat "$backup") && valid_state "$original" || die "Invalid PC1.5 backup at $backup."
  if [ "$action" = restore ]; then
    restore_state "$current" || die "Restore could not be verified. Backup retained at $backup."
    printf 'Restored and verified the original PC1.5 NV values. Reboot before retesting.\n'
    exit 0
  fi
  [ "$current" = "$target" ] || die "An earlier change is incomplete or has drifted. Run restore first. Backup: $backup."
  printf 'Experimental PC1.5 band list is already set.\n'
  exit 0
fi

[ "$action" = enable ] || die 'No original values are backed up. No NV values were written.'
[ "$current" != "$target" ] || die 'The experimental band list is already set without a backup. No NV values were written.'
original=$current
printf '%s\n' "$original" > "$backup.tmp" && mv -f "$backup.tmp" "$backup" && sync ||
  die 'Could not save the original values. No NV values were written.'

if write_state "$target" "$current"; then
  printf 'Set and verified n41/n77/n78 PC1.5 NV lists for both SIMs. Reboot before RF testing.\n'
  exit 0
fi

if current=$(read_state) && restore_state "$current"; then
  die 'Enable failed. The original PC1.5 NV values were restored and verified.'
fi
die "Enable failed and rollback could not be verified. Backup retained at $backup. Run restore when the modem is available."
