# 第五轮 UI 素材与开源授权总清单（晨风镇物语）

- 生成时间（UTC）：`2026-11-19T01:06:06Z`
- 总体核验状态：**PASS**（零缺字方框、全部第三方字体为 `SIL OFL-1.1`、全部第三方音效为 `CC0-1.0`、UI 20 件套为本切片原创绘制，均允许商业及个人游戏打包分发）

## 一、开源可商用字体（全部 `SIL OFL-1.1`，随包附官方 `OFL.txt`）

| 角色定位 | 字体族与版本 | 文件名 (`res://assets/fonts/round5_ui/...`) | 字节数 | 覆盖率核验 | 官方来源 | 授权协议 |
|---|---|---|---:|---|---|---|
| 主中文字体（对话气泡、角色/技能/道具名称、战斗指令、地名横幅、结算文本） | LXGW WenKai GB (霞鹜文楷 GB) v1.530 | `LXGWWenKaiGB-Regular.ttf` | 26,170,696 | 项目全 450/450 汉字 (100%)；GB2312 6763/6763 (100%) | https://github.com/lxgw/LxgwWenkaiGB/releases/tag/v1.530 | `OFL-1.1` (`LXGWWenKaiGB-OFL.txt`) |
| 主中文字体（对话气泡、角色/技能/道具名称、战斗指令、地名横幅、结算文本） | LXGW WenKai GB (霞鹜文楷 GB) v1.530 | `LXGWWenKaiGB-Medium.ttf` | 26,162,776 | 项目全 450/450 汉字 (100%)；GB2312 6763/6763 (100%) | https://github.com/lxgw/LxgwWenkaiGB/releases/tag/v1.530 | `OFL-1.1` (`LXGWWenKaiGB-OFL.txt`) |
| 独立数字与战斗数值字体（HP/MP 数值、等级 LV、极限槽百分比、描边弹跳伤害数字、CRIT/MISS 浮字） | Bitter v3.021 | `Bitter-Bold.ttf` | 150,600 | 数字/标签 27/27 (100%)；tnum 严格等宽 630 UPM | https://github.com/google/fonts/tree/main/ofl/bitter | `OFL-1.1` (`Bitter-OFL.txt`) |
| 独立数字与战斗数值字体（HP/MP 数值、等级 LV、极限槽百分比、描边弹跳伤害数字、CRIT/MISS 浮字） | Bitter v3.021 | `Bitter-ExtraBold.ttf` | 158,592 | 数字/标签 27/27 (100%)；tnum 严格等宽 630 UPM | https://github.com/google/fonts/tree/main/ofl/bitter | `OFL-1.1` (`Bitter-OFL.txt`) |
| 毛笔书法横幅与招式名称字体（技能横幅、必杀宣告、地名牌匾、元素大字） | Ma Shan Zheng (马善政毛笔楷书) v2.003 | `MaShanZheng-Regular.ttf` | 5,857,936 | 必检横幅/技能 32/32 (100%)；项目全 450/450 汉字 (100%)；GB2312 6763/6763 (100%) | https://github.com/google/fonts/tree/main/ofl/mashanzheng | `OFL-1.1` (`MaShanZheng-OFL.txt`) |

> 说明：`MaShanZheng-Regular.ttf` 实测已 100% 覆盖全部技能/横幅必需字（含“愈”“疗”“震”“撼”）及项目全部 450 汉字与 6,763 GB2312 汉字；仅缺少少数非汉字装饰符号（`·` `✦` `★` `✚`），Godot 中挂接 `LXGWWenKaiGB-Medium.ttf` 作为 fallback 即可无缺字显示。

## 二、真实可溯源 CC0 1.0 UI 与战斗音效（`res://assets/audio/ui_round5/`）

