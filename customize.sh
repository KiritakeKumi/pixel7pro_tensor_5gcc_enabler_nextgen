#!/system/bin/sh
[ "$(getprop ro.boot.hardware.sku)" = GFE4J ] && [ "$(getprop ro.vendor.build.fingerprint)" = 'google/cheetah/cheetah:16/BP4A.251205.006/14401865:user/release-keys' ] || abort "! This module requires GFE4J and the matching vendor build."
check_profile() {
  actual=$(sha256sum "/vendor/firmware/uecapconfig/$1.binarypb") || abort "! Cannot verify $1"
  actual=${actual%% *}
  [ "$actual" = "$2" ] || [ "$actual" = "$3" ] || [ "$actual" = "$4" ] || abort "! Unexpected configuration for $1"
}
check_profile APAC_COMMON b30f3161bb35c5bca1d3f36aebb15b62d6129660cd581cd2c0027acc173cb2d2 350ee44c9c6fd8a6a8eb97ff93e2183a3708b115389041755e3fad655bc4a45b 2f84b620efa2128e6c0675448dadb162c0188e15037f4e199f537921e4a6e524
check_profile WILDCARD 7e556ae2b771c19a297a58ad941f29a7fcfdcc5e08061c178eb6038b3f8ad9f3 3cf9dad91cac0c99647fc739f26fee5487825850f5715ef17a3d555f1aca22f8 c7b33cabba6fb331287708ff0b512f72fa02741924bf1242208e9ad251b4727a
set_perm_recursive "$MODPATH/system/vendor/firmware/uecapconfig" 0 0 0755 0644 u:object_r:vendor_fw_file:s0
