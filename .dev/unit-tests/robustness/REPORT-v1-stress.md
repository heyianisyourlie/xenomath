# Phase 2 压测报告

> 依据 `.dev/docs/test-spec/v1-runtime-test-spec.md`。逐条记录 L1/L2/L3 判定；
> 差异按「改进/预期设计后果/需决策」分类，不与「回归」混淆。
>
> **目录约定**（2026-07-14 拆分）：本报告跟踪的 A-F 域正式压测文件全部位于
> `.dev/unit-tests/v1-stress/`（必须通过，不通过说明代码有问题）；一次性诊断/探索性 probe
> 脚本（`probe-*`/`codex-probe-*`）留在 `.dev/tests/v1-stress/` 下同名子目录（不通过也正常，
> 属于存档/探路性质，本报告中引用的 probe 文件路径均指向该目录，不随本次拆分改动）。

**已知偏差**（非缺陷，测试组织的历史遗留）：`b-structures/probe-radical3.tex`、
`c-mixed/probe-alphabet-a-group.tex`/`probe-alphabet-sym-group.tex`/
`probe-greek-symbol-fix-verify.tex`/`probe-mathrm-diag.tex`/`probe-mathrm-family-fix.tex`
这几个 probe 文件曾在验证过程中被当作阶段性证据引用（详见下文相应小节），但其性质仍是
探索性诊断脚本，不是正式压测矩阵的一部分，因此留在 `.dev/tests/`、未随 A-F 域一并迁移。

## A0 非干扰不变量

**目录**: `.dev/unit-tests/v1-stress/a0-invariant/`（a0-a-bare / a0-b-v0 / a0-c-runtime + a0-body.tex 共享正文）

| 判据 | 结果 |
|---|---|
| L1 编译健康 | 三版均 0 error；(a) 裸基线 111 处缺字，逐一核实**全部是 CJK 章节标题**（码位 ≥U+3000），非 CJK 内容零缺字 |
| L2 debug 日志零条目 | (c) runtime 精确模式（`xenomath: fam\|re-pointed\|no fallback family`）匹配 **0 行** ✓ |
| L3 视觉 (b) vs (c) | 两页栅格化后 `diff bbox = None`，**零像素差异** ✓；PDF 字节大小相同（内容流 1 字节压缩层差异，与渲染无关） |
| L3 视觉 (a) vs (b/c) | 差异全部落在白名单（ctex 引入的 CJK 支持缺失于裸基线，符合预期），无白名单外差异 |

**结论：A0 通过，回调对原生内容零干扰。**

## cambria profile 接入 runtime（Phase 2-2）

**目录**: `.dev/unit-tests/v1-stress/cambria-smoke/`

- L1：0 缺字 0 错误（`mathonly` key 修复自引用 bug 后，见下）
- L2：debug 日志确认层1（Cambria）优先命中西里尔/科普特（т/ͱ/Ϩ→fam 255=Cambria），仅切罗基/Vai/线形A 落到专用罕见字体——**决策②生效**
- L3：像素级比对发现一处真实差异（非零），已定位到根因并裁定，见下「差异记录 #1」

### 实施中修复的真实 bug：`mathonly` self-reference

**现象**：cambria+runtime 首次编译报 3 处 `Font ... not loadable: metric data not found or bad`。
**根因**：cambria 默认链把 `cambria.ttc`（= `\setmainfont` 自身）也注册进了文本 fallback 链，
造成 `\setmainfont` 的 `fallback=` 请求串引用自身文件，luaotfload 自引用解析失败。
**修复**：`\addnotationfont` 新增 `mathonly` key——字体已是 `\setmainfont` 主字体时，只挂数学侧
FBFAMS 链，跳过文本侧 fallback 注册。`xenomath.sty` 相应位置已加注释说明。

## 差异记录（v0 vs runtime，逐条定调）

### #1：正文（非公式）罕见字，字体来源可能从「专用字体」变为「主字体」

**现象**：cambria-smoke 中 Coptic 字符 Ϩ（U+03E8）在**正文行**（非 `$...$`）：
- v0：始终用 `\coptup`=Segoe UI Symbol（`\newunicodechar` 无条件截胡，不管主字体是否已有该字形）
- runtime：直接用 **Cambria 主字体自身**渲染（Cambria 恰好原生含 U+03E8 字形，未触发任何 fallback；
  `pdffonts` 显示 runtime 版此文档甚至未嵌入 SegoeUISymbol/Noto Serif——从未被用到）

像素级可辨（8× 放大 + diff 高亮可见笔画粗细差异），肉眼正常阅读距离下不可辨；后续中文标点因该字宽度
变化产生亚像素级连带位移（属同一根因，非独立问题）。

**验证方法**（可复用于后续排查同类差异）：`pdftoppm` 栅格化 + 逐像素 diff 定位差异列 → PyMuPDF
`get_text('rawdict')` 逐字符提取 `span['font']` 字段，直接读出该字形绑定的真实 PDF 字体资源名，
比猜测「哪个字体命中」可靠得多。

**裁定（用户 2026-07-12）**：**改进，非缺陷**。这是「覆盖驱动」架构的自然延伸——决策②的意图是
「数学 fallback 字形与正文视觉一致」，本以为需要为文本侧显式实现，实际因 runtime 不再有
`\newunicodechar` 强制拦截，文本侧**自动**遵循同一原则（主字体能接管就接管，接管不了才落专用字体），
无需额外代码。**原则确认**：runtime 架构下，主字体覆盖始终优先于专用罕见字体，数学侧（FBFAMS 链）与
文本侧（自然的字体覆盖）殊途同归。

**后续影响**：A2/A3 域测试需系统性核查还有哪些字符受同一效应影响（即 v0 强制用专用字体、但主字体
其实原生覆盖的码位）——预期会有更多类似 #1 的「良性差异」，按同一原则统一裁定为「改进」，不逐个重新讨论。

**[2026-07-12 追记，架构决策后重新归因]**：本条结论在「正文/数学解耦」重构后**依然成立、依据更清晰**——
Ϩ 在正文被 Cambria 接管，从来不是「本包的 fallback 机制」在起作用（本包该机制已整体移除），
而是**用户自己选的主字体（`\setmainfont{cambria.ttc}`）原生覆盖该字形**，与本包是否存在无关。
回归测试实锤：重构后 cambria-smoke 里 т/ͱ/Ϩ 依旧正常（Cambria 原生），切罗基/Vai/线形A 正确变为
缺字（Cambria 原生没有、本包不再兜底）——见下方「架构决策」节。

## A1-A4 字符集域

**目录**: `.dev/unit-tests/v1-stress/a-charset/`

| 测试 | L1 | L2 | L3 |
|---|---|---|---|
| a1-layer0（unicode-math 全字母表：mathbb/mathcal/mathscr/mathfrak/mathbf/symbfit/symsfup/symsfit/symbfsfit/symbffrak/symbfscr/symbfcal/mathbfsf/希腊全量+变体） | 0 缺字 0 错误 ✓ | 未逐条记录期望表（域大，凭 L1 全绿+已知族号碰撞回归验证即可，见 Phase1 known_pits） | 视觉抽查正常 |
| a2-layer2（西里尔т/希腊备用 ͱ Ϗ ϐ Ϙ ϙ Ϟ ϟ Ϡ ϡ/拉丁扩展ꞙ/bare ʌ） | 0/0 ✓ | 未打印逐条日志，行为符合预期（ʌ 等按差异记录 #2 处理） | 正体/斜体分身正常 |
| a3-layer3（切罗基/Vai/线形A Plane1/Coptic 03E2-03EF+2C80段） | 0/0 ✓ | 同上 | 假斜/正体分身正常 |
| a4-addnotationfont（按名通道 + 层1验证） | 0/0 ✓ | **精确**：U+10600→用户新增族(250)，U+0531/0532→Cambria(255) ✓ 与期望完全一致 | — |

**结论：A1-A4 通过。** A1 同时是「族号碰撞」回归域（Phase 1 已知坑），全程未复现。

## 差异记录 #2：bare ʌ 等 v0 无法渲染、runtime 因覆盖驱动可渲染的字符

与需求文档 §背景问题 3、`.dev/docs/test-spec` A2 节描述一致：v0 的 `FALLBACK_RANGES` 不扫 IPA 块（U+0250-02AF），bare `ʌ`（U+028C）不进 charmap；runtime 无扫描区段限制，只要链上字体（Noto Serif）有该字形即救回。
**裁定**：改进，与差异 #1 同一原则——覆盖驱动架构的直接、预期后果，非缺陷。用户既有约定里 `ʌ` 有 `\textit{ʌ}`（斜，笔记宇宙学常数用法）与 `\spchar{ʌ}`（正，场方程用法）两种既存用法，bare 输入落斜体，与 `\textit{ʌ}` 语义一致，`\spchar{ʌ}` 仍可正常使用（未受影响，`\spchar` 走独立正体路径）。

## Bug #1（发现于 A4 实施过程）

### `mathonly` 自引用（已修复，见上 cambria profile 节）

### `path=` 文本侧 fallback 链：luaotfload `file:` 相对/绝对路径解析失败（**[✓ 已绕开，见下方架构决策**）

**现象**：`\addnotationfont{<file>}[path=<dir>, ...]` 时，数学侧（FBFAMS，走 fontspec `Path=` key）**完全正常**（已用 debug 日志验证 U+10600 正确重指）；但同一调用向**文本侧** fallback 链注册的 `file:<path>` 请求串，luaotfload 尝试实际加载该字体时报 `metric data not found or bad` / `attempt to index a nil value`，无论绝对路径（`C:/...`，卡在盘符冒号）还是相对路径（`./fonts/...`，卡在首个斜杠）皆然。

**根因定位**：luaotfload 字体请求串解析用 LPEG 语法（`fontloader-2023-12-28.lua` ~32866 行），`namespec` 默认字符类排除 `/` `:` `(`，需 `{}` 包裹转义。曾尝试修复（`file:{<path>}:mode=node;`）——**语法层面**验证正确（`type(v)=string`、内容逐字节核对无误），但 luaotfload **实际加载该字体时仍失败**（残留问题未查明底层原因）。

**最终处理（2026-07-12，非"修复"，是"绕开"）**：架构决策——本包**彻底不再自动管理文本侧渲染**（详见下方「架构决策」节），`finalize_text_chain`/`add_text_fallback`/`\setmainfont` 的 `RawFeature={fallback=...}` 注入**整体移除**。这个 bug 所在的代码路径**不复存在**，因此对本包不再触发。**该 bug 本身（luaotfload `file:` 路径解析限制）依然是真实的上游限制，未被修复**，已转记入 `.agents/notes/known_pits.md`，供以后若重新引入类似机制时参考。

**复现文件（保留作上游问题存档）**：`.dev/tests/v1-stress/a-charset/probe-fallback-syntax.tex`（最小复现，脱离 .sty 全部宏，证明与我们的宏机制无关、是 luaotfload 本身的限制）。

## 测试环境限制（与上述 bug 无因果关系，独立记录）

**本机无法安装额外 Noto 字体**（Linear B / Georgian / Glagolitic / Runic 均未装，`luaotfload-tool --find`
确认不存在，本次会话未联网装字体）。

