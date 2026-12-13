# 七张新增法术卡正式透明拆件图集（2026-12-13）

> 依据：[法术卡特效设计与重构规范.md](../../../docs/法术卡特效设计与重构规范.md)、[共同画风规范](../../../docs/26_饥荒原版画风与生图基础规范.md)、[基础提示词](../../../docs/DST生图基础提示词.txt) 及已获用户审计定稿的概念对照图（[七卡概念图目录](../concepts_seven_new_spells_20261213/)、[七卡新卡面目录](../../spell_card_subjects/seven_new_spells_20261213/)）。
>
> 已严格落实用户确认的全部设计约束：
> - **发光（原常明火炬 `torch`）**：全图 12 格零火焰、零法杖本体，专供叠加在任意水晶/木制法杖杖头（手持与落地双态）的柔和暖金光晕与静谧光点；
> - **闪回 `flashback`**：全图纯能量构造体，零实体石环，含可按倒计时平滑消隐的能量进度弧组件（实装时同步支持寿命修正）；
> - **换位弹 `swapper`**：温和圆润纯白淡青小光球 + 轻薄点状星尘尾迹 + 淡雅换位波纹，零攻击尖锋；
> - **死亡十字 `death_cross`**：全图零圆环、零 45° 斜向分叉，严格水平单轴预警/临爆/爆发光条（按世界 `0°/90°` `OnGround` 组合，适配任意玩家镜头旋转）；
> - **冰冻领域 `freeze_field`**：去玻璃罩、底缘去鹿角分叉，标准正圆贴地霜刺边界 + 粗糙饥荒冰晶簇 + 寒风脉冲雪花；
> - **诅咒球 `cursed_orb`**：哑光暗猩红噩梦球 3 帧 + 暗影烟墨尾迹 + 独立头顶哥特竖瞳状态符与外绕旋转裂环 + 追击引爆爆发；
> - **小幽灵 `tiny_ghost`**：全新哥特饥荒小魂灵 2 帧伴飞 + 2 帧远程施法攻击动画 + 远程幽灵飞弹与命中反馈。
>
> 状态：**7 套 `4×3` 真透明拆件图集（共 84 格）均已通过 `0 / 0 / 0` 网格边界与多背景 QA 清理，等待用户最终审计确认；尚未修改任何 Mod 代码、未打包运行资源、未执行任何测试。**

---

## 1. 生成参数、API 用量与质检总表

- 工具：本地 `D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`
- 参数：`--model gpt-image-2.6-sunburst --size 1536x1024 --quality high --background transparent --format png`
- 布局：`4 列 × 3 行`（12 格，名义格尺寸 `384×341` px），真透明 RGBA PNG；全部 7 套共消耗 **34,728 tokens**。
- 原始返回图完整保留（`*-split-atlas-01.png` / `.json`）；去底尘/无损平移校齐后的推荐采用图为 `*-split-atlas-01-clean.png`；多背景检查与指标见 `qa/all_seven_atlases_qa.png`、`qa/<id>-qa-white-grey-savanna.png` 与 `qa/qa_report.json`。

| 法术（ID） | 推荐采用拆件图集 | 定稿概念参考图 | 总 Tokens（图/文/输出） | 纯透明占比 | 网格触碰（竖/横/外框 `a>=24`） | 非空格数 | 派生清理说明 |
| --- | --- | --- | ---: | ---: | --- | :---: | --- |
| 诅咒球 (`cursed_orb`) | `cursed_orb-split-atlas-01-clean.png` | `cursed_orb-concept-02.png` | 4,969（1536/2061/1372） | 80.6% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |
| 换位弹 (`swapper`) | `swapper-split-atlas-01-clean.png` | `swapper-concept-03.png` | 4,825（1536/1917/1372） | 88.5% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘（注：`[2,3..4]` 波纹略扁，接入 `OnGround` 时按纵横比拉伸回正圆即可） |
| 冰冻领域 (`freeze_field`) | `freeze_field-split-atlas-01-clean.png` | `freeze_field-concept-02.png` | 4,990（1536/2082/1372） | 88.4% | `0 / 0 / 0` | 12/12 | 清底尘 + 第 1 行无损上移 24px 避开 `y=341` |
| 死亡十字 (`death_cross`) | `death_cross-split-atlas-01-clean.png` | `death_cross-concept-03.png` | 5,018（1536/2110/1372） | 92.3% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |
| 闪回 (`flashback`) | `flashback-split-atlas-01-clean.png` | `flashback-concept-03.png` | 4,956（1536/2048/1372） | 92.4% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |
| 发光 (`torch`) | `torch-split-atlas-01-clean.png` | `torch-concept-05.png` | 4,909（1536/2001/1372） | 72.7% | `0 / 0 / 0` | 12/12 | 清底尘 + 第 1 行无损上移 18px、第 3 行下移 14px |
| 小幽灵 (`tiny_ghost`) | `tiny_ghost-split-atlas-01-clean.png` | `tiny_ghost-concept-02.png` | 5,061（1536/2153/1372） | 86.3% | `0 / 0 / 0` | 12/12 | 清底尘 + 第 1 行无损上移 16px 避开 `y=341` |

---

## 2. 定稿卡面与拆件对应表（待用户审计通过后接入）

| ID | 中文名 | 定稿卡面源图（`assets_src/spell_card_subjects/seven_new_spells_20261213/`） | 待落地玩法/机制项 |
| --- | --- | --- | --- |
| `cursed_orb` | 诅咒球 | `cursed_orb-02.png` | 蓝耗 `16 → 10`；全新弹体、烟墨尾迹、头顶竖瞳+旋转裂环状态符与追击引爆特效 |
| `swapper` | 换位弹 | `swapper-02.png` | 脱离旧 `glass_disc` 借用，接入柔和纯白小光球、轻细星尘直尾与换位波纹 |
| `freeze_field` | 冰冻领域 | `freeze_field-02.png` | 全新贴地霜刺环、环周冰晶簇、三次脉冲波纹、寒风旋丝与飘雪 |
| `death_cross` | 死亡十字 | `death_cross-03.png` | 移除 `aim_range=8` 改为施放点生成；`OnGround` 世界正交两轴预警→蓄能→爆发动画 |
| `flashback` | 闪回 | `flashback-02.png` | 接入 `field_lifetime_mult` 支持寿命修正；纯能量菱核 + 平滑消隐倒计时圆圈 |
| `torch` | 发光 | `torch-05.png` | 卡名由「常明火炬」改为「发光」；法杖手持与地面双态杖头柔和暖金光晕与微光尘 |
| `tiny_ghost` | 小幽灵 | `tiny_ghost-02.png` | 改用隐式阻尼弹簧+加速度限幅环绕跟随；改为远程发射幽灵弹反击 + 4 帧待机/施法动画 |