| 目标文件名 | 用途说明 | 所属官方包名 & 作者 | 原文件名 | 采样率/声道/时长 | 字节数 | SHA-256（前 16 位） | 官方发布页 URL | 授权 |
|---|---|---|---|---|---:|---|---|---|
| `sfx_cursor_move.ogg` | 光标切换（指令菜单与头顶目标左右切换） | Kenney Interface Sounds v1.0 (Kenney (www.kenney.nl)) | `Audio/select_001.ogg` | 44100Hz ch=2 0.040s | 5,468 | `aec0c31ea934a359...` | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_confirm.ogg` | 确认点击（选定指令 / 目标 / 按钮） | Kenney Interface Sounds v1.0 (Kenney (www.kenney.nl)) | `Audio/confirmation_001.ogg` | 44100Hz ch=1 0.290s | 8,968 | `063564703b6094d7...` | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_cancel.ogg` | 取消 / 返回音效 | Kenney Interface Sounds v1.0 (Kenney (www.kenney.nl)) | `Audio/back_004.ogg` | 44100Hz ch=1 0.094s | 6,923 | `c22e3c49f42c2a5b...` | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_invalid.ogg` | 禁用 / MP 不足警告音 | Kenney Interface Sounds v1.0 (Kenney (www.kenney.nl)) | `Audio/error_007.ogg` | 44100Hz ch=1 0.192s | 10,225 | `f1ee4c1ac8bfe1a8...` | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_skill_scroll.ogg` | 技能横幅卷轴展开音效 | Kenney Interface Sounds v1.0 (Kenney (www.kenney.nl)) | `Audio/open_002.ogg` | 44100Hz ch=1 0.314s | 14,975 | `24ff224fe2c09c6a...` | https://kenney.nl/assets/interface-sounds | `CC0-1.0` |
| `sfx_limit_burst.ogg` | 极限必杀“晨风合击”魔法爆发音效 | 80 CC0 RPG SFX (rubberduck (OpenGameArt)) | `spell_01.ogg` | 48000Hz ch=2 0.633s | 29,121 | `09821a53c418c5ee...` | https://opengameart.org/content/80-cc0-rpg-sfx | `CC0-1.0` |

随包保留官方授权文件：`godot_project/assets/audio/ui_round5/Kenney-InterfaceSounds-License.txt` 与 `OGA-80-CC0-RPG-SFX-License.txt`。

## 三、方案 A 原创手绘 20 件套 UI 套件（`res://assets/ui_round5/kit/`）

| 素材 ID | 文件名 | 中文名称 | 尺寸 (px) | 九宫格边距 (L/T/R/B) | 字节数 | SHA-256（前 16 位） | 版权归属 |
|---|---|---|---:|---|---:|---|---|
| `window_frame_9slice` | `window_frame_9slice.png` | 羊皮木框九宫格窗口 | 256x276 | 56/60/56/60 | 104,874 | `8a6ad5ac1194fa56...` | 本切片原创绘制 |
| `btn_normal_9slice` | `btn_normal_9slice.png` | 指令按钮·常态 | 196x64 | 18/15/18/15 | 16,889 | `1c51648b6fae34c5...` | 本切片原创绘制 |
| `btn_selected_9slice` | `btn_selected_9slice.png` | 指令按钮·选中态 | 196x64 | 18/15/18/15 | 17,936 | `7e6a22882b99b830...` | 本切片原创绘制 |
| `btn_disabled_9slice` | `btn_disabled_9slice.png` | 指令按钮·禁用态 | 196x64 | 18/15/18/15 | 17,793 | `0574f2ac70c03a62...` | 本切片原创绘制 |
| `cursor_menu_right` | `cursor_menu_right.png` | 风羽叶菜单光标 | 224x78 | — | 30,408 | `093b4c222268a0ad...` | 本切片原创绘制 |
| `cursor_target_down` | `cursor_target_down.png` | 风羽叶头顶目标光标 | 76x224 | — | 29,637 | `f761a3ebe783c80d...` | 本切片原创绘制 |
| `bar_track_9slice` | `bar_track_9slice.png` | HP/MP 通用槽底框 | 288x36 | 18/10/18/10 | 13,699 | `6700246c3b87d114...` | 本切片原创绘制 |
| `bar_hp_fill_9slice` | `bar_hp_fill_9slice.png` | HP 翠绿填充条 | 284x30 | 16/8/16/8 | 11,664 | `0850b584972a8e6e...` | 本切片原创绘制 |
| `bar_hp_delay_fill_9slice` | `bar_hp_delay_fill_9slice.png` | HP 延迟扣血警示条 | 284x30 | 16/8/16/8 | 11,976 | `a7e173299d86c52b...` | 本切片原创绘制 |
| `bar_mp_fill_9slice` | `bar_mp_fill_9slice.png` | MP 天蓝填充条 | 284x30 | 16/8/16/8 | 12,094 | `31e88da23522c82f...` | 本切片原创绘制 |
| `bar_limit_track_9slice` | `bar_limit_track_9slice.png` | 极限槽太阳章底框 | 326x68 | 54/22/68/22 | 29,128 | `80f84476467611cf...` | 本切片原创绘制 |
| `bar_limit_fill_9slice` | `bar_limit_fill_9slice.png` | 极限槽鎏金斜纹填充 | 284x30 | 16/8/16/8 | 12,839 | `9b64fecffb01644c...` | 本切片原创绘制 |
| `icon_attack` | `icon_attack.png` | 攻击图标 | 128x128 | — | 23,963 | `34eb1fb9f5e3424e...` | 本切片原创绘制 |
| `icon_skill` | `icon_skill.png` | 技能图标 | 128x128 | — | 27,250 | `d2d08ba0b97411fc...` | 本切片原创绘制 |
| `icon_item` | `icon_item.png` | 道具图标 | 128x128 | — | 17,134 | `f383eebaa9a48eca...` | 本切片原创绘制 |
| `icon_defend` | `icon_defend.png` | 防御图标 | 128x128 | — | 21,451 | `415aea89b486e62b...` | 本切片原创绘制 |
| `icon_limit` | `icon_limit.png` | 极限必杀图标 | 128x128 | — | 24,823 | `acf7c55d09beabb5...` | 本切片原创绘制 |
| `turn_slot_active` | `turn_slot_active.png` | 行动顺序·当前太阳框 | 226x226 | — | 65,305 | `272893398679f238...` | 本切片原创绘制 |
| `turn_slot_ally` | `turn_slot_ally.png` | 行动顺序·我方木铜框 | 172x196 | — | 40,612 | `8cc62c7a3314f617...` | 本切片原创绘制 |
| `turn_slot_enemy` | `turn_slot_enemy.png` | 行动顺序·敌方铁红框 | 172x196 | — | 39,335 | `abe5c58abf1d9d1d...` | 本切片原创绘制 |

