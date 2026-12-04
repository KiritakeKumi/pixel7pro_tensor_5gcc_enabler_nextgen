#!/system/bin/sh
MODDIR=${0%/*}
if [ -r "$MODDIR/compatibility.sh" ] && . "$MODDIR/compatibility.sh" && supports_vendor_build; then
  rm -f "$MODDIR/skip_mount"
else
  touch "$MODDIR/skip_mount"
fi