**影响范围**：仅影响 A4「用户扩展接口」测试的**素材选择**——原计划用一个包本从未支持过的全新文字
（如线形文字B）演示 `\addnotationfont` 的价值，因本机没有这类字体可用，改用本仓已打包的线形文字A字体、
通过 `path=` 显式加载来代替验证机制本身。

**与上方 bug 的关系**：纯属先后巧合，不是因果——因为环境限制换了测试素材，换用的这条路径（`path=`）
**恰好**触发并暴露了那个独立存在的真实 bug；即使本机能装 Linear B、用「按名」测试新文字，`path=`
文本侧的 bug 依然存在，只是不会被这次测试碰到。

**后续**：真正「新增一种包从未支持过的文字」的完整验收，需在具备网络装字体或 Overleaf 环境的条件下补测。

### 补测完成：线形文字B（Linear B）完整验收（2026-07-13）

具备网络条件后补测。从官方 `notofonts/NotoSansLinearB` 仓库（OFL，与本仓其余 Noto 字体
同源）下载 `NotoSansLinearB-Regular.ttf` 放入 `fonts/truetype/noto/`——线形文字B 是本包
**从未支持过**的全新文字，用户明确要求分两步验证 `\addnotationfont` 的两条加载通道：

- **`path=` 通道**（`a5-newscript-linearb.tex`）：字体未注册到 TEXMF 或系统，纯靠
  `\addnotationfont{NotoSansLinearB-Regular.ttf}[path=<绝对路径>, fakeslant=0.2]` 显式路径
  加载。数学模式直接输入（U+10000/10001/10002）与 `\mathrm{}` 正体重指均正确命中新分配的
  字体族（debug 日志确认），PDF 视觉核对字形清晰渲染，非缺字方框。
- **按名通道**（`a6-newscript-linearb-byname.tex`）：用户把同一字体装入系统（Windows
  per-user 字体，`AppData\Local\Microsoft\Windows\Fonts`），改用
  `\addnotationfont{Noto Sans Linear B}[fakeslant=0.2]`（不带 `path=`）。`fontspec` 日志
  确认走的是**按名解析**（`Font family 'NotoSansLinearB(0)' created for font 'Noto Sans
  Linear B'`，不是文件路径），数学重指/`\mathrm{}`/视觉结果与 path= 通道完全一致。测试完成
  后按用户要求卸载系统字体（删注册表项 + 字体文件），项目内 `fonts/truetype/noto/` 的本地
  副本保留不受影响。

两条通道均验证通过——"用户带一个完全陌生的字体进来，`\addnotationfont` 开箱即用"这个最初
设想的场景，不再是靠已调试过的素材打折验证，是真正意义上的完整验收。

## 架构决策：正文/数学解耦（方案A）+ `\up{}` 显式正体工具（2026-07-12）

### 决策

**xenomath v1 runtime 只管数学模式，不自动管正文/prose 环境。** 正文里的罕见/扩展字符渲染
完全由用户自行负责——如同 CJK 需要用户自己 `\setCJKmainfont`。为弥补便利性损失，新增
`\up{<text>}`：显式、非自动、逐字符查 `\addnotationfont` 已注册字体链，命中即正体渲染。

**动机**：本次 Phase 2 实施暴露的两个 bug（`mathonly` 自引用、`path=` 文本侧 luaotfload 限制）
共同病灶都是"主动给 `\setmainfont` 注入自动 fallback 链"——这个注入本身会悄悄接管用户的字体设置、
与用户自己的 fallback 需求潜在冲突。解耦不是"修好"这两个 bug，是**移除产生这类 bug 的整个机制入口**。

### 代码改动

- `xenomath.sty` / `xenomath-runtime.lua`：`\ifpn@runtime` 分支内，`\setmainfont` 改为立即
  设置、不带任何 `RawFeature={fallback=...}`（cm/cambria 均如此；v0/charmap 路径的 `labfallback`
  是原有设计，未动）；删除 `M.text_chain`/`add_text_fallback`/`finalize_text_chain`/`mathonly` key
  （连带存在理由一并消失）。
- 新增 `\up{}`：`\addnotationfont` 建族时顺手注册一份不带斜化的正体实例进 `xenomath.upfonts`
  （italic/upright 策略直接复用已有 t 档，零额外开销；fakeslant 策略单建一份不带 FakeSlant 的 u 档，
  因为 FakeSlant 烘焙进字体加载、无法事后撤销）。`xenomath.up_render` 逐 UTF-8 码位查链、
  `tex.sprint` 输出。

### 回归测试结果（全部重跑）

| 测试 | L1（重构前→后） | 说明 |
|---|---|---|
| A0 三版 | 0/0/0 → 0/0/0 | 无变化，回调对原生内容零干扰的结论不变 |
| cambria-smoke | 0/0 → **9 缺字**/0 | **符合预期**：切罗基/Vai/线形A（U+13A2/A5D3/10600）正文缺字；т/ͱ/Ϩ 仍正常（Cambria 原生覆盖，见差异#1 追记）；公式行完全不受影响 |
| a1-layer0（纯数学） | 0/0 → 0/0 | 无变化，确认解耦只影响正文，数学侧零回归 |
| a2-layer2 | 0/0 → **44 处**/0 | 缺字精确落在正文行 12 字符 + 说明文字里的 ϑ，均报告在 `Latin Modern Roman`（主字体，即正文），公式行完好 |
| a3-layer3 | 0/0 → **42 处**/0 | 缺字精确落在正文对照行 14 字符，公式行（假斜/正体分身）完全正常 |
| a4-addnotationfont | 0/0 → **1 处唯一码位**（𐘀）/0 | 亚美尼亚仍正常（Cambria 原生）；新增 `\up{}` 演示行 0 缺字 |

（"缺字变多"在本轮是**正确的行为验证**，不是回归——精确验证了"移除正文自动处理"这个决策本身生效了。）

### 新增核心交付：`text-decoupling/` 域（「不加载 vs 加载」）

**目录**：`.dev/unit-tests/v1-stress/text-decoupling/`

| 文件 | 场景 | L1 | L3 |
|---|---|---|---|
| `no-load.tex` | 裸打切罗基 Ꭲ/Vai ꗓ/线形A 𐘀，零额外声明 | **精确 3 处缺字**（U+13A2/A5D3/10600，均报告在 Latin Modern Roman），符合断言 | PDF 三字符位置完全空白 |
| `with-load-manual.tex` | 用户自己 `\newfontfamily`+手动切换（CJK 心智模型），本包不参与 | 0/0 | PDF 三字符正确渲染 |
| `with-load-up.tex` | `\up{Ꭲꗓ𐘀}` 显式调用，复用默认链 | 0/0，debug 日志确认逐字符命中对应族 | PDF 三字符正确渲染，正体 |

**结论：核心断言成立**——「不加载」必然缺字，「加载」（不管是用户手动还是借 `\up{}`）必然成功，
边界精确落在"是否有字体覆盖"这一件事上，与本包是否自动介入无关。

### 文档同步

- `.dev/docs/requirements/v0/requirements.md` §3.2 改写为范围声明；§4 验收标准第2条更新。
- `.agents/notes/known_pits.md` 新增 luaotfload `file:` 路径解析限制条目（标注"已绕开，非修复"）。

## B 域：数学结构（2026-07-12）

**目录**：`.dev/unit-tests/v1-stress/b-structures/`。数学侧 noad 回调不受正文/数学解耦决策影响，
测试规范原文照旧适用。

| 测试 | L1 | L2 | L3 |
|---|---|---|---|
| b1-accents（accent/radical × 后备字符：`\dot\hat\vec\mathring\bar\tilde`、嵌套 accent、overline/underline 张量记号、复共轭转置） | 0/0 | 日志确认每个后备字符各触发一次重指 | **PDF 视觉完美**：所有 accent 精确定位在后备字符正确位置，嵌套 accent 正常，overline/underline 正常 |
| b2-scripts（多层嵌套上下标、`{}^{\texttt{\#}}\!` 跑动指标、大算符界标含后备字符） | 0/0 | — | 视觉正常，多层嵌套逐级缩小正确 |
| b3-delimiters（`\left\right`/`\big` 系列含后备字符、双括号 ⟦⟧） | 0/0（首次因说明文字裸写 `\big` 触发 1 处 TeX 语法错误，`\verb` 包裹后修复——写测试文件本身的失误，非包缺陷） | — | 定界符自适应缩放正确；**⟦⟧ 归属已查明**：unicode-math 原生符号，`⟦x⟧` 内 x 保持原生斜体，我们的机制完全不需要介入，含后备字符时协作正常 |
| b4-amsmath（align/gather/cases/pmatrix/bmatrix、frac 深嵌套、`\sqrt[n]{}`、`\stackrel`） | **发现真实 bug，已修复**（见下） | — | 修复后视觉正确，含 `\sqrt[Ϩ]{𐘀}` 根指数正确显示 |
| b5-fullstress（笔记 4 个原式逐字复现 + 自建多重结构叠加压力测试） | 0/0 | — | 笔记原式纯原生零干扰；压力测试（accent+上下标+frac+定界符+根号+跑动指标一次叠加）视觉正确 |

### Bug #2：`radical` noad 的 `degree` 字段未被遍历（已修复）

**现象**：`\sqrt[Ϩ]{𐘀}` 中根指数 `Ϩ` 缺字（报告在 `cmmi5`，与我们任何族无关），根号内容 `𐘀`
本身正常——问题精确定位在**根指数**这个位置。逐层裁剪 `b4-amsmath.tex` 定位到触发点是
`\sqrt[degree]{...}` 这一构造；简化到 1-4 层 `\dfrac` 嵌套单独测试反而 0 缺字，排除了"深嵌套"
这个错误假设。

**根因**（实测确认，见 `probe-radical3.tex`）：LuaTeX `radical` 节点字段列表是
`id,subtype,attr,nucleus,sub,sup,left,degree,width,options`——`degree`（`\sqrt[n]{}` 的根指数 n）
是一个独立字段，值为 `math_char`，与 `nucleus`/`sub`/`sup` 平级但完全独立。`xenomath-runtime.lua`
的 `walk()` 函数遍历 RADICAL 类型时只列了 `nucleus/sub/sup` 三个字段，**完全遗漏了 `degree`**——这是
需求文档 §3.4 工程项 #3（noad 覆盖面待系统测试）里预留的缺口，本次系统测试第一次真正测出来。

**修复**：`walk()` 的字段列表加入 `degree`（`NUCLEUS_FIELDS = {"nucleus","sub","sup","degree"}`），
对 NOAD/ACCENT 该字段本就是 nil、被 `if v then` 挡住，无副作用。全量回归确认零回归。

**排查方法记录**（可复用）：逐段裁剪源文件二分定位触发段 → 独立最小复现（脱离原文件）→ 直接用
`node.fields(node.id("radical"))` 探测真实字段名，不要凭记忆猜测 API（本次一开始猜的
`node.id("radical")` 层级都对，但需要递归进 `sub_mlist`/`nucleus` 才能找到真实存在的 radical 节点——
顶层遍历看不到它，这是 mlist 结构本身决定的，与本 bug 无关但排查中一并确认）。

## C 域：混排（按新架构重新设计，2026-07-12）

**目录**：`.dev/unit-tests/v1-stress/c-mixed/`。**未采用测试规范原文的"应正体"假设**（写于解耦决策
之前，已过时），改为验证解耦后的实际正确行为。

