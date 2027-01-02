#!/system/bin/sh
# Turns on NR (NSA + SA) for carriers Google ships without it. Sourced by
# post-fs-data.sh, before Magisk mounts anything, so /product and /vendor are
# still stock and the overlay always matches the running build.
#
# Framework: CarrierSettings/default.pb only grants NSA, and every carrier that
#   does not set carrier_nr_availabilities_int_array inherits it.
# Modem: cfg.db maps a carrier to a manifest, an ordered list of NV layers.
#   Unlisted carriers fall back to carrier 0 ("wildcard"), which has NR off.
#   It is pointed at Google's own, otherwise unused, wildcard_5gsa manifest.
#   Carriers with a manifest of their own but NR off keep it, with the
#   wildcard-5g and wildcard-5gsa layers added on top.
#   Selected carriers on the NSA-only wildcard_5g move to wildcard_5gsa.
#   Selected carriers with an NSA-only manifest of their own get the
#   wildcard-5gsa layer on top.

nr_settings=/product/etc/CarrierSettings/default.pb
nr_modem=/vendor/firmware/carrierconfig

# Own manifest, NR off. Private networks and carriers whose CarrierSettings
# explicitly disable NR (Dish private, ESN, Kena, CBRS, Cloudcore) are left out.
nr_carriers='cn_cmcc cn_cu tw_apt kr_kt in_bsnl my_unifi tr_vf tr_telekom si_t2
  at_help at_tchibo pm_spm ag_apua gh_mtn us_cellularone us_unionwireless
  us_truphone zz_truphone'

# Carrier ids on the shared NSA-only wildcard_5g manifest that also support SA.
# 767: China Mobile Hong Kong.
nr_sa_carriers='767'

# Own manifest that already has the NSA layer, only the SA layer is added.
nr_sa_manifests='kr_lgu'

# Reads decimal bytes, writes them back as binary.
nr_write_bytes() {
  printf "$(awk '{ for (i = 1; i <= NF; i++) printf "\\%03o", $i }')" > "$1"
}

nr_hash_of() {
  awk -v name="$2" '$2 == "<-" && $3 == name && $1 ~ /^[0-9a-f]+$/ && length($1) == 40 { print $1; exit }' \
    "$nr_modem/$1_symbolic_link_mapping"
}

nr_hash_bytes() {
  printf '%s' "$1" | sed 's/../\\x&/g' | { read -r hex; printf "$hex"; } | od -An -v -tu1 | tr -s ' \n' ' '
}

# default.pb: carrier_nr_availabilities_int_array [1] -> [1, 2]
nr_patch_settings() {
  od -An -v -tu1 "$nr_settings" | awk -v key=carrier_nr_availabilities_int_array '
    function varint(  shift, value) {
      value = 0; shift = 1
      while (b[p] >= 128) { value += (b[p++] - 128) * shift; shift *= 128 }
      return value + b[p++] * shift
    }
    function put_varint(v) {
      while (v >= 128) { printf "%d ", v % 128 + 128; v = int(v / 128) }
      printf "%d ", v
    }
    function put(from, to) { for (; from < to; from++) printf "%d ", b[from] }
    BEGIN { for (i = 1; i < 128; i++) ord[sprintf("%c", i)] = i }
    { for (i = 1; i <= NF; i++) b[n++] = $i }
    END {
      # Config entry: 12 29 | 0a 23 key | 3a 02 08 01
      size = length(key)
      m = split("18 " (size + 6) " 10 " size, want, " ")
      for (i = 1; i <= size; i++) want[++m] = ord[substr(key, i, 1)]
      split("58 2 8 1", tail, " ")
      for (i = 1; i <= 4; i++) want[++m] = tail[i]
      p = 0
      while (p < n) {
        start = p; tag = varint()
        if (tag % 8 == 0) { varint(); continue }
        if (tag % 8 != 2) exit 1
        len = varint()
        if (tag == 34) { if (cfg_len) exit 1; cfg = start; body = p; cfg_len = len }
        p += len
      }
      if (p != n || !cfg_len) exit 1
      at = -1
      for (i = body; i + m <= body + cfg_len; i++) {
        for (j = 1; j <= m && b[i + j - 1] == want[j]; j++);
        if (j > m) { if (at >= 0) exit 1; at = i }
      }
      if (at < 0) exit 1
      put(0, cfg); printf "34 "; put_varint(cfg_len + 2)
      put(body, at); printf "18 %d ", size + 8
      put(at + 2, at + m - 4); printf "58 4 8 1 8 2 "
      put(at + m, n)
    }' > "$1.txt" && [ -s "$1.txt" ] && nr_write_bytes "$1" < "$1.txt" && rm -f "$1.txt" &&
    [ "$(wc -c < "$1")" -eq $(($(wc -c < "$nr_settings") + 2)) ]
}

