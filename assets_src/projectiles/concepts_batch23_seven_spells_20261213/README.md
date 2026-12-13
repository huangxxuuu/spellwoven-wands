# 第二、三批七种法术概念对照图（蜂群突袭、萤虫伴飞、幻鹿诱饵、月石坠击、电击环、聚怪涡、护卫环 · 2026-12-13）

- 对应目标法术（共 7 张）：
  - **第二批 · 活体集群与灵体（3 张）**：
    - **蜂群突袭** `bee_swarm`
    - **萤虫伴飞** `fireflies`
    - **幻鹿诱饵** `deer_decoy`（按用户确认保留现有 16 帧灵鹿本体 `deer_spirit_v2.png`，重点设计配套三层场地灵韵特效）
  - **第三批 · 场地与环绕防御（4 张）**：
    - **月石坠击** `moon_fall`
    - **电击环** `shock_ring`（按用户确认统一到新版无黑边紫白电系画风）
    - **聚怪涡** `vortex`
    - **护卫环** `guard_ring`
- Prompt 组装严格遵循 `docs/art/00_美术任务流程.md`、`docs/26_饥荒原版画风与生图基础规范.md`、`docs/art/01_宣传图规范.md` 与 `docs/DST生图基础提示词.txt`，实际提交 UTF-8 正文见同目录 `*.prompt.txt`。
- 参考图分工：
  - `bee_swarm`：图 1 `heavy_orb_concept_c.jpg` + 图 2 `album/bee_swarm.png`
  - `fireflies`：图 1 `heavy_orb_concept_c.jpg` + 图 2 `album/fireflies.png`
  - `deer_decoy`：图 1 `heavy_orb_concept_c.jpg` + 图 2 `references/deer_spirit_pose0.png`（裁自项目现有 `assets_src/fields/stages_v1/deer_spirit_v2.png` 第 1 格立绘）+ 图 3 `album/deer_decoy.png`
  - `moon_fall`：图 1 `heavy_orb_concept_c.jpg` + 图 2 `album/moon_fall.png`
  - `shock_ring`：图 1 `heavy_orb_concept_c.jpg` + 图 2 `concepts_five_spells_20261213/references/native_electric_clean.png` + 图 3 `concepts_three_trails_20261213/lightning_trail-concept-02.png`
  - `vortex`：图 1 `heavy_orb_concept_c.jpg` + 图 2 `album/vortex.png`
  - `guard_ring`：图 1 `heavy_orb_concept_c.jpg` + 图 2 `album/guard_ring.png`
- 本地生图工具调用：`D:/Projects/AI/open_xiaoai/local-imagegen/.venv/Scripts/python.exe D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`，模型 `gpt-image-2.6-sunburst`，尺寸 `1536x1024`，质量 `medium`，背景 `opaque`，格式 `png`。

## API 用量明细

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `bee_swarm-concept-01.png` | `gpt-image-2.6-sunburst` | 1,781 | 2,032 | 1,132 | 4,945 | `bee_swarm-concept-01.png.json` |
| `fireflies-concept-01.png` | `gpt-image-2.6-sunburst` | 1,812 | 2,032 | 1,132 | 4,976 | `fireflies-concept-01.png.json` |
| `deer_decoy-concept-01.png` | `gpt-image-2.6-sunburst` | 1,903 | 2,432 | 1,132 | 5,467 | `deer_decoy-concept-01.png.json` |
| `moon_fall-concept-01.png` | `gpt-image-2.6-sunburst` | 1,904 | 2,032 | 1,132 | 5,068 | `moon_fall-concept-01.png.json` |
| `shock_ring-concept-01.png` | `gpt-image-2.6-sunburst` | 1,903 | 3,174 | 1,132 | 6,209 | `shock_ring-concept-01.png.json` |
| `vortex-concept-01.png` | `gpt-image-2.6-sunburst` | 1,807 | 2,032 | 1,132 | 4,971 | `vortex-concept-01.png.json` |
| `guard_ring-concept-01.png` | `gpt-image-2.6-sunburst` | 1,956 | 2,032 | 1,132 | 5,120 | `guard_ring-concept-01.png.json` |

## R1 概念图自检

| 图 | 符合方案与规范 | 待用户确认 / 可选微调点 |
| --- | --- | --- |
| `bee_swarm-concept-01.png` | 纯正饥荒蜜蜂/杀人蜂基因，左侧两只盘旋待机蜂与右侧俯冲突击领蜂区分清楚；破风金白弧线与细金花粉彻底淘汰旧版土黄泥块；零地面阴影 | 俯冲领蜂眼角的暗红怒眉很有突袭辨识度，确认是否保留在攻击态帧中 |
| `fireflies-concept-01.png` | 彻底修正旧版写实甲虫串戏问题，100% 回归饥荒手绘小萤虫与牌面造型；暖奶白-柠黄绿发光尾灯、柔润萤光弧带与飘浮萤尘轻盈灵动；零地面阴影 | 整体完成度极高，无明显偏差 |
| `deer_decoy-concept-01.png` | 完整保留既有精良灵鹿本体；外圈淡冰青鹿角藤蔓灵环清晰界定半径 3 边界且中心大面积留白；向心收缩灵雾涟漪、发光灵尘与环身幻风弧清楚传达“嘲讽聚拢”意象 | 拆解图集阶段将同步补齐同色系半径 3 结束旋身爆发斩环与散逸灵屑，无需改动灵鹿 16 帧动画 |
| `moon_fall-concept-01.png` | 坑洞棱角月岩陨体（带一丝冷月白石缝微光）+ 炽白金黄锯齿大气尾焰 + 剥落碎月石与火星沉猛凌厉；地面精准呈现半径 2 分段月蚀石环 + 内收金白倒计时环 + 软影与下压尘雾，无火海 | 拆解图集阶段将同步绘制真实放射碎裂月岩块与砸地冲击震波环，彻底替换旧版 4 块正方象限切片 |
| `shock_ring-concept-01.png` | 100% 统一至新版无黑边紫白电系（与连锁闪电、闪电轨迹、三相电球完全同源）：贴地利希滕贝格焦纹环锚定半径 2、中央完全留空、多股白芯亮紫活体电弧闭环窜动与针状火花飞溅，零黑描边、零蓝色串色 | 整体完成度极高，无明显偏差 |
| `vortex-concept-01.png` | 深海墨青灰配奶白高光的饥荒手绘漩涡层次饱满，外圈向心收束风刃清晰界定半径 2.5，粗糙手绘碎石与枯草叶沿螺旋轨猛烈卷入深墨中心，瞬间吸扯力学张力极强 | 整体完成度极高，无明显偏差 |
| `guard_ring-concept-01.png` | 严格呈现 2 面相对公转的高精饥荒木铜圆盾（正面古铜盾脐铆钉 + 背面木横梁皮挽手立体感极强）；纤细暖金轨道光弧清晰标出半径 2.5 且中央留空；右盾外侧清脆暖金格挡震波与金属火花直观表现拦截反馈 | 整体完成度极高，无明显偏差 |

## 状态

- 当前已完成全部 11 张法术卡（第一批 4 张 + 第二三批 7 张）的概念对照图，**等待用户审计确认**。
- 尚未生成透明拆解图集、尚未编写 Codex 交接文档、未修改任何游戏代码或运行资源。
