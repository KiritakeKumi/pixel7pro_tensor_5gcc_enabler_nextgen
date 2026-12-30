#!/system/bin/sh
# The phone process caches carrier config per SIM and would keep the stock NR
# setting for known SIMs. Drop the cache once after install and after an OTA.
MODDIR=${0%/*}
[ ! -e "$MODDIR/skip_mount" ] && [ -f "$MODDIR/system/product/etc/CarrierSettings/default.pb" ] || exit 0
build=$(getprop ro.vendor.build.fingerprint)
[ "$(cat "$MODDIR/cache_cleared" 2>/dev/null)" != "$build" ] || exit 0
rm -f /data/user_de/0/com.android.phone/files/carrierconfig-com.google.android.carrier-*.xml &&
  printf '%s\n' "$build" > "$MODDIR/cache_cleared"