# Copies manifest $1 to $2, adding both 5G layers after the last SIM specific
# layer of each slot. That is where Google places them in wildcard_5gsa.
# With $3 = 2 only the second one, wildcard-5gsa, is added.
nr_patch_manifest() {
  local first="${3:-1}"
  od -An -v -tu1 "$1" | awk -v layers="$nr_layers" -v first="$first" '
    function put(from, to) { for (; from < to; from++) printf "%d ", b[from] }
    function add(slot,  k) {
      for (k = first; k <= 2; k++) printf "42 26 8 %d 18 20 %s 64 4 ", slot, layer[slot, k]
    }
    BEGIN {
      if (split(layers, part, "|") != 4) exit 1
      layer[1, 1] = part[1]; layer[1, 2] = part[2]
      layer[2, 1] = part[3]; layer[2, 2] = part[4]
    }
    { for (i = 1; i <= NF; i++) b[n++] = $i }
    END {
      p = 0
      while (p < n) {
        s = p; tag = b[p++]
        if (tag % 8 == 0) { while (b[p++] >= 128); }
        else if (tag % 8 == 2 && b[p] < 128) p += b[p] + 1
        else exit 1
        begin[++count] = s; end[count] = p
        # Per slot layers are 26 or 28 bytes long and start with 08 <slot>.
        if (tag == 42 && b[s + 1] <= 28 && b[s + 2] == 8 && b[s + 3] <= 2) last[b[s + 3]] = count
      }
      if (p != n || !last[1] || !last[2]) exit 1
      for (i = 1; i <= count; i++) {
        put(begin[i], end[i])
        if (i == last[1]) add(1)
        if (i == last[2]) add(2)
      }
    }' > "$2.txt" && [ -s "$2.txt" ] && nr_write_bytes "$2" < "$2.txt" && rm -f "$2.txt" &&
    [ "$(wc -c < "$2")" -eq $(($(wc -c < "$1") + 56 * (3 - first))) ]
}

# Repoints the confmap rows from manifest $2 to $3 inside database $1. Both are
# 40 character text values, so the rows keep their size. Other occurrences are
# confman_<hash> table names and stay as they are.
nr_remap() {
  local offset found=
  # BusyBox grep has no -b.
  for offset in $(/system/bin/grep -abo "$2" "$1" | cut -d: -f1); do
    [ "$(dd if="$1" bs=1 skip=$((offset - 8)) count=8 2>/dev/null | tr -d '\0')" != confman_ ] || continue
    printf '%s' "$3" | dd of="$1" bs=1 seek="$offset" conv=notrunc 2>/dev/null || return 1
    found=1
  done
  [ "$found" ]
}

