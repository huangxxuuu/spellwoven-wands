# 萤虫伴飞（`fireflies`）去虫化世界视觉概念图（2026-12-13）

- 对应两套去虫化卡面候选（`assets_src/spell_card_subjects/fireflies_redesign_20261213/`）：
  - **方案 A · 萼帽萤灯灵（`fireflies_a-concept-01.png`）**：左侧展示伴飞跟随与 1 世界单位原版萤火虫式的柔和暖黄绿微光氛围，右侧展示袭敌冲刺与柔润无黑边萤光弧带尾迹；零地面黑影。
  - **方案 B · 豆眼萤光小灵（`fireflies_b-concept-01.png`）**：同布局展示呆萌发光小灵的伴飞柔和微光态与袭敌冲刺萤光尾迹态，与同系列伴飞伙伴「小幽灵 `tiny_ghost`」气质高度统一；零地面黑影。
- 本地工具与参数：`D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`，`--model gpt-image-2.6-sunburst --size 1536x1024 --quality medium --background opaque`；参考图顺序：图 1 `tiny_ghost-concept-02.png`（草原视角与尺度）、图 2 对应方案的新卡面主图。
- 综合总览对比图：`concepts_overview.png`（方案 A、方案 B、旧版实体概念、小幽灵同系列参考四格并排）。

## API 用量

| 文件 | 尺寸 | 模型 | 文本/图片输入/输出/合计 tokens | 记录文件 |
| --- | --- | --- | --- | --- |
| `fireflies_a-concept-01.png` | `1536×1024` | `gpt-image-2.6-sunburst` | `1,915 / 2,560 / 1,132 / 5,607` | `fireflies_a-concept-01.png.json` |
| `fireflies_b-concept-01.png` | `1536×1024` | `gpt-image-2.6-sunburst` | `1,963 / 2,560 / 1,132 / 5,655` | `fireflies_b-concept-01.png.json` |
| **合计** | — | — | **`3,878 / 5,120 / 2,264 / 11,262`** | — |

## 当前状态

- **等待用户审计选定方案**（或提出微调意见）；定稿后将生成 `1536×1024` 正式 `4×3` 透明拆件图集（含 2 帧伴飞、1 帧袭敌冲刺、尾灯光晕、萤光尾带、伴飞弧、微尘与命中反馈）并整理完整的 Codex 交接文档（同步纳入小幽灵式加速度跟随、默认停留附近 1 世界单位、停留 15 秒、1 世界单位参考原版萤火虫光照等开发需求）。
