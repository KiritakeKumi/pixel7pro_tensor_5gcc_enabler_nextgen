
# Enable Pixel 7 Pro NR CC

用于启用 Pixel 7 Pro 在未受支持地区的 5G 载波聚合组合

修改的运营商：

1.中国移动 CMCC

启用n41c 100+60mhz 的下行载波聚合

启用n41c+n28a 100+60+30 的下行载波聚合

NSA 保留原厂 B3+n41A，并加入 B39+n41A、B40+n41A 的测试条目，NR 上下行均为单载波 100 MHz 档。B3+n41C 测试档为 NR 下行 100+60 MHz，NR 上行可选单载波 100 MHz 或 60 MHz。


2.中国联通 CU

启用n78c 100+100mhz 的下行载波聚合

NSA 测试项支持 LTE B1 或 B3 锚点加 n78C 100+100 MHz 下行，NR 上行单载波 100 MHz，保留原有窄带档。

3.csl

启用n257k 600mhz mmwave的下行载波聚合

4.中国移动香港 CMHK（测试，尚未实测）

启用 n258 2×200 MHz 和 3×200 MHz（最高 600 MHz）的 mmWave 下行载波聚合，上行为单载波 200 MHz 档。LTE 锚点支持 B3、B7、B3+B7、B3+B7+B40。原厂配置每载波最高 100 MHz，基带是否接受 200 MHz 档仍需现场验证。

## 未受支持运营商默认开启 5G

Google 在两处限制 5G，模块会同时处理：

1. 框架层：`CarrierSettings/default.pb` 只允许 NSA，没有单独配置的运营商都继承它。模块将默认值改为 NSA + SA。
2. 基带层：`cfg.db` 中未收录的运营商（如中国电信）使用关闭 5G 的 `wildcard` 配置，模块将其指向 Google 自带的 `wildcard_5gsa`。中国移动、中国联通等 18 个已收录但关闭 5G 的配置会保留原有内容，只叠加 Google 自带的 5G 层。

覆盖文件在每次开机挂载前由当前系统的原厂文件生成，不写入基带 NV。生成失败时只跳过这一部分，载波聚合配置照常加载，日志标签为 `p7pro_nr`。首次安装后会清理一次运营商配置缓存，如果 5G 没有出现，请再重启一次。

中国移动香港原本在基带层只启用 NSA，模块将其改为 NSA + SA。LG U+ 同样只启用 NSA，模块在其原有配置上叠加 Google 自带的 SA 层（尚未实测）。其他已启用 NSA 的运营商（如 csl、3HK）保持 NSA 配置。Google 明确关闭 5G 的专网等运营商不做修改。能否驻留 5G 仍取决于套餐和网络侧是否放行。

已在 Android 17 上实测：中国移动本网和中国移动香港漫游可驻留 n41 SA，中国联通本网可驻留 n78 SA；未收录的运营商（45507）能发起 SA 注册，但被网络拒绝。其余运营商、Android 16，以及此版本下的载波聚合尚未实测。

已知问题：主卡使用中国联通 n78 SA、副卡同时驻留 LTE 时，数据可能停顿数秒并丢包。使用原厂载波聚合配置时同样会停顿，关闭副卡后恢复正常。

## PC1.5 实验开关

`pc15.sh` 移植了 Shannon Modem Tweaks 的 n41、n77、n78 PC1.5 频段配置，同时更新两张 SIM 对应的清单和条目计数。模块默认关闭此功能，安装和开机时都不会写入基带 NV。首次启用会逐项备份，写入后会读回确认。写入或校验失败时，脚本会尝试恢复原值。[Shannon Modem Tweaks 源码](https://github.com/davwheat/shannon-pixel-modem-tweaks-app/blob/0.2.3/app/src/main/java/dev/davwheat/shannonmodemtweaks/tweaks/nvitems/NrCommHpUePc1Dot5SupportedBands.kt)

写入和恢复限日版 GFE4J 的 Android 17 `CP4A.261205.008.B2` 搭配基带 `g5300q-260818-261007-B-16536936`。Android 16 可以查询，原有载波聚合模块的兼容范围保持一致。基带读回只确认配置值，实际发射功率仍需射频测量。

```sh
# 查看当前配置
adb shell su -c 'sh /data/adb/modules/p7pro_gfe4j_ca/pc15.sh status'

# 实验性启用，完成后重启
adb shell su -c 'sh /data/adb/modules/p7pro_gfe4j_ca/pc15.sh enable'

# 恢复原值，完成后重启
adb shell su -c 'sh /data/adb/modules/p7pro_gfe4j_ca/pc15.sh restore'
```

原值备份保存在 `/data/adb/p7pro_gfe4j_ca_pc15/original`。基带 NV 配置会跨重启保留。升级基带或卸载模块前，请先执行 `restore`。
