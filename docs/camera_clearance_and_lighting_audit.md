# 晨风镇全镜头行走通道净空与光照方向对齐审计报告

- **总判定**：`PASS`（镜头数 `7`，净空分辨率 `0.05m`，通道阈值 `>= 0.85m`，光照阈值 `<= 22.0°` 且左右符号一致）
- **Godot SunLight 世界方向（指向太阳）**：`[0.3681, 0.7193, 0.5891]`
- **诊断拼图**：`C:/Users/82362/.gemini/antigravity/scratch/jrpg_3d_slice/deliverables/round4_part2/r4_p2_clearance_lighting_audit.png`

## 各镜头汇总结果表

| 镜头 ID | Check A 最低通道净宽 (m) | 最紧瓶颈坐标 (x, z) | 可走窄缝陷阱数 | Check A | Check B 光向夹角误差 | 左右来光符号一致 | Check B | 综合 |
| --- | ---: | --- | ---: | :---: | ---: | :---: | :---: | :---: |
| `cam_01_plaza_main` | `1.100` | `[-2.4, 0.8]` | `0` | PASS | `12.69°` | `True` | PASS | **PASS** |
| `cam_02_bakery_east` | `1.100` | `[7.35, 3.55]` | `0` | PASS | `21.12°` | `True` | PASS | **PASS** |
| `cam_03_north_gate` | `2.400` | `[3.6, -10.0]` | `0` | PASS | `3.67°` | `True` | PASS | **PASS** |
| `cam_04_south_avenue` | `1.879` | `[1.35, 15.85]` | `0` | PASS | `16.33°` | `True` | PASS | **PASS** |
| `cam_05_inn_courtyard_sw` | `1.100` | `[-5.9, 4.6]` | `0` | PASS | `20.73°` | `True` | PASS | **PASS** |
| `cam_06_blacksmith_alley_nw` | `1.100` | `[-7.45, -2.75]` | `0` | PASS | `7.21°` | `True` | PASS | **PASS** |
| `cam_07_windmill_terrace_ne` | `1.100` | `[14.6, -5.75]` | `0` | PASS | `21.12°` | `True` | PASS | **PASS** |
