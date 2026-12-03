#!/system/bin/sh
MODDIR=${0%/*}
if ! { [ "$(getprop ro.boot.hardware.sku)" = GFE4J ] && [ "$(getprop ro.vendor.build.fingerprint)" = 'google/cheetah/cheetah:16/BP4A.251205.006/14401865:user/release-keys' ]; }; then
  touch "$MODDIR/skip_mount"
fi
