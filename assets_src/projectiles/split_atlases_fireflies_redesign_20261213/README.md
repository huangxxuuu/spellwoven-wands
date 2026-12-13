# 萤虫伴飞（`fireflies`）方案 A「萼帽萤灯灵」正式透明拆件图集（2026-12-13）

- 选定方案：用户于 2026-12-13 审计确认 **方案 A · 萼帽萤灯灵**（彻底去虫化：零节肢虫腿、零长触须、零黑硬虫头、零蛾毛翅、零地面阴影）。
- 本地工具与参数：`D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`，`--model gpt-image-2.6-sunburst --size 1536x1024 --quality high --background transparent`；参考图：图 1 `concepts_fireflies_redesign_20261213/fireflies_a-concept-01.png`、图 2 `spell_card_subjects/fireflies_redesign_20261213/fireflies_a-01.png`。
- 产出文件：
  - 原始返回源图（保留审计）：`fireflies_a-split-atlas-01.png`（元数据与用量：`fireflies_a-split-atlas-01.png.json`）
  - 推荐采用清理图（清理 `alpha<=6` 微底尘，无损保留全部可见柔光）：`fireflies_a-split-atlas-01-clean.png`
  - 多背景 QA 对照图：`qa/fireflies_a-qa-white-grey-savanna.png`（白底 / 中灰红格 / 稀树草原 / 冬季雪地）
  - 逐格边界与分离岛屿测量：`qa/qa_report.json`
  - Codex 完整开发交接文档：`HANDOFF_CODEX.md`

## QA 指标与 API 用量

| 文件 | 尺寸 | 非空格 | 纯透明占比 | 网格触碰（竖/横/外框 `a>=24`） | 模型 | 文本/图片输入/输出/合计 tokens |
| --- | --- | :---: | ---: | :---: | --- | --- |
| `fireflies_a-split-atlas-01-clean.png` | `1536×1024`（`4×3`） | `12/12` | `85.37%` | **`0 / 0 / 0`** | `gpt-image-2.6-sunburst` | `2,675 / 2,560 / 1,372 / 6,607` |

## 当前状态

- 本轮仅完成美术提示词、定稿源图、QA 核验与 Codex 交接文档；**未修改任何游戏代码、未替换运行资源、未执行构建或测试**。