## 四、第 8 条真·逐笔毛笔写出笔顺数据集与贴图（`res://assets/ui_round5/skill_banners/calligraphy/`）

- **笔顺数据源**：`hanzi-writer-data@2.0.1`（`https://github.com/chanind/hanzi-writer-data`，衍生自 Make Me a Hanzi / Arphic PL），**实测核验协议为 `Arphic Public License (ARPHICPL.TXT)`**（注：`hanzi-writer` JS 代码库为 MIT，而 `hanzi-writer-data` 的 `package.json` 明确标注 `SEE LICENSE IN ARPHICPL.TXT`；已将原版许可证保存为 `godot_project/assets/fonts/round5_ui/HanziWriterData-ARPHICPL.txt`，允许打包分发且独立文件不传染）。
- **底层字形**：`MaShanZheng-Regular.ttf`（`SIL OFL-1.1`），4x 超采样渲染后逐字→逐笔映射 `reveal_time`（R 通道）、内芯距边缘强度（G 通道）、字序（B 通道）、抗锯齿遮罩（A 通道），配套 Shader 为 `res://shaders/ui_brush_stroke_reveal.gdshader`。

| 技能名称 | 文件名 | 尺寸 (px) | 各字笔画数 | 总笔画 | 字节数 | SHA-256（前 16 位） |
|---|---|---:|---|---:|---:|---|
| 烈风斩 | `skill_liefengzhan.png` | 1024x280 | `[10, 4, 8]` | 22 | 49,648 | `249c1e2986c9f904...` |
| 星辉愈疗 | `skill_xinghuiyuliao.png` | 1024x280 | `[9, 12, 13, 7]` | 41 | 60,156 | `85892218f5df6b39...` |
| 铁卫震击 | `skill_tieweizhenji.png` | 1024x280 | `[10, 3, 15, 5]` | 33 | 57,712 | `07c4d15307f61f4e...` |
| 晨风合击 | `skill_chenfengheji.png` | 1440x380 | `[11, 4, 6, 5]` | 26 | 92,441 | `a8fddefb3fe34a4e...` |
| 火焰斩 | `skill_huoyanzhan.png` | 1024x280 | `[4, 12, 8]` | 24 | 50,273 | `5be0ea6f23315254...` |
| 寒冰箭 | `skill_hanbingjian.png` | 1024x280 | `[12, 6, 15]` | 33 | 52,772 | `2d300f90b73b107a...` |
| 雷霆闪 | `skill_leitingshan.png` | 1024x280 | `[13, 14, 5]` | 32 | 53,714 | `75cc546b9e3c8f81...` |
| 圣光破 | `skill_shengguangpo.png` | 1024x280 | `[5, 6, 10]` | 21 | 52,386 | `d633141e67106600...` |
