#!/system/bin/sh
# Cached carrier configs still carry the NR setting. User 0 storage is not
# available yet when this runs, so wait for boot to finish.
(
  until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 2; done
  rm -f /data/user_de/0/com.android.phone/files/carrierconfig-com.google.android.carrier-*.xml
) &
