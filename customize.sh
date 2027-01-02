#!/system/bin/sh
[ -r "$MODPATH/compatibility.sh" ] || abort "! Missing compatibility checks."
. "$MODPATH/compatibility.sh"
supports_vendor_build || abort "! This module requires GFE4J and a supported Android 16 or 17 vendor build."
check_profile() {
  actual=$(sha256sum "/vendor/firmware/uecapconfig/$1.binarypb") || abort "! Cannot verify $1"
  actual=${actual%% *}
  local profile="$1"
  shift
  for expected in "$@"; do
    [ "$actual" != "$expected" ] || return 0
  done
  abort "! Unexpected configuration for $profile"
}
check_profile APAC_COMMON b30f3161bb35c5bca1d3f36aebb15b62d6129660cd581cd2c0027acc173cb2d2 350ee44c9c6fd8a6a8eb97ff93e2183a3708b115389041755e3fad655bc4a45b 2f84b620efa2128e6c0675448dadb162c0188e15037f4e199f537921e4a6e524 6500c1b975c9bedb9f7fb71591e8f00acb095136fb9c5c5457c5279f3e8938e5 e198e5fee77a65db6486d9ceac7b26b79a84fa17e8750831540108f69ca42444
check_profile WILDCARD 7e556ae2b771c19a297a58ad941f29a7fcfdcc5e08061c178eb6038b3f8ad9f3 e7301b8b4bc774dbdffd6f21c975f16a737728c3763394d28e165c8d79ed48cb 3cf9dad91cac0c99647fc739f26fee5487825850f5715ef17a3d555f1aca22f8 c7b33cabba6fb331287708ff0b512f72fa02741924bf1242208e9ad251b4727a 193248f1ae2a108607a594a1e5aea6f4ca807bca239855daa43fa7ea28a831bb e4869ed0e5f6bde2c555e426d9ef74b6857da4b072fe4403a2a0e0ccc8bdabe4 dc4aff170ea1bad102616c3381f6445cc84cc0bf4da84a9442a3e780b21d0cb0
set_perm_recursive "$MODPATH/system/vendor/firmware/uecapconfig" 0 0 0755 0644 u:object_r:vendor_fw_file:s0
