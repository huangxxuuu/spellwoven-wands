# 五种法术概念对照图（2026-12-13）

- 方案文档：会话产物「五种法术美术方案.md」；Prompt 由 `make_prompts.py` 组合（基础风格段 + A 宣传图 + 本次主体 + 参考职责 + 避免项），实际提交正文见 `*.prompt.txt`。
- 参考图1：`references/heavy_orb_concept_c.jpg`（重能量球方案 C），仅作构图、视角、地面、墨线密度与"外壳包核、缝隙漏光"结构参考。
- 调用：`imagegen.py edit`，`gpt-image-2.6-flare`，1536x1024，quality medium，opaque；每张约 3.55k tokens（图片输入 1008 / 文本约 1.4k / 输出 1132），用量明细见各 `*-concept-01.png.json`。
- 状态：待用户审计；未接入、未改代码。

## 自检

| 图 | 符合方案 | 偏差 |
|---|---|---|
| chain_lightning | 折线墨线电弧、逐跳衰减、紫晶碎片、地面焦星均到位 | 蜘蛛造型与原版有出入（仅场景道具） |
| gust | 楔形气囊、鹅毛内核、速度线夹带树枝、无实影 | 鹅毛尖端被画出眼睛，像鸟头；草屑画成绿叶 |
| spore_ball | 板缝荧绿漏光、孢核、孢雾与孢点 | 外壳更像岩块，菌盖长在外面，与重能量球过近；掉落物像碎石；缺活木脸纹 |
| grow_orb | 三阶段开荚、黄宝石切面、光池逐渐变大 | 基本无偏差 |
| heal_bolt | 薄膜露滴、红晶、蝶翅、鳞粉 | 猪人带流血伤口并惊恐，红色拖尾偏血雾，削弱"治疗"读感 |

## R2 局部修改（2026-12-13）

- 依据用户审计意见，在 `*-concept-01.png` 基础上局部修改 `gust`、`grow_orb`、`heal_bolt`；Prompt 由 `make_prompts_r2.py` 组合，实际提交正文见 `*.r2.prompt.txt`。
- 调用：`imagegen.py edit`，`gpt-image-2.6-sunburst`，1536x1024，quality medium，opaque；三张用量分别为 3,818 / 3,870 / 3,819 tokens（图片输入 1,536 / 文本约 1.15k–1.20k / 输出 1,132），明细见各 `*-concept-02.png.json`。
- 状态：待用户审计；未接入、未改代码。

| 图 | 修改要求 | 自检结果 |
|---|---|---|
| `gust-concept-02.png` | 去掉鹅毛尖端眼睛/鸟头；绿叶换干枯草屑 | ✅ 鹅毛尖端已改为自然收尖羽轴，无眼睛/生物脸；拖尾绿叶全部换成枯黄草屑/短草茎，保留小树枝与鹅绒；其余构图与画风完全一致 |
| `grow_orb-concept-02.png` | 核心去宝石，改为植物能量核心 | ✅ 三阶段宝石切面全部改为圆润发光的植物种芯（暖金到奶白、带细叶脉状光纹），从小到大露出递增；果荚、荚屑与地面光池保留一致 |
| `heal_bolt-concept-02.png` | 核心去红宝石 | ✅ 中心红宝石已改为圆润柔和的暖粉红-奶白发光液滴核，无棱角切面；薄膜露滴、蝶翅与拖尾保留一致 |

## R3 原版造型对齐（2026-12-13）

- 依据用户审计意见，从本机已安装的《饥荒联机版》提取原版贴图参考：
  - `references/native_goose_feather_clean.png`（原版 `goose_feather.zip` `idle` 帧）
  - `references/native_mushrooms_clean.png`（原版红/绿/蓝蘑菇、`mushroombomb`、`sporebomb`、`mushroom_spore`）
- Prompt 由 `make_prompts_r3.py` 组合，实际提交正文见 `gust.r3.prompt.txt`、`spore_ball.r3.prompt.txt`。
- 调用：`imagegen.py edit`，`gpt-image-2.6-sunburst`，1536x1024，quality medium，opaque；用量分别为 4,627 / 4,652 tokens，明细见 `gust-concept-03.png.json`、`spore_ball-concept-02.png.json`。
- 状态：待用户审计；未接入、未改代码。

| 图 | 修改要求 | 自检结果 |
|---|---|---|
| `gust-concept-03.png` | 内部羽毛参考游戏原版鹿鸭羽毛 | ✅ 完整替换为原版暖灰褐宽大锯齿缺口鹿鸭绒羽＋粗奶白羽管（指向前方），拖尾小绒羽同步改为同色鹿鸭绒毛；气囊、速度线、树枝与枯草屑保留一致 |
| `spore_ball-concept-02.png` | 主题体现蘑菇造型，参考原版几种蘑菇 | ✅ 重做为「鼓胀孢菇」：深灰绿尖卷顶＋椭圆斑点＋微翘卷檐蘑菇伞盖（融合红/绿/蓝蘑菇特征），下方圆鼓浅绿菌褶孢囊配小孢芽与卷尾蒂，裂口透出荧绿孢光与发光孢核；拖尾为滞留孢雾＋原版风毛茸茸发光小孢子＋碎菌褶/小孢芽，彻底去除石块感 |

## R4 连锁闪电原版电击画风对齐（2026-12-13）

- 依据用户审计意见：去掉紫宝石碎晶，以原版电击特效参考板 `references/native_electric_clean.png`（提取自 `fence_electric_field_fx`、`shock_fx`、`bishop_attack`、`lightning_rod_fx`、`sparks`）与 `references/heavy_orb_concept_c.jpg` 生成新版概念图 `chain_lightning-concept-02.png`。
- Prompt 由 `make_chain_r2.py` 组合，实际提交正文见 `chain_lightning.r2.prompt.txt`。
- 调用：`imagegen.py edit`，`gpt-image-2.6-sunburst`，1536x1024，quality medium，opaque；用量 4,572 tokens（图 1,638 / 文 1,802 / 输出 1,132），明细见 `chain_lightning-concept-02.png.json`。
- 状态：待用户审计；未重出拆件图集、未改代码。

| 图 | 修改要求 | 自检结果 |
|---|---|---|
| `chain_lightning-concept-02.png` | 去掉紫宝石碎晶；去掉电弧黑描边，整体对齐游戏原版电击画风并保留紫白配色 | ✅ 电弧改为无黑描边白热芯＋克制亮紫电晕、粗细剧烈跳变与尖锐分叉；目标周身呈原版 `shock_fx` 式缠绕电丝网＋柔和光斑＋细短飞溅电火花；逐跳从左到右由暗余迹到强主闪层次清楚；地面保留原版短墨线放射焦痕；零紫宝石碎块 |