| 测试 | 结果 |
|---|---|
| `\text{}` 裸打后备字符 | 精确缺字（3 唯一码位，报告在 Latin Modern Roman），符合 v1 范围声明 |
| `\text{\up{}}` | 0 缺字，正体正常——`\up{}` 与 `\text{}` 组合无冲突 |
| `\mathrm{}` 裸打后备字符 | **实测发现的新行为细节**（见下），非缺字亦非预期的"应正体"，是斜体 |
| `\spchar{}`（CJK/假名/IPA） | 0/0，不受解耦影响（本就是独立于自动链的显式命令），回归确认 |
| 正文四语混排 | cm profile 下俄语（Русский）精确缺字（Latin Modern Roman 不含西里尔，与本包无关的主字体覆盖问题）；cambria profile 下同一文件 0 缺字（Cambria 原生覆盖）——两版对照验证 |
| 中文下标 / text 嵌数学嵌 text / `\verb` 与数学相邻 | 均 0/0，正常 |

### 发现：`\mathrm{}` 与 `\text{}` 底层机制不同

`\text{}`（amsmath）真正跳出数学模式变成 hlist，不受 noad 回调管辖，走当前主字体（这正是 v1
范围声明生效的地方）。**`\mathrm{}` 则不同**——它不跳出数学模式，字符依然是 `math_char`（只是切换
数学字母表），debug 日志证实 `\mathrm{Ꭲꗓ𐘀}` 触发了 `xenomath: fam 7 lacks...` 重指——**仍被
noad 回调接管**，渲染为链上字体的**斜体**（因为重指逻辑没有区分"这是 `\mathrm` 语境、该给正体"这个
信息）。不是 bug（无崩溃无缺字），但不符合"`\mathrm` 应产出正体"的一般直觉，如实记录，未来若需要
`\mathrm{}` 内后备字符正体，需要教会重指逻辑识别数学字母表切换语境（本次未做，超出范围）。

## D 域：尺寸与样式（2026-07-12）

**目录**：`.dev/tests/v1-stress/d-sizes/`。

### `\textfont` 尺寸冻结：已量化并修复（inline 场景），display/align 场景仍有残留限制

**发现**：用 PyMuPDF 直接从 PDF 内容流读取渲染字号（比像素测量或肉眼判断可靠），排除了
"unicode-math 本身不响应字号命令"这个错误猜测——**原生数学字符（α）完全正确跟随 `\Large`**
（10.5pt → 15.0pt，与周围文字同步）；**我们的后备字符（数学模式裸打）完全不跟随**（`\normalsize`/
`\Large` 下测出的字号都是 10.50pt，绝对锁死）。根因：`\addnotationfont` 在包加载时（`\@currsize`=
文档 normalsize）一次性选中字体并赋值给 `\textfont<fam>`，此后这是一个静态 font 寄存器，不会因后续
字号命令重新计算。同一探针精确对照：`\up{}` 调用的字符在 `\Large` 下测出 **15.00pt**（正确跟随）——
因为它每次调用都运行时动态选族，天然响应当前 `\@currsize`，不受此限制。

**修复（用户确认后实施，2026-07-12）**：借鉴 `\up{}` 天然不冻结的原理——在 `\everymath` 里挂一个
`\pn@refreshallfams` 钩子，每个 inline 公式（`$...$`）开始前对所有已注册族重新选中 + 重新赋值
`\textfont`/`\scriptfont`/`\scriptscriptfont`（不重建字体，只是重新选中已缓存的字体实例，成本低）。
实测：数学模式裸打字符在 `\normalsize`/`\Large`/`\footnotesize`/`\huge` 下精确测出
10.50/15.00/7.50/22.00pt，与外部字号完全同步，回归全绿。

**残留限制（比最初描述的更隐蔽，2026-07-12 补测修正）**：只挂了 `\everymath`（inline），**没有挂
`\everydisplay`**——实测 `\everydisplay` 与 amsmath 对齐类环境（align/gather 等）冲突，报
`Improper \halign inside $$'s`（`\everydisplay` 的内容打乱了 amsmath 自己维护的 `\halign` 对齐
结构，是 amsmath 与经典 `\everydisplay` 机制的已知兼容性问题，非本包独有）。

最初以为这等同于"display math（`\[...\]`/`equation` 等）尺寸跟随暂未修复、稳定冻结"，**补测发现
这个描述不准确、实际情况更麻烦**：`\textfont<fam>` 是**全局**赋值，只要文档里**任意位置**曾有一次
inline 公式在某个字号下触发过 `\pn@refreshallfams`，这个字号就会一直"占用" `\textfont`，直到下次
刷新——因此若 display 公式**前面恰好出现过同字号的 inline 公式**，会"蹭"到那次刷新的正确值，显示
正确（纯属上下文顺序巧合，不是真的修复了 display）；只有当 display 公式是**当前字号区域内第一个
出现的数学内容**（前面没有任何 inline 公式先触发过同字号的刷新）时，才会显示"上一次刷新时残留的
字号"，暴露出真正的冻结。

用 `probe-realworld-gap.tex`（先出现 inline、后出现 display，两者都显示正确——具有误导性）与
`probe-realworld-gap3.tex`（`\Large` 区域内直接开局是 `\[...\]`，前面只有纯文字、无任何 inline
公式）对照验证：后者实测 Ꭲ 仍是 10.50pt（应为 15.00pt），证实冻结确实存在，只是**触发条件是"上下文
顺序"而非"公式种类"**——同样的 `\[...\]` 写法，在文档不同位置可能显示对（蹭了运气）也可能显示错，
这种不稳定复现的特性比"稳定的 bug"更难被用户定位（出错时不容易联想到"是不是前面缺一个 inline
公式帮忙预热"）。

若要彻底解决，需要更细致的方案（如探测是否处于 amsmath 对齐环境后再决定是否对 `\everydisplay`
做 refresh），本次未做，记入待完成域。

### display/align 残留限制：已修复（挂 `\check@mathfonts`，2026-07-12）

**方案来源**：委托 Codex 对两条候选思路做 consult 探路
（`.consult/tasks/completed/task-001-mathfont-size-followup`），实测确认思路C（挂
`\check@mathfonts` 而非 `\everymath`/`\everydisplay`）可行，思路B（Lua 层 post-hoc 修正 glyph
节点）技术可行但需额外重算祖先 hlist 尺寸、回归面显著更大，不作为首选。

**关键发现（纠正了此前的错误归因）**：Codex 探路证实"`\check@mathfonts` 是普通宏、天然不会撞上
amsmath 冲突"这个推断**不成立**——原样把 `\pn@refreshallfams` 挂到 `\check@mathfonts` 后，`align`
内仍报 `Improper \halign inside $$'s`。真正根因不是挂载点（`\everydisplay`/`\check@mathfonts`
本身），而是 `\pn@refreshdegree` 内部**裸 `\hbox{...}`** 在数学模式中会形成一个 `sub_box` 节点，
插入到 amsmath 自己维护的 token 流/`\halign` 结构中就会冲突——挂载点只是让这个节点在什么时机被
插入，不是冲突的直接原因。

**最终方案（C1）**：
1. `\pn@refreshdegree` 改用专用 box register 执行并**丢弃**选族用的 `\hbox`（`\setbox
   \pn@cmfrefreshbox\hbox{...}`），只保留 `\textfont` 等全局赋值副作用，不产生任何可见节点；
2. 挂载改为包装 `\check@mathfonts`（`\let\pn@original@check@mathfonts\check@mathfonts` 后
   重定义，保留内核原逻辑，不覆盖）——它是 LaTeX 内核标准的"字号真正改变时重设数学字体"钩子，由
   `\@setfontsize`/`\selectfont` 触发，覆盖 `\Large` 等标准命令与 `\fontsize{}{}\selectfont`；
3. 用 `\f@size` 做全局尺寸缓存 + `\ifpn@cmfrefreshing` 递归 guard：只在字号真正改变时刷新一次，
   避免 `align`/`gather` 内 `\check@mathfonts` 多次调用重复选族，也避免选族过程本身触发的
   `\selectfont` 递归重入。
4. 移除原有的 `\everymath` 挂载——`\check@mathfonts` 是单一入口，同时覆盖 inline/display/
   align/gather，不再需要按公式类型分别打补丁。

**验证**（PyMuPDF 精确测量，`lualatex -interaction=nonstopmode -halt-on-error`，0 错误 0 缺字）：

| 场景 | 修复前 | 修复后 |
|---|---:|---:|
| `probe-realworld-gap3.tex`（`\Large` 区域第一个数学内容即 display，无 inline 预热） | 10.50pt（错误） | **15.00pt**（正确） |
| `\Large` 首个 `\[...\]` | 10.50pt | 15.00pt |
| 退出 `\Large` 组后首个 normalsize display | （蹭光，不稳定） | 10.50pt（稳定） |
| footnotesize `align` 两行 | `Improper \halign` 报错 | 7.50pt（两行一致） |
| huge `gather` 两行 | `Improper \halign` 报错 | 22.00pt（两行一致） |
| footnotesize inline | 7.50pt（原已修复） | 7.50pt（保持） |

同时重跑 v1-stress 全套回归（A0/A-charset/B-structures/C-mixed/text-decoupling/cambria-smoke），
无新增错误或缺字（`b4-amsmath.tex` 含 align/gather 的后备字符组合场景 0 错误 0 缺字）。少数几个
`errors>0` 的文件（`a0-body.tex` 独立 `\input` 片段不可单独编译、`probe-fallback-syntax.tex` 不
经过 `xenomath.sty` 的独立探针脚本、相对路径依赖编译目录）与本次改动无关，逐一核实为预置行为。

**代价**：无新增已知限制——inline/display/align/gather 现在统一通过同一入口修复。

### 踩坑：跳读扫描器无法识别 `\csname` 间接构造的 `\if` 型条件

实现尺寸修复时，最初用动态 `\newif`（`\csname ifpn@italic<N>\endcsname`）逐族记录斜体策略，
`v0`（`\ifpn@runtime` 为 false）路径炸掉——`\pn@refreshdegree` 里 `\csname ifpn@italic#1\endcsname
\itshape\fi` 这行的裸 `\fi`，跳读扫描器认不出前面 `\csname...\endcsname` 间接构造的是一个 `\if`
型条件，把这个裸 `\fi` 误判成提前结束外层 `\ifpn@runtime` 的 `\fi`，v0 分支被提前终止、后续内容当
正文执行。与已知坑"`\newif` 定义在跳读分支内"同宗同源，但这次是**引用**（不是定义）触发的新变种。
**修复**：改用 `\edef` 存字符串 "1"/"0"，判断时用 `\ifnum`（TeX 原语，跳读机制原生完整识别，
不会误判）。详见 known_pits.md。

### style 切换与 boldmath

- display/inline/`\tfrac`/`\dfrac` 强制 style：后备字符正确关联 script/scriptscript 档，视觉正常；

### `\boldmath`/`\mathversion{bold}`：曾修复，后判定方向错误并撤销（2026-07-12）

**原状态**：族只在 normal math version 建（`\global\textfont<fam>=\font` 裸赋值，不经过 NFSS
`\DeclareSymbolFont`/`\SetSymbolFont` 正式登记），bold version 下既不报错也不加粗，静默保持
normal 粗细。