# Same, but only for the confmap row of carrier id $2, manifest $3 to $4. A row
# is stored as "]" (type of a 40 character text), id, optional parent id, hash.
nr_remap_carrier() {
  local match offset
  match=$(/system/bin/grep -abo -E "]$2([0-9]{5})?$3" "$1") || return 1
  [ "$(printf '%s\n' "$match" | wc -l)" -eq 1 ] || return 1
  # "<offset>:<row text>", the hash being the last 40 characters.
  offset=${match%%:*}
  match=${match#*:}
  offset=$((offset + ${#match} - 40))
  printf '%s' "$4" | dd of="$1" bs=1 seek="$offset" conv=notrunc 2>/dev/null
}

nr_build_modem() {
  local out="$1" name hash new first wildcard wildcard_5g wildcard_5gsa
  wildcard=$(nr_hash_of manifests wildcard)
  wildcard_5g=$(nr_hash_of manifests wildcard_5g)
  wildcard_5gsa=$(nr_hash_of manifests wildcard_5gsa)
  [ "$wildcard" ] && [ "$wildcard_5g" ] && [ -f "$nr_modem/manifests/$wildcard_5gsa" ] || return 1

  nr_layers=
  for name in wildcard-5g.sim1 wildcard-5gsa.sim1 wildcard-5g.sim2 wildcard-5gsa.sim2; do
    hash=$(nr_hash_of confseqs "$name")
    [ "$hash" ] && [ -f "$nr_modem/confseqs/$hash" ] || return 1
    nr_layers="$nr_layers${nr_layers:+|}$(nr_hash_bytes "$hash")"
  done

  mkdir -p "$out/manifests" && cp "$nr_modem/cfg.db" "$out/cfg.db" &&
    cp "$nr_modem"/manifests/* "$out/manifests/" || return 1

  nr_remap "$out/cfg.db" "$wildcard" "$wildcard_5gsa" || return 1
  for name in $nr_sa_carriers; do
    nr_remap_carrier "$out/cfg.db" "$name" "$wildcard_5g" "$wildcard_5gsa" ||
      log -t p7pro_nr "Carrier $name is not on wildcard_5g, left unchanged"
  done
  for name in $nr_carriers $nr_sa_manifests; do
    hash=$(nr_hash_of manifests "$name")
    [ "$hash" ] || continue
    first=1
    case " $nr_sa_manifests " in *" $name "*) first=2 ;; esac
    nr_patch_manifest "$nr_modem/manifests/$hash" "$out/new" "$first" || return 1
    new=$(sha1sum "$out/new")
    new=${new%% *}
    mv "$out/new" "$out/manifests/$new" && nr_remap "$out/cfg.db" "$hash" "$new" || return 1
  done
}

nr_clear() {
  rm -rf "$1/nr_tmp" "$1/nr_manifests" "$1/system/product" "$1/system/vendor/firmware/carrierconfig"
}

# $1 is the module directory. Both layers are needed, so it is all or nothing.
nr_enable() {
  local tmp="$1/nr_tmp"
  nr_clear "$1"
  mkdir -p "$tmp/carrierconfig" "$tmp/CarrierSettings" &&
    nr_patch_settings "$tmp/CarrierSettings/default.pb" &&
    nr_build_modem "$tmp/carrierconfig" &&
    chmod -R u=rwX,go=rX "$tmp" &&
    chcon -R u:object_r:system_file:s0 "$tmp/CarrierSettings" &&
    chcon -R u:object_r:vendor_fw_file:s0 "$tmp/carrierconfig" &&
    mkdir -p "$1/system/product/etc/CarrierSettings" "$1/system/vendor/firmware/carrierconfig" &&
    mv "$tmp/CarrierSettings/default.pb" "$1/system/product/etc/CarrierSettings/default.pb" &&
    mv "$tmp/carrierconfig/cfg.db" "$1/system/vendor/firmware/carrierconfig/cfg.db" &&
    mv "$tmp/carrierconfig/manifests" "$1/nr_manifests" &&
    rm -rf "$tmp" && return 0
  nr_clear "$1"
  return 1
}

# Magisk would mount this directory file by file, close to 300 mounts, so it is
# bound here in one piece. cfg.db must not be used without it.
nr_mount() {
  mount --bind "$1/nr_manifests" "$nr_modem/manifests" && return 0
  nr_clear "$1"
  return 1
}
