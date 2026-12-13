# 十一种法术卡正式透明拆解图集（2026-12-13）

> 依据：[法术卡特效设计与重构规范.md](../../../docs/法术卡特效设计与重构规范.md)、[共同画风规范](../../../docs/26_饥荒原版画风与生图基础规范.md)、[基础提示词](../../../docs/DST生图基础提示词.txt) 及已获用户审计定稿的概念对照图（[第一批 4 卡](../concepts_batch1_four_spells_20261213/)、[第二三批 7 卡](../concepts_batch23_seven_spells_20261213/)）。
>
> 已严格落实用户确认约束：
> - **电击环 `shock_ring` 与三相电球 `tri_electric` 统一至新版无黑边紫白电系画风**（与连锁闪电、闪电轨迹 R2 同源，零黑描边、零旧版蓝色、零紫宝石碎块）；
> - **幻鹿诱饵 `deer_decoy` 保留现有 16 帧精良灵鹿本体（`deer_spirit_v2.png`）**，本图集 12 格专攻三层配套场地特效（半径 3 灵韵边界、向心嘲讽灵雾、结束旋身范围爆发）；
> - **终点聚爆束 `end_beam` 去除粗黑紫胶带框**，升级为通透流光紫白高能光带并补齐半径 1.5 专属终点星爆；
> - **所有飞行投射物与活体集群（`star_vortex`、`glass_disc`、`tri_electric`、`end_beam`、`bee_swarm`、`fireflies`）及环绕盾（`guard_ring`）零地面阴影**。
>
> 状态：**11 张 4×3 真透明拆解图集、多背景/Alpha 边界 QA 清理与 `HANDOFF_CODEX.md` 已就绪，等待用户审计确认；尚未修改任何 Mod 代码、未编译贴图、未执行任何测试。**

---

## 1. 生成参数、API 用量与质检总表

- 工具：本地 `D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`
- 参数：`--model gpt-image-2.6-sunburst --size 1536x1024 --quality high --background transparent --format png`
- 布局：`4 列 × 3 行`（12 格，名义格尺寸 `384×341` px），真透明 RGBA PNG；全部 11 张共消耗 **55,690 tokens**。
- 实际提交 Prompt：`*.atlas.prompt.txt`；原始 API 返回图及记录：`*-split-atlas-01.png` / `.json`（完整留存未覆写）；去底噪/校齐微偏派生推荐采用图：`*-split-atlas-01-clean.png`；多背景与小图 QA 报告：`qa/qa_report.json` 及 `qa/*.png`。

| 法术（ID） | 原始返回图 | 推荐采用图（供 Codex 接入） | 参考概念图 | 总 Tokens（图/文/输出） | 纯透明占比 | 网格触碰（竖/横/外框 `a>=24`） | 非空格数 | 派生清理说明 |
| --- | --- | --- | --- | ---: | ---: | --- | :---: | --- |
| 旋流四星 (`star_vortex`) | `star_vortex-split-atlas-01.png` | `star_vortex-split-atlas-01-clean.png` | `concepts_batch1/star_vortex-concept-01.png` | 5,051（1536/2143/1372） | 90.4% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |
| 月玻璃飞刃 (`glass_disc`) | `glass_disc-split-atlas-01.png` | `glass_disc-split-atlas-01-clean.png` | `concepts_batch1/glass_disc-concept-01.png` | 5,128（1536/2220/1372） | 84.5% | `0 / 0 / 0` | 12/12 | 清底尘 + 第 1 行整行无损上移 14px 避开 `y=341` 线 |
| 三相电球 (`tri_electric`) | `tri_electric-split-atlas-01.png` | `tri_electric-split-atlas-01-clean.png` | `concepts_batch1/tri_electric-concept-01.png` | 5,077（1536/2169/1372） | 78.6% | `0 / 0 / 0` | 12/12 | 平滑剥离顶行 API 淡灰底雾（`42..72` 坡道 + 无彩顶角去雾），保留完整紫晕 |
| 终点聚爆束 (`end_beam`) | `end_beam-split-atlas-01.png` | `end_beam-split-atlas-01-clean.png` | `concepts_batch1/end_beam-concept-01.png` | 5,122（1536/2214/1372） | 82.1% | `0 / 0 / 0` | 12/12 | 清底尘 + `[3,1]` 无损下移 28px、`[3,2..4]` 下移 8px 避开 `y=683` 线 |
| 蜂群突袭 (`bee_swarm`) | `bee_swarm-split-atlas-01.png` | `bee_swarm-split-atlas-01-clean.png` | `concepts_batch23/bee_swarm-concept-01.png` | 5,041（1536/2133/1372） | 84.7% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |
| 萤虫伴飞 (`fireflies`) | `fireflies-split-atlas-01.png` | `fireflies-split-atlas-01-clean.png` | `concepts_batch23/fireflies-concept-01.png` | 5,050（1536/2142/1372） | 80.9% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |
| 幻鹿诱饵 (`deer_decoy`) | `deer_decoy-split-atlas-01.png` | `deer_decoy-split-atlas-01-clean.png` | `concepts_batch23/deer_decoy-concept-01.png` | 4,961（1536/2053/1372） | 77.9% | `0 / 0 / 0` | 12/12 | 平滑剥离 API 淡灰底雾（`52..96` 坡道）+ 第 1 行无损上移 12px |
| 月石坠击 (`moon_fall`) | `moon_fall-split-atlas-01.png` | `moon_fall-split-atlas-01-clean.png` | `concepts_batch23/moon_fall-concept-01.png` | 5,130（1536/2222/1372） | 77.8% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |
| 电击环 (`shock_ring`) | `shock_ring-split-atlas-01.png` | `shock_ring-split-atlas-01-clean.png` | `concepts_batch23/shock_ring-concept-01.png` | 5,071（1536/2163/1372） | 78.2% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |
| 聚怪涡 (`vortex`) | `vortex-split-atlas-01.png` | `vortex-split-atlas-01-clean.png` | `concepts_batch23/vortex-concept-01.png` | 5,028（1536/2120/1372） | 73.0% | `0 / 0 / 0` | 12/12 | 清底尘 + 第 1 行整行无损上移 14px 避开 `y=341` 线 |
| 护卫环 (`guard_ring`) | `guard_ring-split-atlas-01.png` | `guard_ring-split-atlas-01-clean.png` | `concepts_batch23/guard_ring-concept-01.png` | 5,031（1536/2123/1372） | 73.7% | `0 / 0 / 0` | 12/12 | 清理 `alpha<=6` 微底尘 |

---

## 2. 交接入口

全部 11 张卡的 132 格精确 `ink (a>=24)` 实测边界、枢点建议、粒子与动画分层设计、工程接入入口及硬性约束详见同目录 [HANDOFF_CODEX.md](HANDOFF_CODEX.md)。
