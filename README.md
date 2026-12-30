# MoonBead — 拼豆图纸生成核心库（MoonBit）

[![CI](https://github.com/SorenJiAPong/MoonBead/actions/workflows/ci.yml/badge.svg)](https://github.com/SorenJiAPong/MoonBead/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![mooncakes](https://img.shields.io/badge/mooncakes-SorenJiAPong%2Fmoonbead-blue)](https://mooncakes.io/docs/SorenJiAPong/moonbead)

MoonBead 是用 MoonBit 实现的拼豆（fuse bead / Perler）图纸生成核心库：
从图片文件（PPM/PGM/BMP 解码）或像素矩阵出发，缩放适配拼板、把颜色
映射到固定拼豆色卡的色号，输出带坐标的图纸（文本/SVG/JSON）、
用豆清单与拼豆进度数据。

解决的真实问题：屏幕 RGB 颜色与实体豆子色号对不上、按 RGB 欧氏距离选色
导致成品偏色、手工数豆易错。MoonBead 把最核心、可复用的算法层抽成
开源库：感知色差驱动的最近色映射、网格量化与可选抖动、色板子集约束、
用豆统计与坐标导出，全部可写确定性单元测试。

## 功能

- **色彩转换**（`color.mbt`）：sRGB → 线性 RGB → CIE XYZ（D65）→ CIELAB。
- **色差**（`delta_e.mbt`）：完整 CIEDE2000（kL=kC=kH=1，含 G 补偿、
  色相角处理、RT 旋转项），用 Sharma 等人（2005）公开参考向量回归测试。
- **色卡与子集**（`palette.mbt`）：色卡条目含色号、名称、sRGB 与预计算
  Lab；`palette_subset` 只保留手头已有的色号（缺货/未买的豆不参与选色）；
  最近色按 CIEDE2000 线性扫描，平局取先出现者，结果确定。
- **图片解码**（`image.mbt`）：纯 MoonBit 解码 PPM/PGM（P2/P3/P5/P6，
  含注释、maxval 缩放、16 位采样）与 BMP（24/32 位未压缩、上下翻转、
  行填充、全零 alpha 按不透明处理）；`decode_image` 按魔数自动识别，
  `encode_ppm` 写回二进制 PPM。坏文件返回带说明的 `ImageError`，
  不崩溃；超大尺寸头在分配内存前就被拒绝（上限 6400 万像素）。
  PNG/JPEG 不在本库范围（见「限制」）。
- **缩放**（`resize.mbt`）：`resize_pixels` 区域平均（照片缩小不丢色）
  与最近邻（像素画不糊边、不造新色）两种模式，alpha 同步处理；
  `fit_grid` 等比适配拼板且不放大，`resize_to_fit` 一步把照片缩到
  100×100 板内。
- **网格量化**（`quantize.mbt`）：输入像素矩阵（RGBA + 宽高）与目标
  网格，区域平均采样；平均 alpha < 128 的格子为空格；可选抖动
  （默认关，卡通图通常不开更干净）：Floyd–Steinberg 误差扩散与
  Bayer 4×4 有序抖动（纹理规整、完全确定）两种模式。
  像素数组短于声明的宽×高、或维度非正时返回空图纸而非崩溃，
  输入校验有边界测试（含超大尺寸防溢出）。
- **SVG 图纸**（`svg.mbt`）：`export_svg` 输出独立 SVG——每格按豆子
  参考色填色、格内印色号（字色按明度自动黑/白）、上下左右坐标、
  细网格线 + 每 10 格红线，浏览器打开即可放大逐格照着拼；
  色号做 XML 转义与非法控制字符替换，文档恒可解析。
- **通用色卡**（`generic_palette.mbt`）：216 色 web-safe 色阵
  （`G001`–`G216`）+ 24 阶灰阶（`GY00`–`GY23`，黑白/灰度图专用）
  = 240 色，规模与真实色卡同量级，供演示、基准与管线测试；
  色号明确标注 generic，不是任何品牌色号，不冒充。
- **用豆统计**（`stats.mbt`）：每色号颗数（降序）、总颗数、按豆径
  （2.6mm / 5mm）换算成品尺寸（cm）。各色颗数之和恒等于非空格数。
- **坐标导出**（`export.mbt`）：JSON（meta、palette、每格 x/y/code、统计）
  与文本图纸（坐标轴、每 10 格分隔标记，对应印刷图纸的红线）；
  `export_pages` 按拼板尺寸分页（如 52×52），每页保留全局坐标与页眉，
  100×76 图纸自动拆成 2×2 页，拼接时不用重新编号。
- **跨品牌色号对照**（`brand.mbt`）：各品牌（MARD/COCO/漫漫/盼盼/咪小窝）
  共用同一标准色系但编号不同。`CrossRef` 表结构 + `cross_code` 翻译、
  `canonical_code` 归一、`brand_coverage` 覆盖率检查；无对应色号时返回
  空串而非猜一个错色。真实对照表由调用方以数据传入，本库不抓取、
  不分发品牌全量色卡；内置 demo 表别名是虚构示例，不是真实映射。
- **背景处理**（`background.mbt`）：图纸始终生成完整带色号背景，拼不拼
  由使用者选：`KeepAll` 全拼、`TransparentEmpty` 透明留空、
  `RemoveBorder` 边缘泛洪去背景（主体内部同色区域因不可达而保留）、
  `FillEmpty` 空格填指定色。
- **色卡导入导出**（`palette_io.mbt`）：CSV 互换格式
  `code,name,#RRGGBB`，表格维护色卡直接导入；坏行计数上报、
  重复色号拒绝，不静默丢数据；`parse_hex`/`to_hex` 往返一致。
- **图纸变换**（`transform.mbt`）：左右/上下镜像（烫画转印）、
  90° 旋转、裁空边；`cell_at`/`code_at` 安全取格。
- **保真度量**（`quality.mbt`）：`mean_delta_e`/`max_delta_e`
  量化成品与原图的感知色差，买豆前先知道图纸偏多少；尺寸对不上
  （含手搭 Pattern 的 cells 与声明网格不一致）返回 -1，不给假分；
  全空图纸返回 0。
- **智能拼豆板**（`smartboard.mbt`）：智能板是 104×104 LED 板，蓝牙连
  App，选一个颜色板子只点亮该颜色的位置，跟着灯拼不用数格子。
  `positions_by_color` 按颜色分组导出每色全部坐标（阅读顺序、1 起编号，
  与用豆清单同序），`positions_of` 取单色位置，`export_positions_json`
  输出 App 逐色点亮所需 JSON；空格不进任何组——不拼背景就是不亮。
  `board_fit`/`boards_needed`/`board_fit_report` 按 52×52 / 104×104
  规格（MARD 色号）校验图纸放不放得下、要几块板。
- **限色**（`limit.mbt`）：`limit_colors` 把用色压到上限以内——反复合并
  CIEDE2000 最接近的一对颜色，少用色并入多用色；不产生色卡外颜色、
  不移动格子、结果确定。少买几包豆、少分拣几色。
- **拼豆进度**（`session.mbt`）：大图拼一半一半、分两次——
  `mark_rows_done` 标记已拼行、`mark_code_done` 标记已拼完的颜色，
  `remaining_counts`/`export_remaining_text` 给出剩余清单（用量降序，
  拼完的颜色直接消失），`export_progress`/`import_progress`
  把进度存成几行文本、明天恢复接着拼；`progress_ratio` 报完成比例。
- **防看岔引导**（`session.mbt`）：`row_guide`/`column_guide` 把一行/一列
  念成游程（`H7 x3, A1 x5`），不用逐格数；`export_text_guided`
  四边都有坐标（列号上下、行号左右）、每 10 格分隔、当前行 `>>` 标记，
  从豆盘抬头回来一眼找到位置。
- **相近色警告**（`session.mbt`）：`similar_color_warnings` 检查图纸实际
  用到的颜色对，CIEDE2000 小于阈值（默认 5）就警告——两色太接近，
  在豆盘里容易拿混；带每色颗数，合并与否由拼的人决定。
  `codes_by_usage` 按用量降序排色号，摆豆盘/智能板逐色点亮同序。

## 安装

需要 MoonBit 工具链（`moon` 命令）：

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
git clone https://github.com/SorenJiAPong/MoonBead.git
cd MoonBead
```

作为依赖使用时（已发布到 mooncakes.io）：

```bash
moon add SorenJiAPong/moonbead
```

然后在你的 `moon.pkg` 中 `import { "SorenJiAPong/moonbead" }`，
代码里以 `@moonbead.xxx` 调用（见下方 API 速览）。

## 快速开始

```bash
moon test               # 运行全部测试（48 个）
moon run cmd/main       # 完整演示：12x10 爱心图纸 + 用豆清单 + 全部功能
moon run examples/minimal   # 最小示例：像素进，图纸 + 用豆清单出
moon run examples/endtoend  # 端到端：PPM 字节解码→适配拼板→量化→文本/SVG/JSON
moon run --target native examples/cli -- examples/endtoend/sample.ppm
                        # CLI 转换器：图片文件进，SVG+JSON 文件出（写在图片旁）
moon bench              # 基准测试（量化/CIEDE2000/解码/SVG 导出）
```

示例输出（节选）：

```text
MoonBead demo: 12x10 heart pattern
     1  2  3  4  5  6  7  8  9  10 | 11 12
   1 H1 H1 H1 H1 H1 H1 H1 H1 H1 H1 | H1 H1
   2 H1 H1 H7 H7 H1 H1 H1 H1 H7 H7 | H1 H1
   ...
Bead shopping list:
  H1: 54
  A1: 40
  H7: 24
  A2: 2
Total beads: 120
Finished size (2.6mm beads): 3.12 x 2.6 cm
Beads with border background removed: 66
Colors used: 4 -> 3 after limiting to 3
MARD H7 in COCO codes (demo table): C02
Pegboard pages at 6x5: 4
```

最小示例（`moon run examples/minimal`）完整输出——4×2 像素进，
带坐标图纸与用豆清单出，透明像素是空格 `..`：

```text
     1  2  3  4
   1 A1 H1 H7 ..
   2 D1 C1 B2 A1

Bead shopping list:
  A1: 2
  H1: 1
  H7: 1
  B2: 1
  C1: 1
  D1: 1
Total beads: 7
```

端到端示例（`moon run examples/endtoend`）输出节选——内嵌的 P6 PPM
字节解码后适配 100×100 板、量化、导出（同图样本数据在
`examples/endtoend/sample.ppm`，P3 文本形式可直接查看）：

```text
Decoded PPM: 12x10
Fitted to 100x100 board: 12x10
     1  2  3  4  5  6  7  8  9  10 | 11 12
   1 H1 H1 H1 H1 H1 H1 H1 H1 H1 H1 | H1 H1
   ...
Bead shopping list:
  H1: 54
  A1: 40
  H7: 24
  A2: 2
Total beads: 120
SVG chart: 24279 bytes (open in a browser to bead from)
JSON export: 4079 bytes
Generic chart entries: 240
```

CLI 转换器（native 目标，文件读写走 `moonbitlang/core/async/fs`）
对样本图的真实输出，SVG/JSON 写在图片文件旁边：

```text
$ moon run --target native examples/cli -- examples/endtoend/sample.ppm
examples/endtoend/sample.ppm: 12x10 -> 12x10 chart, 120 beads
  H1: 54
  A1: 40
  H7: 24
  A2: 2
wrote examples/endtoend/sample.svg and examples/endtoend/sample.json
```

## 功能矩阵

| 阶段 | 能力 | 入口 |
| :--- | :--- | :--- |
| 输入 | PPM/PGM/BMP 解码、格式嗅探、PPM 写出 | `decode_image` / `decode_pnm` / `decode_bmp` / `encode_ppm` |
| 预处理 | 区域平均/最近邻缩放、等比适配拼板 | `resize_pixels` / `fit_grid` / `resize_to_fit` |
| 选色 | CIEDE2000 最近色、色卡子集、通用 240 色卡 | `nearest_code` / `palette_subset` / `generic_full_palette` |
| 量化 | 网格量化、Floyd–Steinberg / Bayer 抖动、限色合并 | `quantize` / `limit_colors` |
| 图纸 | 文本/SVG/JSON 图纸、拼板分页、镜像裁边 | `export_text` / `export_svg` / `export_json` / `export_pages` |
| 统计 | 用豆清单、成品尺寸、保真度量 | `bead_counts` / `finished_size_cm` / `mean_delta_e` |
| 拼豆过程 | 背景模式、进度存档、防看岔引导、相近色警告 | `apply_background` / `export_progress` / `row_guide` |
| 硬件 | 智能板逐色坐标、52/104 规格校验 | `positions_by_color` / `board_fit_report` |
| 互换 | 色卡 CSV 导入导出、跨品牌色号对照 | `parse_palette_csv` / `cross_code` |

## 架构

```mermaid
flowchart LR
  A[PPM/PGM/BMP 文件] --> B[image.mbt 解码]
  A2[调用方像素矩阵] --> C
  B --> C[resize.mbt 缩放适配拼板]
  C --> D[quantize.mbt 量化+抖动]
  E[色卡: demo/通用240/CSV导入] --> D
  F[color+delta_e CIEDE2000] --> D
  D --> G[Pattern 图纸]
  G --> H[export 文本/SVG/JSON/分页]
  G --> I[stats 用豆清单/尺寸]
  G --> J[session 进度/引导/警告]
  G --> K[smartboard 逐色坐标]
  G --> L[background/limit/transform 后处理]
```

核心是纯函数管线：每一步输入输出都是普通数据结构（`DecodedImage`、
像素数组、`Pattern`），无全局状态、同输入恒同输出，四目标
（wasm/wasm-gc/js/native）行为一致；文件读写只在 `examples/cli`
的 native 入口里，库本身不碰文件系统。

## API 速览

```moonbit
// 图片文件字节 -> 像素（PPM/PGM/BMP 自动识别，坏文件返回 Err 不崩溃）
let image = match @moonbead.decode_image(file_bytes) {
  Ok(img) => img
  Err(e) => fail(e.message())
}
let fitted = @moonbead.resize_to_fit(image, 100, 100)  // 等比适配拼板
let palette = @moonbead.demo_palette()              // 内置示例色卡
let owned = @moonbead.palette_subset(palette, ["H1", "H7", "A1"])
let pattern = @moonbead.quantize(pixels, 12, 10, 12, 10, owned, dither=false)
let counts = @moonbead.bead_counts(pattern, owned)  // 用豆清单
let json = @moonbead.export_json(pattern, owned)    // JSON 图纸
let text = @moonbead.export_text(pattern, owned)    // 文本图纸
let svg = @moonbead.export_svg(pattern, owned)      // SVG 图纸，浏览器打开拼
let bayer = @moonbead.quantize(pixels, 12, 10, 12, 10, owned, dither_mode=Bayer)
let big_chart = @moonbead.generic_full_palette()    // 通用 240 色（非品牌色号）

// 背景：不拼背景（边缘泛洪去除，内部同色保留）
let no_bg = @moonbead.apply_background(pattern, owned, RemoveBorder)
// 限色：最多 24 色，相近色自动合并
let capped = @moonbead.limit_colors(pattern, owned, 24)
// 分页：按 52x52 拼板拆页，保留全局坐标
let pages = @moonbead.export_pages(capped, owned, 52, 52)
// 跨品牌：MARD 色号翻译成 COCO 色号（对照表由调用方提供）
let coco = @moonbead.cross_code(refs, "MARD", "H7", "COCO")
// 色卡 CSV 导入（坏行计数，不静默丢弃）
let parsed = @moonbead.parse_palette_csv(csv_text)
// 保真度：成品与原图的平均感知色差
let score = @moonbead.mean_delta_e(pattern, owned, pixels)
// 智能板：按颜色分组坐标，App 逐色点亮
let groups = @moonbead.positions_by_color(capped, owned)
let light_json = @moonbead.export_positions_json(capped, owned)
let fit = @moonbead.board_fit_report(capped)  // 52/104 规格校验
// 镜像（烫画转印）+ 裁空边
let print_ready = pattern.flip_horizontal().crop_empty()
// 进度：拼完上半部分，存档明天恢复，剩余清单照着拼
let progress = @moonbead.mark_rows_done(@moonbead.new_progress(), 50)
let save = @moonbead.export_progress(progress)
let resumed = @moonbead.import_progress(save)
let left = @moonbead.export_remaining_text(capped, owned, resumed)
// 防看岔：逐行游程 + 四边坐标当前行标记
let guide = @moonbead.row_guide(capped, owned, 51)
let chart = @moonbead.export_text_guided(capped, owned, highlight_row=51)
// 相近色：开拼前先看哪两色容易拿混
let warnings = @moonbead.similar_color_warnings(capped, owned)
```

真实色卡由调用方以数据形式传入（`BeadColor::new(code, name, rgb)`），
本库不抓取、不分发任何品牌的全量色卡数据；内置 `demo_palette` 只有
14 个示例色，`generic_full_palette` 是 240 色通用色阵（色号为本库
自有 generic 标注），都仅供示例、基准与管线验证，买豆请用真实色卡。

## 为什么做这个项目（来自真实拼豆经验）

作者平时去拼豆店现场拼豆，豆子也多在店里买。这个库的功能不是
凭空想的，每一条都对应拼的时候真遇到的问题：

- **最烦数格子**：大图很容易看错、看岔一行，错一格后面全错。
  所以图纸导出带完整坐标、每 10 格一条分隔线（对应印刷图纸的
  红线），大图按拼板尺寸分页且每页保留全局坐标——照着坐标走，
  不用从头数，拼错了也知道错在哪一格。
- **豆子是通用色系**：现在各家拼豆大多共用同一套标准色系，
  在哪家店买其实差不多，区别只是色号编号不同。所以做了跨品牌
  色号对照：图纸用哪家的色号标，换一家店的豆子也能对照着找。
- **背景一般不拼**：实际拼的时候背景通常留空。但图纸必须先把
  完整背景生成出来、标好色号，拼不拼是拼的人自己的选择，
  不能由工具自作主张删掉。所以背景处理是显式模式（全拼/留空/
  去边框背景/填色），默认完整保留。
- **大图起码拼一天**：店里最大 100×100，一般拼一半一半、分两次，
  起码拼一天，店员帮忙烫。拼这么久，看岔一格返工成本极高，所以
  防看岔是硬需求：坐标、每 10 格分隔、分页保留全局坐标。现在店里
  有智能拼豆板（104×104 LED 板，蓝牙连 App，选一个颜色只亮该颜色
  位置，跟着灯拼不用数格子），看岔问题被硬件解决了——但前提是
  图纸数据能按颜色分组喂给板子，所以本库提供 `positions_by_color`
  逐色坐标导出和 52×52 / 104×104 规格校验，100×100 图纸正好放进
  一块 104 智能板，不用拼板拼接。
- **图纸要还原原图**：做图纸图的是还原和清晰，不是图方便。
  所以选色用感知色差 CIEDE2000 而不是省事的 RGB 距离，限色
  合并也按色差最小的一对先合、且可测保真度（mean_delta_e）——
  省颜色可以，但不能悄悄牺牲还原度，偏多少要能算出来给人看。

## 真实场景完整流程（店里拼一张 100×100）

1. **选图定规格**：店里最大 100×100，`board_fit_report` 确认一块
   104×104 智能板放得下，不用拼板拼接；背景完整生成标好色号，
   拼不拼背景自己选（`apply_background` 的 `RemoveBorder`）。
2. **开拼前检查**：`similar_color_warnings` 看哪两色太接近容易拿混，
   要合并用 `limit_colors`；`bead_counts`/`codes_by_usage` 按用量
   降序摆豆盘；`mean_delta_e` 确认图纸还原度。
3. **第一天拼一半**：智能板用 `positions_by_color` 逐色点亮跟着灯拼；
   纸质图纸用 `export_text_guided` 四边坐标 + 当前行标记，
   拿不准的行用 `row_guide` 念游程核对，不逐格数。
4. **收工存档**：`mark_rows_done(progress, 50)` 标记上半部分，
   `export_progress` 存成几行文本；`export_remaining_text`
   看还剩哪些色、各多少颗。
5. **第二天恢复**：`import_progress` 读回存档，剩余清单只剩没拼的，
   接着拼下半部分；拼完店员帮忙烫。起码一天的活，看岔一格返工
   成本高，所以坐标、分隔、游程、逐色点亮层层防错。

## 项目结构

| 文件 | 职责 |
| :--- | :--- |
| `color.mbt` / `delta_e.mbt` | sRGB→CIELAB 转换、CIEDE2000 色差 |
| `image.mbt` / `resize.mbt` | PPM/PGM/BMP 解码与 PPM 写出、缩放与拼板适配 |
| `palette.mbt` / `palette_io.mbt` | 色卡与子集约束、CSV 导入导出、hex 互转 |
| `generic_palette.mbt` | 通用 216 色阵 + 24 阶灰阶（generic 标注） |
| `quantize.mbt` | 网格量化、区域平均、Floyd–Steinberg/Bayer 抖动、输入校验 |
| `svg.mbt` | SVG 图纸导出（格内色号、坐标、每 10 格红线） |
| `background.mbt` / `limit.mbt` | 背景模式（泛洪去边等）、限色合并 |
| `export.mbt` / `stats.mbt` | JSON/文本图纸、分页导出、用豆统计与尺寸 |
| `brand.mbt` | 跨品牌色号对照与覆盖率 |
| `quality.mbt` | 保真度量（mean/max delta E） |
| `smartboard.mbt` | 智能板逐色坐标、52/104 规格校验 |
| `session.mbt` | 拼豆进度存档、防看岔引导、相近色警告 |
| `cmd/main/` | 完整功能演示（`moon run cmd/main`） |
| `examples/minimal/` | 最小使用样例（`moon run examples/minimal`） |
| `examples/endtoend/` | 端到端管线示例 + `sample.ppm` 样本数据 |
| `examples/cli/` | native CLI 转换器：图片文件→SVG/JSON 文件 |
| `moonbead_test.mbt` | 48 个测试：核心路径、边界与异常输入、伪随机不变量 |
| `moonbead_bench_test.mbt` | 基准：量化/CIEDE2000/解码/SVG（`moon bench`） |

## 开发与验证

```bash
moon check --deny-warn   # 类型检查（警告视为错误）
moon build               # 构建
moon test                # 全部测试
moon test --target all   # wasm / wasm-gc / js / native 四目标
moon fmt --check         # 格式检查
moon run cmd/main        # 完整演示
moon bench --release --target native  # 基准（release/native）
```

本机实测（2026-12-30，release/native，`moon bench` 均值；机器为
云端共享 CPU，绝对值仅供量级参考）：

| 基准 | 均值 |
| :--- | :--- |
| 量化 100×100 渐变图 × 通用 240 色卡（每格颜色皆不同，最坏情况） | 652 ms |
| 量化 100×100 × demo 14 色卡 + Bayer 抖动 | 67 ms |
| CIEDE2000 批量 10000 次 | 2.49 ms |
| 解码 PPM 100×100 | 0.47 ms |
| 导出 SVG 100×100 图纸 | 15 ms |

CI（`.github/workflows/ci.yml`）在 Ubuntu/macOS/Windows 三系统上
跑同样的检查、构建与测试（含 `--release`）。

## 设计选择

- **为何 CIEDE2000 而非 RGB 欧氏距离**：人眼对不同色相/明度的敏感度
  差异很大，RGB 距离选出的"最近色"拼出来经常偏色；CIEDE2000 是
  工业界标准感知色差，代价是每格对数百色卡做一次完整公式计算，
  在拼豆网格规模（万级格子）下线性扫描完全够快。
- **为何只解码 PPM/PGM/BMP**：这三种格式无压缩、无专利、可纯
  MoonBit 零依赖实现且可确定性测试，覆盖「从文件到图纸」的完整
  闭环；PNG/JPEG 需要 DEFLATE/DCT 解码器，体积与攻击面都大得多，
  留给调用方（解码后把像素矩阵喂给本库即可）。
- **为何抖动默认关**：抖动平滑渐变但产生噪点，卡通/像素风图纸
  关掉更接近手工成品观感；照片类可按需开启。

## 与通用颜色库的区别

mooncakes 已有通用颜色库（颜色转换、调色板等）。MoonBead 是其下游
**应用层领域库**：固定色卡色号映射、色板子集约束、拼豆网格量化、
带坐标图纸与用豆清单导出——面向实体手工的完整链路，通用库没有。

| | 通用颜色库 | MoonBead |
| :--- | :--- | :--- |
| 颜色转换/色差 | 有 | 有（CIEDE2000，公开向量回归） |
| 图片文件解码 | 通常无 | PPM/PGM/BMP 纯 MoonBit 解码 |
| 固定色卡色号映射 | 无 | 核心功能，含子集约束与限色 |
| 网格量化/抖动 | 无 | 区域平均 + Floyd–Steinberg/Bayer |
| 图纸导出 | 无 | 文本/SVG/JSON/分页，带坐标与红线 |
| 手工过程支持 | 无 | 进度存档、防看岔、智能板逐色坐标 |

## 限制（如实写）

- 不解码 PNG/JPEG/WebP：调用方解码后传像素矩阵，或先转成
  PPM/BMP 再喂 `decode_image` / CLI。
- 内置色卡（demo 14 色、generic 240 色）不是任何品牌色卡；
  真实买豆必须用 `parse_palette_csv` 导入手头豆子的真实色卡。
- 最近色是线性扫描：240 色卡 × 100×100 全渐变最坏约 0.65 s
  （release/native 实测）；平面图有颜色缓存，实际快得多。
  色卡到千级时应考虑空间索引，本库暂未做。
- CLI 文件读写仅 native 目标（`async/fs` 限制）；库本身四目标可用。
- 解码像素上限 6400 万，超限明确报错而非截断。

## 参考来源

- Sharma, Wu & Dalal (2005), *The CIEDE2000 Color-Difference Formula:
  Implementation Notes, Supplementary Test Data, and Mathematical
  Observations* — CIEDE2000 公式与测试向量来源。
- CIE 15:2004 色度学标准 — sRGB/XYZ/Lab 转换与 D65 参考白。

## AI 使用说明

本项目使用 AI 编程工具辅助代码生成、接口设计、测试与文档；
选题、技术路径（CIEDE2000 选型、像素矩阵输入、抖动默认关等）
与质量把关由参赛者本人掌握，关键公式用公开参考向量验证。

## 许可证

MIT，见 [LICENSE](LICENSE)。