**曾实施的修复**：包装 `\mathversion`（`\boldmath`/`\unboldmath` 的底层入口），版本真正改变
时对已注册族重新选族并追加 `\bfseries`，复用尺寸修复已有的丢弃盒机制与 `\ifpn@cmfrefreshing`
递归 guard，不新增族号，不走 NFSS 正式登记路径（避免重踩"数学族号被 `\mathcal` 动态分配覆盖"
那个坑）。技术上完全跑通：PyMuPDF 测量 7 处场景（`\boldmath`/`\unboldmath`/`{\Large\boldmath}`
display/`\mathversion{bold}` 内 align 等）全部精确匹配预期，过程中还修复了一个隐蔽的作用域
bug（标记 bold 状态的布尔值必须 `\global` 赋值，否则带花括号分组的写法会被 TeX 悄悄还原）。

**为什么撤销**：用户追问"`\boldmath` 的预期效果到底是什么"，促使做了一次关键的对照实测——
`\boldmath`/`\mathversion{bold}` 对**原生**数学字符（如 α）在本包两种字体配置（cm 用 Latin
Modern Math、cambria 用 Cambria Math）下**完全不生效**，编译报 `Font shape .../b/n undefined`
警告，实测确认字体名从头到尾都是 Regular，没有变化。这不是配置疏漏，是 unicode-math 生态的
普遍现状：`\boldmath` 依赖的是经典 LaTeX 时代"每个数学符号族配一套完整 bold 伴随字体"这个
前提（Computer Modern 数学字体确实这样配），现代 OpenType 数学字体通常是单一字重文件，格式
本身不要求配 bold 变体，所以 `\boldmath` 在 unicode-math 项目里十有八九是"开了跟没开一样"。
真正会响应、原生内容也在用的是 `\mathbf{}`/`\symbf{}`——通过 Unicode 数学字母表码位替换（把
字符换成预定义的"粗体版"码位，如 `\mathbf{\alpha}` → U+1D736，同一字体文件内就有这个字形），
根本不依赖字体粗细切换，这条机制和 `\mathrm{}` 同宗同源（数学字母表命令，不是版本切换）。

让后备字符单方面响应一个原生内容根本不响应的命令，只会制造"我们的字符会动、原生字符不动"这种
新的不一致，与"这个包应该尽量无感"的原则相悖——**撤销了 `\mathversion` 挂载本身**（`\pn@
refreshdegree` 内 `\ifpn@cmfbold\bfseries\fi` 分支、`\ifpn@cmfbold`/`\pn@original@
mathversion` 等全部移除），`\boldmath` 恢复到对本包无特殊行为的状态。

**保留的可复用基础设施**（`\addnotationfont` 的 `boldfont=`/`bolditalicfont=`/`fakebold=`/
`nofakebold` key + 注册期自动探测 + FakeBold 合成机制**未撤销**，继续保留）：

- **探测方法**：`\addnotationfont` 注册时，若用户未显式给 `boldfont=`/`bolditalicfont=`，
  用一个临时探针族查询 NFSS 是否已经登记了该族的 bold 形状（`\csname<encoding>/<family>/
  b/n\endcsname` 是否 `\ifx...\relax`）——这是 fontspec 在 `\newfontfamily` 定义期就已经
  确定的信息，比等到 `\bfseries` 真正选中时才知道更早、且完全静默（不触发选中、不产生警告）。
  **实测 9 个真实字体 100% 准确**：Gadugi/Ebrima/Noto Serif/cambria.ttc → 有真 Bold（DEF）；
  Segoe UI Symbol/Sans Serif Collection/Noto Sans Coptic/Cherokee/Vai/Linear A → 无（UNDEF）。
  - 曾尝试的更简单方案（fontspec 的 `AutoFakeBold` 声明式开关）**不可用**：实测它不是"没有
    真 Bold 才合成"，而是**不管有没有真 Bold 都强制合成**（Gadugi 明明有真 Bold，加
    `AutoFakeBold` 后反而被合成粗体覆盖、丢了真 Bold）——fontspec 没有现成的智能判断开关，
    必须自己查 NFSS 存在性。
  - 曾尝试的 Lua/luaotfload 层探测（`fonts.names.lookup_font_name`、
    `fonts.definers.read` 等）**不可靠**：`fonts.definers.read` 对 Gadugi 加不加
    `style=bold` 修饰符返回同一个文件名（Windows 系统字体常把粗体做成同一文件内的具名
    实例，这层 API 没识别 `style=` 修饰符，静默退化成查常规款）——最终改走 NFSS 宏层面
    查询才可靠。
- **合成**：没有真 Bold 时，自动给该族追加 `BoldFont={<字体名>},BoldFeatures={FakeBold=2},
  BoldItalicFont={<字体名>},BoldItalicFeatures={FakeBold=2}`（luaotfload 的 `embolden`
  raw feature，与 `FakeSlant` 同一类合成字体特性）。`fakebold=<amount>` 可手动指定强度
  （覆盖探测，强制合成）；`nofakebold` 可强制关闭合成，退回原有"警告 + 静默降级"行为。
- **保留理由**：这套字体实例目前没有接到任何数学侧自动触发命令上，是为未来 `\mathbf{}`/
  `\symbf{}` 支持预留的基础设施——届时会需要一个"粗体形状的族"作为重指目标，和 `\mathrm{}`
  需要的"正体形状的族"是同一类需求，值得一起解决。
- 撤销 `\mathversion` 挂载后重跑全套 v1-stress 回归，错误/缺字模式与此前完全一致，无新增问题。

## 数学字母表命令：`\mathrm`/`\mathit`/`\mathbf` 完整支持 + `\up{}` 退役（2026-07-13）

### 背景

D 域记录过三处"语义期待与实际结果不一致"：字号冻结（已修复）、`\boldmath`（已确认方向错误并
撤销）、数学字母表命令（`\mathrm{}` 等对后备字符不响应）。本节完成第三项，同时发现并顺手修复了
一个更广泛的 unicode-math 原生缺陷，并因此让 `\up{}` 失去存在理由而退役。

### 诊断：mlist 层面确实有可区分信号，但范围比预期窄

用独立诊断探针（`.dev/tests/v1-stress/c-mixed/probe-mathrm-diag.lua`/`.tex`，不加载
xenomath、纯观察 unicode-math 内核行为）逐类实测：

| 命令 | 对原生字符（含普通字母/数字/希腊字母/特殊符号）的路由 | 对后备字符是否有信号 |
|---|---|---|
| `\mathrm`/`\mathup` | 统一改 `fam` 指向"专属族"（实测即文档主文本字体） | ✓ 有（`mc.fam` 改变） |
| `\mathit` | 同上，指向另一个专属族 | ✓ 有，但该族恰好和默认斜体链等价，无需单独建族 |
| `\mathbf` | 同上，指向另一个专属族 | ✓ 有 |
| `\mathbfit` | 靠 Unicode 样式码位替换，**不换族** | ✗ 被动无信号——等同裸打 |
| `\symrm`/`\symit`/`\symbf`/`\symbfit`/`\symup` 全系列 | 全部靠 Unicode 样式码位替换，不换族 | ✗ 被动无信号——同上 |
| 运算符/大算符（`+`、`\int`、`\sum`） | **完全不受影响**，`fam` 不变 | 不适用（后备字符集不含此类） |

结论：可修的范围收窄到 `\mathrm`/`\mathup`（同一族，一并覆盖）/`\mathit`/`\mathbf` 四个
`\math...` 前缀命令；`\mathbfit` 与整个 `\sym...` 系列排除在外——这些命令的实现机制对后备
字符**被动**不留任何可探测痕迹（`math_char` 节点全字段与裸打完全一致，逐字段实测确认）。

**后续 consult 探路（2026-07-13，`.consult/tasks/completed/task-002-mathbfit-signal-detection`）
钉死了更精确的边界**：被动检测确实做不到，但**主动插桩可行**——在 unicode-math 建立样式作用域
的分组内用 LuaTeX attribute 机制打标记，标记会正确"渗透"到随后建立的 `math_char` 节点上（哪怕
分组本身在回调运行时已经结束），已实测两条路径均可行：①重定义 `\mathbfit`/`\symbfit` 公开命令
本身（风险：这些命令是无显式参数、靠 `\__um_group_end:n` 消费后续内容的特殊选择器，不是普通
`#1` 宏，直接重新包装已实测会破坏调用协议）；②不碰任何公开命令，改为向 unicode-math **内部**
样式切换 token list（`g__um_switchto_<style>_tl`）追加局部 attribute 赋值（风险：依赖私有 API，
经查 GitHub 提交历史，这个具体命名是 2018-07 一次重构的产物，维护者当时书面声明"内部实现、
不承诺第三方稳定性"——是有历史先例的真实风险，不是纯理论假设，但该重构后至今约 6 年未再变过）。
两条路径都不是崩溃级问题的修复（当前是优雅降级，不是缺陷），是否值得为此引入 unicode-math
私有 API 耦合，本次咨询任务未做決定，留待后续单独评估。

### 实现

**族号运行时探测**（不能硬编码——`\mathrm` 路由到的"专属族"是 unicode-math 动态分配的，
实测同一份 `.sty` 在不同上下文里分配到的号码会变，5/6/7 都出现过；与 Phase 1 踩过的
"`\mathcal` 族号被动态分配覆盖"同一套教训）：一次性诊断回调处理三个丢弃公式
`$\mathrm{A}$`/`$\mathit{A}$`/`$\mathbf{A}$`（'A' 是原生字符，重指回调对它层0放行，两个
回调同时挂着互不干扰），从产生的 `math_char` 节点读出 `fam`，登记进 Lua，随后立即移除
诊断回调。

**踩坑（导言区时机）**：探针最初直接放在导言区（`\usepackage` 之后、`\begin{document}`
之前）跑，`\mathit`/`\mathbf` 会撞成同一个族号——实测确认 unicode-math 的数学字母表族
分配在导言区还没完全就绪。**修复**：探针推迟到 `\AtBeginDocument{}` 内执行，`\begin{document}`
触发的字体/数学初始化收尾完成后，三个命令才会各自拿到正确、互不相同的族号。

**字体实例**：每个 `\addnotationfont` 注册的字体新建两组数学族——"正体族"（复用已有的未加斜
字体对象：italic 策略下 `t`/`s`/`ss` 本身未烘焙斜化，直接复用；fakeslant 策略下需要另建
`u`/`us`/`uss` 三档，此前只有文本档 `u` 供 `\up{}` 用）与"粗体族"（同上 + `\bfseries`，复用
Bold 自动探测 + FakeBold 合成基础设施）。两组新族接入现有 `\check@mathfonts` 尺寸刷新机制。
`\mathit` 不建新族，直接复用默认链（默认本就是斜体，语义天然吻合）。

**Lua 回调分流**（`xenomath-runtime.lua` 的 `fix()`）：原始 `mc.fam` 命中探测出的
`mathrm_fam` → 走正体链；命中 `mathbf_fam` → 走粗体链；其余（含 `mathit_fam`）→ 默认链。

### 顺手修复的原生 unicode-math 缺陷

