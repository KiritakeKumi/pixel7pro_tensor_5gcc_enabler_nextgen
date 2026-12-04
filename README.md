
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
