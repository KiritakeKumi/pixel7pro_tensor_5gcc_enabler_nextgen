#!/system/bin/sh
MODDIR=${0%/*}
if [ -r "$MODDIR/compatibility.sh" ] && . "$MODDIR/compatibility.sh" && supports_vendor_build; then
  rm -f "$MODDIR/skip_mount"
  # On failure the NR part is left out and the CA profiles still load.
  . "$MODDIR/nr_enable.sh" && nr_enable "$MODDIR" && nr_mount "$MODDIR" || log -t p7pro_nr "NR enablement was not applied"
else
  touch "$MODDIR/skip_mount"
fi