用户观察到一个不一致："大众拉丁字母、小众后备字符（Cherokee 等）都能 `\mathrm` 变正体，
中等常见度的希腊字母却缺字"——追查发现这不是后备字符范畴的问题，是 **unicode-math 自己
的 `\mathrm{}` 有真实 bug**：

- 实测确认 `\mathrm{\alpha}`/`\mathrm{\Gamma}` 等在**纯 unicode-math（不加载本包）**下
  直接缺字（`Missing character`），不止希腊字母——`\hbar`/`\beth`/`\wp` 等数学符号同样中招
  （`.dev/tests/v1-stress/c-mixed/probe-mathrm-greek-native.tex`）。
- 根因：`\mathrm{}` 把 `fam` 统一改到"主文本字体"，但**不做码位替换**——小写希腊字母裸打
  已经是"数学斜体"样式码位（如 α 的 U+1D6FC），`\mathrm` 未做任何转换，主文本字体自然没有
  这个数学专属码位；大写希腊字母裸打本来就是正确的正体码位（Γ 用 U+0393），`\mathrm{}`
  却反而**把它换成了斜体样式码位**（U+1D6E4），越改越错。hbar/beth/wp 这类符号根本没有
  "样式变体"概念，`fam` 一改就找不到字形。
- 原生数学字体（`fam=0`）实测**同时收录**基础码位与样式码位（如 `fam0` 对 U+03B1 和
  U+1D6FC 都有字形），只是 `\mathrm{}` 没有利用这一点。

用户判定：这个包定位是"默认超集"，顺手补掉这个原生 bug 不算破坏性改动（不影响任何原生行为，
只是让一个原本会崩的场景变得能用）。**实现**（`xenomath-runtime.lua`，只在命中
`mathrm_fam`/`mathbf_fam` 且自身重指链未命中时触发，对后备字符是安全 no-op）：

1. **希腊字母正体修复**：一张实测验证的"样式码位→基础码位"映射表（24 大写 + 24 小写 +
   `\epsilon`/`\varepsilon`/`\phi`/`\varphi`/`\sigma`/`\varsigma`/`\pi`/`\varpi` 各自
   独立的变体字形，`.dev/tests/v1-stress/c-mixed/probe-greek-codepoints.tex`/
   `probe-greek-variants.tex` 逐一实测得到，未凭记忆硬编码——大小写在 Unicode 区块里的
   排布不完全连续，epsilon/phi/sigma/pi 的"变体"字形更是散落在区块尾部，必须逐个验证）。
   命中就换码位 + 转 `fam 0`，实现真正的正体渲染。`\mathbf` 场景同一张表只能让 Greek
   降级到"不崩溃、渲染成非粗体"（原生数学字体没有粗体 Greek 概念，如实记录，非缺陷）。
2. **通用符号兜底**：码位不变，直接查 `fam 0`——这类符号本来就不该被 `\mathrm`/`\mathbf`
   影响外观，回退到原生渲染就是正确行为，修复 hbar/beth/wp 一类问题，不局限于这三个例子。

### 验证

`.dev/tests/v1-stress/c-mixed/probe-greek-symbol-fix-verify.tex` + PyMuPDF 渲染人工核对：
8 个希腊字母（含全部 4 组变体）`\mathrm` 后视觉上明确变正体（对比默认斜体）；`\hbar`/
`\beth`/`\wp` 不再缺字；`\mathbf{\alpha}` 优雅降级为非粗体（预期内限制）、`\mathbf{\hbar}`
正确加粗。`probe-mathrm-family-fix.tex`/`probe-mathrm-size-align.tex`/
`probe-cambria-mathrm.tex` 验证后备字符（Cherokee）在 `\mathrm`/`\mathit`/`\mathbf` 下
族号分流正确、字号/`align` 环境正常联动、cm/cambria 两档均工作。全套 v1-stress 回归，
错误/缺字模式与既定基线一致，无新增问题。

### `\mathbfit`/`\sym...` 系列正式实施（2026-07-13）

用户在 consult 任务关闭后拍板实施方案二（内部 token list 插桩），接受其"依赖私有 API"的
真实风险，换取一次性覆盖 `\mathbfit` + 整个 `\sym...` 系列（`\math<style>` 是 `\sym<style>`
的纯别名，hook 共享的内部机制天然同时覆盖两族命令）。

**信号来源**：`xenomath.sty` 在 `\directlua{xenomath.enable()}` 之后，用 expl3
向 unicode-math 内部四个样式切换 token list 追加局部 attribute 赋值：

```latex
\ExplSyntaxOn
\cs_new_protected:Npn \pn@install_style_tags:
  {
    \tl_if_exist:cT {g__um_switchto_up_tl}
      { \exp_args:Nc \tl_gput_right:Nn {g__um_switchto_up_tl}
          {\tex_attribute:D \pn@styleattrid = 1 \scan_stop:} }
    ...（it=2 / bf=3 / bfit=4 同构）
  }
\ExplSyntaxOff
```

`\tl_if_exist:cT` 逐一存在性门禁：token list 不存在（早期/未来 unicode-math 版本改名）时
静默跳过，不硬报错——不满足门禁的直接后果只是这些命令对后备字符退回裸打（不劣于插桩前）。
attribute 局部赋值天然被 unicode-math 自己的样式 TeX group 限定作用域，出组失效，不需要
`\global`（这里的"状态隔离"靠 TeX group 天然完成，与 `\boldmath` 那次因遗漏 `\global` 导致
跨钩子状态串味是两类不同性质的问题，不能照搬教训）。

**字体链**：新建"粗斜体族"（`\pn@famBI<N>`），复用已有 `t`/`s`/`ss` 字体对象——fakeslant
策略下这批对象已经烘焙了斜化，只需叠加 `\bfseries`；italic 策略下额外叠加 `\itshape`。
与正体/粗体族（复用未斜化的 `u`/`us`/`uss` 或裸 `t`/`s`/`ss`）刻意不同：粗斜体族要的正是
"已经是斜的"那批对象。接入同一套 `\check@mathfonts` 尺寸刷新（`\pn@refreshoneBI`）。

**`fix()` 分流**（`xenomath-runtime.lua`）：`is_rm`/`is_bf` 的 fam 信号判断都落空
（即 chain 仍是默认链）时，才查 `node.get_attribute(mc, M.style_attr_id)`；命中 `STYLE_UP`/
`STYLE_BF`/`STYLE_BFIT` 分别路由到 `fams_upright`/`fams_bold`/新建的 `fams_bolditalic`；
`STYLE_IT`（`\symit`）或无标记留在默认链——`\symit` 语义正好是斜体，默认链本就是斜体，直接
复用不需要单独建族；无标记就是裸打，行为不变。两套信号（fam 与 attribute）由分支结构保证
不会同时命中同一节点。

**验证**（`.dev/unit-tests/v1-stress/c-mixed/c3-mathbfit-sym.tex`，debug 开启）：Cherokee 后备
字符下 `\mathbfit`/`\symbfit` 正确重指到粗斜体族（同一族号，验证别名关系）；`\symbf` 重指到
粗体族；`\symup`/`\symrm` 重指到正体族（同一族号，验证 `\symrm` 是 `\symup` 别名）；`\symit`
重指到默认链（无 attribute 标记，符合设计）；原生字符（`\mathbfit{A}`、`\symbfit{\alpha}`）
**零重指日志**——插桩没有干扰 unicode-math 自己能正确处理的内容；同公式内插桩字符与裸字符
相邻（`\mathbfit{Ꭲ}+Ꭲ`）不泄漏，裸字符走默认链、插桩字符走粗斜体族，各自独立。全套 v1-stress
回归重跑，错误/缺字模式与既定基线一致，无新增问题。

**踩坑**：实现过程中一行收尾写成 `...{\scriptscriptfont}%}`（`}` 被 `%` 注释吞掉，宏定义
未闭合），TeX 报错位置具有强烈误导性（指向几十行之后另一个宏的定义行）；排查与教训记录见
`known_pits.md`。

**遗留**：本轮只验证了默认（cm）配置；cambria 配置下的粗斜体族理论同构（同一套 `\pn@addnf`
逻辑），未单独跑 cambria 侧的 `\mathbfit`/`\sym...` 回归，留待 bundled/Overleaf 实测阶段
一并覆盖。

### `\up{}` 退役

`\mathrm{}` 现在已经能正确处理后备字符，`\up{}`（当初为"`\mathrm{}` 在公式里不好使"而设的
替代品）存在理由消失。且本包架构原则是"正文/prose 环境永远不管"（用户原话：否则会变成
"要不要做 `\textbf`/`\textit`" 的无底洞）——`\up{}` 服务的正好是正文场景，与这条原则本就
有点尴尬地共存。包尚未发布（`AGENTS.md`："未 push，GitHub 远端未建"），无外部用户、无兼容
负担，干净退役：删除 `xenomath.sty` 的 `\up`/`\insup@render`/`\pn@registerup` 与
`xenomath-runtime.lua` 的 `M.upfonts`/`register_upfont`/`up_render`；`u`/`us`/`uss`
字体对象保留（现在服务 `\mathrm`/`\mathbf`）。有人执意要在正文借用本包能力，
`$\mathrm{xxx}$` 已经足够，不需要专门再维护一套工具。

受影响测试文件：`text-decoupling/with-load-up.tex`/`up-in-math.tex`（专测 `\up{}`，随之
退役）、`d-sizes/probe-fontsize3.tex`/`d1-sizes.tex`（专测 `\up{}` 尺寸跟随，`\mathrm{}`
现在走同一套机制、已验证，退役）、`c-mixed/probe-textbf-up.tex`（过渡探索产物，被正式
`\mathbf{}` 实现取代，退役）；`a-charset/a4-addnotationfont.tex`/`c-mixed/c1-text-mode.tex`
等改写为用 `\mathrm{}` 演示同等能力，测试意图不变。

## E 域：宏包共存/兼容矩阵（2026-07-13）

**目录**：`.dev/unit-tests/v1-stress/e-compat/`。测试规范原文三项：宏包共存矩阵、钩子共存、选项矩阵。

### 环境前置：本机 MiKTeX 缺失所需宏包 + AutoInstall 配置错误导致编译挂起

E 域清单要求的 9 个宏包（mathtools/siunitx/hyperref/cleveref/tikz/pgfplots/booktabs/caption/
microtype/physics，`array` 已随 `tools` 集随 base 安装）本机大半缺失，`miktex packages install`
补齐。过程中发现一个**与本包无关但会严重误导排查方向的环境坑**：MiKTeX 的 `[MPM]AutoInstall`
配置项被设为 `2`（"Ask me first"）——非交互环境下没有人可以回答这个提示，导致任何触发一次
kpse 文件缺失查找的操作（包括 `kpsewhich` 本身、`siunitx` 内部 `\file_if_exist:n` 对
`translations.sty` 的存在性探测）都会**无限期挂起**，且挂起前无任何错误信息，容易被误判为
"网络不可达"或"死循环"。修复：`initexmf --set-config-value='[MPM]AutoInstall=0'`（改为
"Never"，缺失文件直接判定不存在，不弹提示、不联网确认）。此坑已记入 `known_pits.md`。

### 宏包共存矩阵

