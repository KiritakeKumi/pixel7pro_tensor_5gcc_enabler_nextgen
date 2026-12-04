supports_vendor_build() {
  [ "$(getprop ro.boot.hardware.sku)" = GFE4J ] || return 1
  case "$(getprop ro.vendor.build.fingerprint)" in
    google/cheetah/cheetah:16/BP4A.251205.006/14401865:user/release-keys|\
    google/cheetah/cheetah:17/CP4A.261205.008.B2/16937301:user/release-keys)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}