| 测试 | 宏包 | 结果 |
|---|---|---|
| e1-mathtools | mathtools | ✓ 0/0，`\Aboxed`/`\coloneqq`/`drcases` 环境内后备字符正常重指 |
| e2-siunitx | siunitx | ✓ 0/0（排查+修复过程见下），`\num`/`\SI` 内后备字符正常重指 |
| e3-hyperref | hyperref | ✓ 0/0，`\ref`/`\href`/`equation` 标签正常，后备字符重指不受影响 |
| e4-cleveref | hyperref+cleveref | ✓ 0/0，`\cref` 正常 |
| e5-tikz-pgfplots | tikz+pgfplots | ✓ 0/0，`tikzpicture`/`axis` 内嵌公式含后备字符正常渲染 |
| e6-booktabs-array | booktabs+array | ✓ 0/0，表格线与列格式不受影响 |
| e7-caption | caption | ✓ 0/0，图注内公式正常 |
| e8-microtype | microtype | ✓ 0/0，字距微调与重指不冲突 |
| e9-physics | physics | ✓ 0/0，`\dv`/`\pdv`/`\braket` 内后备字符正常 |

**e2-siunitx 排查过程**：`\num{25.0}` 最初报 `\l__siunitx_number_exponent_mode_str` 未定义，
在**完全不加载 xenomath、不加载 ctex，仅 `\usepackage{siunitx}`** 的最小文档中同样复现，
确认与本包无关。逐步排除：① MiKTeX 包安装不完整——remove+reinstall 后复现依旧，排除；
② l3kernel 基础机制损坏——单独测试裸 `\str_new:N`/`\str_set:Nn` 完全正常，排除；③ 文件损坏——
在声明变量的那一行后立即插桩 `\cs_if_exist_p:N` 探针（用 `TEXINPUTS` 让本地插桩副本盖过
MiKTeX 安装路径验证探针确实生效），证实变量在声明处**确实存在**，但到 `\num` 实际使用处又
**变成未定义**——文件本身内容一致，排除随机损坏。**根因**：本机 `l3kernel`/`l3packages`/
`l3backend` 严重过期（编译日志显示 `L3 programming layer <2025-07-11>`），而 siunitx 装的是
`3.5.5`（`\ProvidesExplPackage` 标注 `2026-05-15`）——两者相差近 11 个月，siunitx 用到的
较新 l3kernel 内部机制在这个旧内核版本上行为不一致，导致变量声明和使用之间出现这种"存在又
不存在"的诡异错位。**修复**：`miktex packages update l3kernel l3packages l3backend`，更新后
`L3 programming layer` 跳到 `<2026-06-18>`，`e2-siunitx` 转绿，全套回归重跑（含全部 E 域
测试）零新增问题。**教训**：MiKTeX 的"包版本"和它依赖的"内核版本"是分开的两条更新线，装新
宏包不会自动带动内核升级，日常应定期整体 `update` 而不只是按需装单个缺失包，否则容易出现
这种"宏包本身没问题、装了也没用"的隐性版本错配。已记入 `known_pits.md`。

### 钩子共存（e10-hook-coexist）

向 `pre_mlist_to_hlist_filter` 额外注册一个独立诊断回调（只计数、不改动节点），与本包
`"xenomath"` 命名回调同时挂载。结果：两个回调均正确触发（诊断回调计数 4 次，对应
文档内实际的 4 个数学列表节点），`xenomath` 自己的重指日志同时正常输出——`luatexbase`
多注册机制工作正常，与本包及其余已加载模块（`luaotfload`/`luatexja` 等）不冲突。

### 选项矩阵（e11-e14）

| 组合 | 结果 |
|---|---|
| `[runtime]` | ✓ 正常工作 |
| `[cambria,runtime]` | ✓ 正常工作，cambria 主字体链首生效 |
| `[bundled,runtime]` | 2026-07-13 测试时按设计回落到 v0（组合尚未实现，符合当时的预期边界）；
  **2026-07-14 Phase 3 已正式实现该组合并验证通过**，见下文"Phase 3：`bundled+runtime` 组合
  实现"小节，`e13-opt-bundled-runtime.tex` 已改造为 `e13-bundled-runtime/` 子目录测试该组合
  真正工作，不再测回落行为 |
| 无选项（v0） | 见下方"意外发现" |

### 意外发现并修复：v0（无 runtime 选项）路径此前一直无法编译——真实 bug，已修复

无选项测试（e14）首次运行即报 `! Too many }'s.`，指向 `\check@mathfonts` 定义收尾行。追查发现
这**不是新回归**（用 `git show de9576e:...xenomath.sty` 提取本 session 开始前的版本单独
测试，同样复现），而是一个**此前被误判为"已知无关基线失败"的真实 bug**——`a0-b-v0.tex`/
`demo-cambria-v0.tex` 此前一直编译失败，过去被归档为"已知基线失败、与当前工作无关"，实际
根因是同一个 bug，从未被真正修过。

**根因**：`\newif\ifpn@cmfrefreshing` 被声明在 `\ifpn@runtime` 分支**内部**（该分支只在
`[runtime]` 选项开启时执行）。选项关闭时（v0 路径），TeX 不会执行分支内容，而是用
skip-scan（跳读）机制扫描到匹配的 `\else`/`\fi`——skip-scan 依赖识别"当前 token 的 meaning
是否为 \if 型原语"来配对嵌套层数，而 `\ifpn@cmfrefreshing` 在这条路径上**从未被真正
`\newif` 过**（其声明本身也在被跳读的区域内，尚未执行到），所以 skip-scan 无法识别它是一个
条件、不计入嵌套深度；导致它自己在后文配对的 `\else`/`\fi` 被 skip-scan 误判为提前结束了
外层 `\ifpn@runtime`，之后的文本被当作真实代码执行，最终在毫不相关的位置炸出"Too many
}'s"。这正是 `xenomath.sty` 第 129-130 行已有注释明确警告过的同一类坑（"`\newif` 必须在
`\ifpn@runtime` 之外"），但 `\ifpn@cmfrefreshing` 这一个声明当初漏加了。

**修复**：把 `\newif\ifpn@cmfrefreshing` 移到文件顶部、与 `\ifpn@fs@italic` 等其余 `\newif`
并列声明（在 `\ifpn@runtime` 分支之外），分支内只保留使用。

**验证**：`e14-opt-none`/`a0-b-v0`/`demo-cambria-v0` 三个此前失败的文件全部转绿；全套
v1-stress 回归重跑（a0/a-charset/b-structures/c-mixed/cambria-smoke/text-decoupling）零新增
问题。`probe-fallback-syntax` 依旧按预期失败（`path=` luaotfload 限制，独立于本包机制的
探针，非回归）。

## F 域：性能（2026-07-13）

**目录**：`.dev/unit-tests/v1-stress/f-perf/`。生成器 `gen-fperf-body.py`（固定随机种子，字符池取自
已验证的 A2/A3 域字符）产出两份共享正文（各 ~500 条公式）：`fperf-body-mixed.tex`（约半数公式
混入层2/3 后备字符）与 `fperf-body-layer0only.tex`（纯层0 原生字符，空跑对照）。三份外壳文档
`\input` 同一份正文，各编译 3 次取中值（`date +%s.%N` 计时，debug 关闭）：

| 文档 | 3 次耗时 | 中值 |
|---|---|---|
| f1-runtime-mixed（runtime，混合负载） | 7.501s / 8.118s / 7.698s | 7.698s |
| f2-v0-mixed（v0，同一份混合负载） | 6.005s / 6.160s / 6.062s | 6.062s |
| f3-runtime-layer0only（runtime，纯层0 空跑对照） | 6.939s / 7.349s / 7.402s | 7.349s |

**结果：未达标**。测试规范预期"runtime 相对 v0 劣化 < 10%（预期实际为持平或更快）"，实测
runtime 混合负载相对 v0 慢 **27.0%**（(7.698-6.062)/6.062）；更值得注意的是**纯层0 空跑
对照相对 v0 也慢 21.2%**——也就是说，绝大部分开销不是"重指后备字符"本身，而是 noad 回调
**逐字符调用 `fam_has` 探测**这个动作的固定成本（`fam_has` 本身走 `tex.getfontoffavour`/
字体表查询，比 v0 静态 charmap 的"编译期直接展开正确码位、运行期零额外查询"路径天然更贵）。
从"混合负载"减去"纯层0 空跑"（同为 runtime），真正花在"缺字→重指链搜索"这部分的边际成本
只有 0.349s，占比很小——**瓶颈是回调框架本身的逐字符探测开销，不是重指逻辑**。

**判定**：这是本次 E/F 压测最重要的负面发现，记为**待优化项**而非当场修复（性能优化涉及
架构取舍，不属于"顺手修"范畴，需要专门评估——例如缓存 `fam_has` 结果、跳过已知必然命中层0
的字符类别等）。500 公式属于人为构造的极端规模（真实文档很少一篇塞 500 条公式），实际项目
感知到的延迟大概率远小于此，但既然测出来了就如实记录，不淡化。

## G 域：Overleaf bundled 端到端本地模拟（2026-07-14）

**目录**：`.dev/unit-tests/v1-stress/g-overleaf-bundled-e2e/`。用户要求"按照标准 Overleaf
格式、参考 personal-cm-overleaf 例子和 Obsidian 物理符号笔记，写一个复杂文档做完整端到端
检测"，直接对应决策③"bundled/Overleaf 实测"这一长期悬而未决的收尾项。

**目录结构**：镜像 `standard-configs/personal-cm-overleaf/public/` 的真实发布结构，完全
自包含、不依赖 TEXMF 根——`xenomath.sty`（从 `tex/latex/xenomath/` 复制）+
`notation/charmap.tex`（从 `xenomath-charmap.tex` 复制）+ `notation/fonts/`（Coptic/
Cherokee/Vai/Linear A 四个 Noto 字体复制）+ `main.tex`。`\usepackage[bundled]{xenomath}`
**不带** `[runtime]`——当前 `\ifpn@runtime`+`\ifpn@bundled` 组合会警告回落到本模式（bundled
+runtime 尚未支持，见文件头 38-41 行），这正是 Overleaf 用户**今天实际会拿到的路径**，端到端
验收就该测这条真实路径，不是待实现的组合。

**文档内容**：取材于 Obsidian「物理符号」约定笔记，覆盖笔记里几乎每一类记号——拉丁字母三档
字体（mathit/mathcal/mathscr）、固定正体记号（d/e/i）、希腊字母正体大写/斜体小写/变体/备用
希腊字母、五种本包核心验收的后备书写体系（西里尔/切罗基/Vai/线形文字A/Coptic）、概率论衬线
粗体（`\mathbf{E}`/`Var`/`P` 等 + `\mathbfit{p}`）、代数结构全系列（`\symsf`/`\symsfit`/
`\symbfsfit`/`\symbffrak`/`\symbfscr`/`\symbfcal`/`\mathbb`）、粗无衬线正体常数下标、六种
修饰符（撇号/上方圈/上方帽/上方点/复数与复共轭/左上左下角 `#` 跑动指标与爱因斯坦求和）、
张量抽象指标记号（上下线协变逆变、缩并、Christoffel 记号）、Mathematica 风格函数记号、
拉格朗日方程与场方程等复杂公式、七种括号约定、双括号单位提取、多语言混排。比
`personal-cm-overleaf/public/main.tex`（本文档的结构参照对象，同时也是本包的下游消费方
示例）覆盖面更广，补上了那份文档没有的张量抽象指标记号、跑动指标、全部修饰符、函数记号、
括号约定等条目。

**结果**：两遍编译（`\ref` 交叉引用需要）均 `exit=0`，**零 `Missing character`、零
`Undefined control sequence`、零 `LaTeX Warning`**（唯一残留的良性提示是 ctex 相关的
`Font shape ... FangSong(0)/bx/n undefined` 和一处双括号长英文短语导致的 `Overfull \hbox`，
均为已知的 CJK/排版层面提示、与本包机制无关，不是回归）。PyMuPDF 渲染全部 4 页人工核对：
五种后备书写体系在数学模式（斜体/假斜）与正文模式（正体）下均正确区分渲染，非缺字方框；
`\spchar{}` 独立正体路径验证通过（场方程内混入 IPA 字符 U+028C 正确渲染，与差异记录 #2
描述的"裸输入该字符预期缺字"两种路径都符合各自预期，未混淆）；字体资源确认从项目本地
`./notation/fonts/` 加载（非 TEXMF 或系统字体），证实自包含结构本身可行。

**结论**：这次本地模拟**充分验证了 bundled 自包含目录结构的核心技术不确定性**——
`kpse.find_file`/`\newfontfamily`+`Path=` 对项目内相对路径文件的解析、`notation/
charmap.tex` 的 `\input` 加载、字体不依赖 TEXMF 注册均按预期工作，此前"待验证"的主要技术
风险已经排除。

### 真正 Overleaf 云端编译验证（2026-07-14 补测，决策③最终收口）

本地模拟通过后，用户要求真正上传 Overleaf 验证。流程：`.dev/unit-tests/v1-stress/
g-overleaf-bundled-e2e/` 用 `git subtree push --prefix=... <remote> main` 直接从本仓库
拆分推送到 Overleaf 项目（Overleaf 项目根目录要求 `main.tex` 在顶层，故用 subtree 而非
整仓库推送；`.dev/unit-tests/v1-stress/g-overleaf-bundled-e2e/` 作为唯一真相源，Overleaf
项目只是它的同步镜像，以后内容更新可重复用同一条 subtree push 命令重新同步）。Overleaf 侧
认证走 Git Credential Manager（Windows）存储的账号级 Git token，非项目专属；host 层面
一次配置、所有 Overleaf 项目通用。

**结果**：Overleaf 云端 LuaLaTeX 编译成功（用户确认，编译耗时偏慢但可接受），PDF 渲染正常。
**决策③（bundled/Overleaf 实测）技术风险与环境风险均已排除，彻底收口**——不再有"本地模拟
≠ 真实 Overleaf"这层残留不确定性。

### Phase 3：`bundled+runtime` 组合实现（2026-07-14）

Phase 2 收口后进入 Phase 3（消费配置迁移 + v0 退役），动手前发现一个真实缺口：`bundled+
runtime` 组合此前从未实现——`.sty` 36-42 行显式禁用该组合（报警告、强制回落 v0）。A-F 域
测的是 `cm+runtime`/`cambria+runtime`，G 域测的是 `bundled`(v0，不带 runtime)，两者从未
交叉验证过；而消费方 `personal-cm-overleaf` 的两个 worktree 恰好都用 `bundled`，若不补齐
这个组合就直接退役 v0，这两个消费配置会失效。

**实现**：删除 36-42 行禁用块；runtime 引擎默认字体链（cm 风格分支）内加 `\ifpn@bundled`
分支，四个罕见文字字体改走 `\addnotationfont{...}[path=./notation/fonts/]`（相对路径，
镜像非 runtime bundled 分支已有的 `Path=./notation/fonts/` 模式，但改用 `\addnotationfont`
的 `path=` 通道而非裸 `\newfontfamily`）；第 2 层回退 `Noto Serif` 保持无条件系统字体名
加载（`notation/fonts/` 目录本就没有它的 bundled 版本，非 runtime 分支同理）。

**验证**：`e13-opt-bundled-runtime.tex` 改造为 `e13-bundled-runtime/` 子目录（新增
`notation/fonts/` 复制自 `g-overleaf-bundled-e2e/notation/fonts/` 的同 4 个 Noto ttf），
`main.tex` 用 `[bundled,runtime]`，四种罕见文字（Coptic Ϣ / Cherokee Ꭲ / Vai ꗓ / 线形
文字A 𐘀）各一字符走数学模式（命中 runtime noad 回调核心路径）。`cd` 进目录内编译（相对
路径 `Path=./notation/fonts/` 依赖 cwd，这是本包第一次让 bundled+runtime 的路径解析真正
被检验，而非套用已验证过的绝对路径场景）。

结果：`exit=0`，0 个 `Missing character`/`Undefined control sequence`；编译日志字体清单
明确列出 `<./notation/fonts/NotoSansLinearA-Regular.ttf>` 等四个文件的相对路径（证实确实
从项目本地目录加载，非 TEXMF/系统字体误命中）；`xenomath` 调试日志显示四个字符均从
`fam 1`（默认数学族）正确重指到各自新注册的 bundled 字体族；PyMuPDF 渲染核对四个字符均
显示为正确的罕见文字字形，非缺字方框。

**踩坑（测试设计失误，非包 bug）**：初版测试还加了一段 `\spchar{}` 正文模式对照，编译时
四个字符全部报 `Missing character` 并最终在 PDF 字体嵌入阶段报 `there are no glyphs in
the subset` 致命错误。排查发现这是测试用例本身的设计错误——`\spchar{}` 定义就是
`\text{\nsfont #1}`（`.sty` 121 行），`\nsfont`=Noto Serif，本就不含这四种罕见文字的字形；
架构上"正文/prose 环境永远不管"（文件头范围声明），`\spchar` 从未打算覆盖罕见文字，只服务
CJK/一般符号正文。删除该对照段落后编译干净，不是需要修的 bug。

### 真正 Overleaf 云端验证：新建精简项目 g2，后按用户要求改为原地升级 G 域本体（2026-07-14）

`bundled+runtime` 本地验证通过后，先建了一个精简自包含目录
`.dev/unit-tests/v1-stress/g2-overleaf-bundled-runtime/`（只含 Coptic/Cherokee/Vai 三种
文字，用户明确表示今后不再使用线形文字）推到一个新建的 Overleaf 项目，验证云端编译成功；
过程中顺带排查了一个从未验证过的机制点——runtime 引擎加载 `xenomath-runtime.lua` 走
`kpse.find_file`（不是 v0 charmap 用的原生 `\input{}`），此前所有本地测试都是靠 TEXMF 根
注册命中这条查找，从未在纯自包含（无 TEXMF）场景下测过，而这正是 Overleaf 的真实环境；
在本地 `.lua` 副本开头插入临时 `print` 探针，确认编译日志里探针确实打印出来，证明
`kpse.find_file` 在自包含目录下优先命中本地副本而非 TEXMF 路径，机制成立。

用户随后明确表示：不要精简版 g2，要**直接原地升级 G 域本体**
（`g-overleaf-bundled-e2e/`）——用同一个已经存在、此前决策③收口用的 Overleaf 项目，而不是
另建一个。删除了 g2 目录与对应 git remote（Overleaf 云端那个 g2 项目本身仍然存在，需要
用户自己去网页端删除，这是浏览器操作，本 agent 无法代劳）。

**G 域本体升级内容**：`xenomath.sty` 同步为最新（含 bundled+runtime 支持）、新增
`xenomath-runtime.lua`、删除不再需要的 v0 `notation/charmap.tex`；`main.tex` 切到
`\usepackage[bundled,runtime]{xenomath}`。

这次升级暴露了一个文档层面（非代码层面）必须处理的真实差异：原文档大量"正文对照"裸文本
演示（备用希腊字母/切罗基文/Vai/Coptic 的正文侧展示）在 v0 下能渲染，是因为 v0 charmap
正文/公式两侧都自动处理；runtime 架构决策"正文/prose 环境永远不管"，这些裸文本在 runtime
下会直接缺字。删除了这些正文对照段落（保留公式侧演示），线形文字A 整个段落也一并删除（字体
文件仍保留在 `notation/fonts/`，因为包默认链无条件加载全部四个罕见字体，缺文件会直接报
`fontspec` 找不到字体的错误——这与"不在可见文本里出现线形文字A 字符"是两回事）。IPA
段落原本写"v0 正文侧同样自动处理"，这个论断本身是 v0 专属的，重写为如实描述需要实测而非
照搬 v0 结论的表述。

**修改中发现一处遗漏**：`\section{混排}` 小节里"日本語, Русский"这行的西里尔字母是**裸
文本**（未加 `\spchar{}`），v0 下靠自动正文覆盖蒙混过关；这行紧跟着的下一行
"好的，素早い茶色のРусский ʌ" 反而早就正确地用了 `\spchar{}` 包裹——说明原文档这处本身
就有体例不一致（一个用了 `\spchar`、一个没用，只是 v0 architecure 下两种写法碰巧都能
渲染，掩盖了这个不一致）。补上 `\spchar{Русский}` 使前后一致。

**结果**：两遍编译（`\ref` 交叉引用需要）均 `exit=0`，0 个 `Missing character`、0 个
`Undefined control sequence`；PyMuPDF 渲染四页全部人工核对通过，公式侧五种/四种书写体系
（西里尔/切罗基/Vai/Coptic + 备用希腊字母）与全部其余记号（代数结构/常数/修饰符/张量抽象
指标/函数记号/括号约定）均正确渲染；`拉丁扩展/IPA` 段落的 `$ꞙ$` 在 runtime 下同样正确
渲染（与 v0 结果一致，但机制不同：runtime 覆盖驱动不预设扫描区段，靠层2 Noto Serif 实际
持有该字形）。推送时原 G 域 Overleaf 项目被用户不慎删除，改推到新建的替代项目（同一份
本地内容，`git subtree push` + 合并 Overleaf 自带初始提交后推送）。**云端 LuaLaTeX 编译
成功**（用户确认）。G 域验收资产就此从 `bundled`(v0) 完整升级为 `bundled+runtime`，本地
与云端均验证通过。

## 包范围重新定义：本包只管公式，面向开源发布（2026-07-14）

### 起因

用户明确界定即将开源发布的包的范围："这个包只管公式，非公式的正文环境，严格来说，本包
不起任何作用"。审视 `.sty` 发现实际做的事远超"罕见字符数学模式回退"：还设置了主字体、
数学字体、CJK 支持（`ctex`）、正文工具 `\spchar`——这些是"个人一站式环境配置"的思路，
不是"开源通用记号库"该有的边界。这个界定也给了 v0 退役一个比"功能被 runtime 取代"更
根本的理由：v0 核心机制 `\newunicodechar` 在字符输入层面做替换，天然不区分数学/正文，
结构上就不可能满足"只管公式"，因此本轮把 v0 退役与 Phase 3（消费配置迁移）合并一次做完。

### 设计决策（讨论逐条敲定）

- **彻底移出包外**：`\setmainfont`/`\setsansfont`/`\setmonofont`/`ctex`/`\spchar`/
  `\nsfont`，全部变成消费文档自己的责任。
- **移出包外**：主数学字体选择（`\setmathfont{...}`）——用户自己配好，本包纯粹叠加
  "这个字体没有的字符怎么办"这一层。
- **保留、默认开、可覆盖**：`\setmathfont[range=\mathscr]{STIX}`（填 unicode-math 对
  `\mathscr` 默认覆盖不全的坑）、`\DeclareMathAlphabet{\mathcal}{OMS}{cmsy}{m}{n}`
  （经典 Computer Modern 花体）。新增 `nomathscr`/`nomathcal` 选项可关闭。用户在
  `\usepackage{xenomath}` 之后重新声明会自然覆盖（后声明的赢）。
  - 曾评估 STIX 在 TeX Live 里的可用性：`stix2-otf` 属 `collection-fontsextra`，不在
    `scheme-small`/`scheme-medium` 默认范围，需要用户 `tlmgr install`；但 fontspec
    缺字时报错清晰可操作（`Package fontspec Error: The font "..." cannot be found`），
    不会静默失败，判定可接受。
  - 曾评估用更普遍存在的 `rsfs`（经典花体）替代 STIX 做 `\mathscr`：实测
    `\DeclareMathAlphabet{\mathscr}{OMS}{rsfs}{m}{n}` 直接报 `Command \mathscr
    already defined`——unicode-math 自己已把 `\mathscr` 声明成内部数学字母表命令（跟
    `\mathcal` 不是一回事），要接进去得用风险未知的 `\renewcommand\mathscr{...}`
    整体重定义，放弃，维持 STIX。
- **保留不变**：digamma/varkappa 通过 `\DeclareSymbolFont{AMSAMSb}{U}{msb}{m}{n}` 的
  修复——用的是普适的 AMS 符号字体，不是个人字体偏好。
- **`bundled` 选项保留**（含义不变）：控制罕见字体从项目本地 `./notation/fonts/` 还是
  系统/TEXMF 字体名加载。
- **`cm`/`cambria` 选项删除**：包不再决定主字体，"cambria 风格"概念本身失去存在基础；
  罕见字体后备链只保留一套跨平台 Noto 默认，原 cambria 分支的 Windows 系统字体后备
  （Segoe UI Symbol/Gadugi/Ebrima/Sans Serif Collection）预设去掉，想要这种风格自己
  `\addnotationfont` 注册即可。
- **`runtime` 选项/`\ifpn@runtime` 折叠**：包尚未发布、无外部用户、无兼容负担，runtime
  引擎代码变无条件生效，v0 分支（`\input{notation/charmap}`/`\input{xenomath-
  charmap}`）整体删除。

### `xenomath.sty` 改动

删除 `\ifpn@cambria`/`\ifpn@runtime` 判断本身及其 `\newif`；删除 `ctex`/`graphicx`/
`newunicodechar` 依赖（后两者排查确认文件其余部分无引用，`graphicx` 从未被用过，
`newunicodechar` 只服务已删除的 v0 charmap）；`\mathscr`/`\mathcal` 默认从"仅 cm 分支"
改为无条件生效，各包一层 `nomathscr`/`nomathcal` 判断。保留不动：digamma/varkappa 补丁、
整套四层回退引擎（`\addnotationfont`、`\pn@*` 系列、族号分配、尺寸跟随刷新）、`bundled`
字体路径分支、`xenomath-runtime.lua`（Explore 确认零处引用任何本轮要删的东西）。

### `\spchar` 彻底退役（不只是移出包，整个概念作废）

正常文字（西里尔等）交给消费文档自己的字体/语言设置；本包专属罕见文字（切罗基文/Vai/
线形文字A/Coptic）在正文里保持裸字符、缺字即为预期边界——这正是"本包+`\mathrm` 能在
公式里做到，纯正文做不到"的对比点。

西里尔文字的具体方案讨论了两轮：第一轮用 `luaotfload.add_fallback` 给主字体挂文本侧
后备（跟本包机制无关，纯粹是主字体自己的正常设置），验证通过；用户追问"这是不是正常俄语
用户的做法"，讨论后确认**不是**——`add_fallback` 是"按字形自动补"的兜底技巧，不是俄语
排版的正规工具，正规工具是 `babel`/`polyglossia`。改用 polyglossia
（`\setotherlanguage{russian}` + `\newfontfamily\russianfont` + `\textrussian{}`），
实测确认 polyglossia 要求显式包裹（裸打不生效，只有 `\textrussian{}` 包裹的文字才切
字体），涉及的文件（两份共享 test helper、`g-overleaf-bundled-e2e`、三个消费配置、两个
examples）全部改为 `\textrussian{}` 包裹，回归测试确认无新增缺字。

用户随后追问"babel 能不能做到像 CJK 那样零包裹"——澄清 babel 与 polyglossia 是同一类
"显式语言区域"设计，做不到；真正"零包裹、按码位自动切换"的方案其实是最初的
`add_fallback`，只是没有连字符/引号这些语言排版规则。这类"像 Markdown 一样打什么有
什么"的无感回退，用户决定作为**未来独立的正文 fallback 包**（不属于 xenomath 范围）
另行实现，本轮维持 polyglossia 现状，不改。

### 消费配置与测试套件迁移

四个真实消费配置（`personal-cm-local`/`personal-cambria-local`/`personal-cm-overleaf`
两个 worktree）全部补齐自己的字体/CJK/polyglossia 设置；两个 Overleaf worktree 的
vendored `xenomath.sty` 已同步、新增 `xenomath-runtime.lua`、删除
`notation/charmap.tex`。新增共享测试 helper（`.dev/unit-tests/v1-stress/_common/
test-preamble{,-cambria}.tex`），A-G 全部现存测试文件迁移为 `\input` 引入 helper 后
重新编译验证。`g-overleaf-bundled-e2e`、`examples/demo-{cm,cambria}.tex` 同步升级。

四个 v0 专属对比测试文件（`a0-b-v0.tex`/`demo-cambria-v0.tex`/`f2-v0-mixed.tex`/
`e14-opt-none.tex`）保持原样冻结，不做修复——它们的存在意义（对比 v0）已经不成立，
现在会因缺字体设置干净报错（`No main maths font has been set up yet`），符合预期。
`a6-newscript-linearb-byname.tex` 是已知基线失败（Linear B 系统字体已被用户卸载），
非本轮引入。

### `README.md`/`LICENSE`/`knowledgebase.md` 同步重写

`README.md` 全文重写反映新范围（不再提供字体/CJK/正文工具，只讲数学模式四层回退 +
`bundled`/`nomathscr`/`nomathcal` 三个选项）；`LICENSE` 的"本作品包含"清单去掉已退役
的 v0 文件、加入 `xenomath-runtime.lua`；`knowledgebase.md` 仓库结构说明同步更新，
新增 `.dev/deprecated/` 条目说明退役原因。

### 意外发现：ctex 拦截 CJK 与数学字母表命令的时机错位

排查"公式里直接打中文需不需要指定字体、会不会被自动伪斜体"时，实测发现：不加载 ctex
时中文和线形文字A 是同一种待遇（都会被本包引擎当成普通 `math_char` 处理，日志显示
`xenomath: fam 0 lacks U+597D` → `!! no fallback family has U+597D`）；但加载
ctex 后，中文完全不经过本包引擎（零重指日志），也不响应 `\mathit{}`/`\mathbf{}`
（三种写法渲染结果一模一样，对照拉丁字母组确认命令本身工作正常）。根因：ctex 在
catcode 层面把 CJK 字符做成"活动字符"，在数学列表构建阶段之前就整体拦截转到自己的
字形插入机制，这个拦截跟 unicode-math 的分类表无关，是两套独立机制——不是本包的缺陷，
是 ctex 与本包（依附于 unicode-math 之上）设计目标不同（排版换行 vs 数学语义样式）
导致的天然不兼容，用户确认"这不是我们应该管的"。已记入 `known_pits.md`。

## 待完成域

- [x] E 域（宏包共存矩阵/钩子共存/选项矩阵）——**已完成**（2026-07-13），9/9 宏包共存通过
  （siunitx 一项排查出是本机 l3kernel 严重过期导致，`update` 后转绿，非本包缺陷）、钩子
  共存通过、选项矩阵通过（bundled 组合的预期边界失败除外）；意外发现并修复了 v0（无选项）
  路径此前一直存在的真实 bug（`\newif` 作用域坑）。
- [x] F 域（性能）——**已完成**（2026-07-13），**发现未达标项**：runtime 相对 v0 有
  21%-27% 的编译耗时劣化（详见上文），记为待优化项。
- [x] `path=` 文本侧 luaotfload 限制根因排查——**用户确认排除，不再追查**（2026-07-13）。
  该 bug 所在的"自动接管正文字体"整条代码路径已在 2026-07-12 架构决策中整体移除，本包
  不再触发，根因排查纯属"存档以防万一重新引入类似机制"性质，无实际功能影响，优先级判定
  为不值得投入。复现文件 `probe-fallback-syntax.tex` 保留存档，详见本文件"Bug #1"节。
- [x] 新文字完整验收——**已完成**（2026-07-13），线形文字B（本包从未支持过的全新文字），
  `path=` 与按名两条 `\addnotationfont` 加载通道均验证通过，详见上文"补测完成：线形文字B
  完整验收"小节。
- [x] 数学字母表命令（`\mathrm{}`/`\mathup{}`/`\mathit{}`/`\mathbf{}`）内后备字符正体/
  加粗——**已修复**（2026-07-13），顺手修复了 unicode-math 原生 `\mathrm{}` 对希腊字母/
  部分数学符号的缺字 bug。
- [x] `\mathbfit`/整个 `\sym...` 系列后备字符支持——**已实施**（2026-07-13，见上文
  "`\mathbfit`/`\sym...` 系列正式实施"），LuaTeX attribute 插桩 unicode-math 内部
  `g__um_switchto_<style>_tl`（私有 API，带存在性门禁）+ 新建粗斜体族。
- [x] `\textfont` 尺寸冻结修复——**inline（`$...$`）场景已修复**（2026-07-12）
- [x] `\textfont` 尺寸跟随扩展到 display math（`\[...\]`/`equation`/align/gather 等）——**已修复**
  （2026-07-12，挂 `\check@mathfonts` + 丢弃盒 + 尺寸缓存，方案来自 Codex consult 探路，详见本节
  上方"display/align 残留限制：已修复"）
- [x] bundled/Overleaf 实测（决策③）——**已彻底收口**（2026-07-14，G 域，详见上文）：
  本地模拟排除核心技术风险，真正 Overleaf 云端编译（`git subtree push` 同步）确认成功，
  技术与环境两层不确定性均已消除
- [x] Phase 3：`bundled+runtime` 组合实现——**已完成**（2026-07-14，详见上文"Phase 3：
  `bundled+runtime` 组合实现"小节），此前从未实现、显式禁用的组合现已支持并本地验证通过，
  为四配置迁移 + v0 退役扫清了 `personal-cm-overleaf` 两个 worktree 的技术障碍
- [x] Phase 3：包范围重新定义（只管公式）+ 四配置迁移 + v0 彻底退役——**已完成**
  （2026-07-14，详见上文"包范围重新定义"小节），`.sty` 只剩数学模式罕见字符回退引擎，
  四个真实消费配置与 A-G 全套测试套件均已迁移并重新验证通过，`xenomath-charmap.tex`/
  `gen-charmap.py` 移入 `.dev/deprecated/`
