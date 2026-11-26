# sans 四件套对照表（2026-11-03 起）

`\mathsf` / `\mathsfit` / `\mathbfsf` / `\mathbfsfit` 的测试。按"模式 → 字体配置"分两层，两边对称：

- `sym/`：轮换**公式字体**，正文字体固定；`bodyfont-change` 换正文字体，证明 sym 不受影响。
- `text/`：轮换**正文 sans 字体**，公式字体固定（LM Math）；`mathfont-change` 换公式字体，证明 text 不受影响。

每份文档是一套配置，格式照原 `mathit-modes/mathit-sym-text.tex`（已并入 `../serif/text/arial`）：(1) 候选字体原始字形表 (2) 结果表
(3) 图例 (4) 结论。结果表统一测 `a A 1 α Ω Ж Ꭰ .`，四列 = 四个命令；每格的"级别 / 落点简称 / 码位"标注
同时就是自动检查项（`../_lib/cellcheck.tex`），编译时只拿这一格的字形去比，期望值一律编译后实测回填。
公共部分在 `_sans-common.tex`（不能单独编译）。`selfcheck.py` 跑 `sans/sym`、`sans/text`。

| 文件 | 配置 | 主要看的补救情况 |
|---|---|---|
| `sym/lm` | LM Math（默认） | 表内 sans 搭档 LM Sans：有 Ω、没有 α / Ж；斜体数字由 LM Sans 真斜补 |
| `sym/pagella` | Pagella Math | 表内搭档 DejaVu Sans 覆盖广，α / Ω / Ж 在第 1 级补齐；借字缩 0.92 |
| `sym/cambria` | Cambria Math | 表外：后备 NewCM Sans 只给 Cambria Math 有的字补样式 |
| `sym/cambria-nobackup` | + `\setcompanion[fallback, target=sf]{None}` | 去掉后备，就地合成斜 |
| `sym/cambria-regsans` | + `\registerfont{Noto Sans Cherokee}` | 注册字体进 sans 链；裸打不用它 |
| `sym/iso-literal` | Cambria Math + `math-style=ISO`，再切 `sans-style=literal` | `\mathsf` / `\mathbfsf` 仍正 |
| `sym/range-sf` | LM Math + `\setmathfont[range={sfup,sfit,bfsfup,bfsfit}]{TeX Gyre Termes Math}` | 2026-11-10 批 3c：range 字体声明了 sans 字母表就以它一家为锚——拉丁 / 数字 / 粗 sans 希腊第 0 级在 Termes，没有 sans 码位的样子（α Ω、斜数字）由它的 sans 搭档 Heros 补（缩 0.92） |
| `sym/range-sfup-text` | LM Math + `range=sfup` 给正文 sans 字体 Fira Sans | 同上，X 是正文字体：`\mathsf{a}` 的**普通码位**回到第 0 级（以前被当缺字换成 LM Sans），希腊等用 X 自己的字面；只声明 sfup，其余三列仍以公式主字体为锚 |
| `sym/range-sf-textfaces` | LM Math + 四个 sans 字母表**各自**交给 Fira Sans 的对应字面（sfup → Regular、sfit → Italic、bfsfup → Bold、bfsfit → BoldItalic） | 2026-11-10 批 3c 第二轮：正文字体当 range 的常见写法。X 已斜 / 已粗就用它原样当那一档——全表没有一格带合成斜 / 合成粗（此前 sfit 给斜体字面时又合成一次斜、bfsfup 给粗体字面时又合成一次粗）；第 0 级认四种样式，前提是 X 的字面跟样式相符 |
| `sym/bodyfont-change` | LM Math + 正文 Cambria / Calibri | 跟 `sym/lm` 逐格相同 |
| `sym/range-script` | LM Math + `sfup/` / `sf/` / `sfit/` / `bfsfup/` 各交一个字体，注册 `Noto Sans Cherokee` | 2026-11-16 Phase 4c 批 2b：sans 单样式前缀与组前缀 `sf/`（= 四个样式一起写，本包在 `\__um_setmathfont:nn` 里拆成四个单样式前缀）生效——各前缀只管对应样式、只建那一套角色；同一样式后写的赢；前缀子集里只写码位时锚只管那些码位（`sfup/{"03B1}` 不再把 Ω 抢走）；X 缺字回退注册 sans 链；不带前缀的 range 不影响 `\mathsf` |
| `sym/native-range-script` | `native-style` + `range=sf/{"0400-"04FF}` Cambria | `sf/` 降成 `sfup/`（unicode-math 原生 sans 只有正体），log 里给一条警告、不报错；`\mathsf` 是 text 不吃 range，切 `mathsf=sym` 后命中；只有 `\symsfup` 命中降级后的前缀；裸 `range=sf` 同样降成整条的 `sfup` |
| `sym/range-script-order` | LM Math + `range={sf/{"0416},"0436}`、`sfit/` 与整条 `sfit`、`bfsfit/` 与整条 `bfsfit`、整条 `bfsfup` 与 `bfsfup/` 各一份 | 2026-11-17 第二轮：花括号多项里 `sf/` 后面那项仍是不带前缀项（只管衬线）；同一样式的「整条声明」与「只写码位的前缀」按族号比先后——后写的前缀赢（`\mathbfsf{В}` 以 Heros 为锚）、后写的整条赢（`\mathsfit{Г}` 以 Libertinus Math 为锚、`\mathbfsfit{α}` 第 0 级不换族） |
| `sym/range-sf-all` | LM Math + 裸 `range=sf` 交 Cambria | 裸 `sf` = 四个整条样式一起写（`sfup,sfit,bfsfup,bfsfit`），四个 sans 命令都以 Cambria 为锚；文首断言一条记录、四个样式类、没有带前缀项 |
| `sym/range-script-names` | LM Math + `range=sf/Greek` Cambria、`range=sf/latin` TeX Gyre Heros | 文字名与组前缀一起用（2026-11-17 Phase 4c 批 3）：先展开名字再拆 `sf/`，sans 四种命令的希腊都进 Cambria；`sf/latin` 只管小写拉丁；`\mathsf{Ж}` 不受影响（方案 A） |
| `text/range-script` | 四个 sans 命令 text + `range=sf/{"0400-"04FF}` Cambria | 正文路线不吃 range，与 `text/lmsans` 逐格一致；附表 `\sym...` 仍按四个样式命中 |
| `sym/native` | `native-style`，LM Math，`\mathsf` 切 sym | 上游给不了 sans 的格子照上游留在衬线；上游不认识的字母补 sans |
| `sym/native-literal` | `native-style` + `math-style=literal` | `sans-style=literal`：补回来的字母补 sans 正；直接输入的斜体字母照上游出 sans 斜 |
| `text/lmsans` | 默认 LM Sans | 第 1 级 = LM Sans 的数学搭档 LM Math（粗 sans 希腊码位） |
| `text/calibri` | Calibri | 表外后备；Calibri 没有的切罗基去兜底 |
| `text/dejavu` | DejaVu Sans | 表内搭档 TeX Gyre DejaVu Math（配对表里同家条目排在 Pagella Math 前，2026-11-03） |
| `text/heros` | TeX Gyre Heros | 反查 Termes Math（表里 `scale="0.92"`），借来的粗 sans / 粗斜 sans $ϰ$ $ϴ$ 放大 $1/0.92$ 跟 Heros 字号对齐（2026-11-15 批 4） |
| `text/heros-scaled` | TeX Gyre Heros（`Scale=0.95`） | 正文 sans 字体自身带 `Scale=0.95`，text 搭档 Termes Math 缩放 `0.95 / 0.92`（跟着 $Y$ 的实际字号走；2026-11-15 批 4 第二轮） |
| `text/iso` | LM Sans + `math-style=ISO` | 跟 `text/lmsans` 逐格相同 |
| `text/mixed-switches` | Calibri，四个开关一半 sym 一半 text，中途反过来 | 各列跟自己的开关走 |
| `text/mathfont-change` | Calibri + Cambria Math | 除标点外跟 `text/calibri` 逐格相同 |
| `text/native` | `native-style`，`\mathsf` 是上游默认的 text | 缺字按 sans 正文补救链补；衬线、sans 两链不互借 |

`native*` 文档另跟纯 unicode-math 逐格比（见 `../README.md`）。

## 旧 s1–s10 的去向（2026-11-03 迁移时逐项对照，48 项全有着落）

| 旧文件 | 旧检查项 | 新位置 |
|---|---|---|
| s1 sym Cambria（10） | `\mathsf` a / α / ж / 句点，`\mathsfit` 1 / Ꭰ，`\mathbfsf` α / ж，`\mathbfsfit` 1 / ж | `sym/cambria` 同名格（ж 改测大写 Ж，同属西里尔） |
| s2 去后备（3） | `\mathsfit` 1、`\mathbfsfit` 1 合成斜，`\mathsf` α | `sym/cambria-nobackup`（现在还核对合成斜标志） |
| s3 LM（4） | `\mathsf` Γ / α，`\mathsfit` 1，`\mathbfsfit` 1 | `sym/lm`（Γ 改测 Ω，同为 LM Sans 有的大写希腊） |
| s4 Pagella（4） | `\mathsf` α + 三档字号 | `sym/pagella` |
| s5 text Calibri + Cambria Math（7） | a / α / Ꭰ / `\mathsfit` a、1 / `\mathbfsf` ж / `\mathbfsfit` α | `text/mathfont-change`（同配置） |
| s6 text ISO（1） | `\mathsf` a 正体 | `text/iso` |
| s7 注册 sans（2） | `\mathsf` Ꭰ、裸打 Ꭰ | `sym/cambria-regsans`（含对照格） |
| s8 `\mathbf` text ISO（4） | 全部 | 先放 `mathbf-strict/m1`，2026-11-03 迁 `../serif/text/iso` |
| s9 sym ISO（9） | `\mathbf` / `\mathbfit` 4 项 | 先放 `mathbf-strict/m2`，迁 `../serif/sym/iso-literal` 表 A |
|  | sans 5 项 | `sym/iso-literal` 表 A |
| s10 literal（4） | `\mathbf` 2 项 | 先放 `mathbf-strict/m3`，迁 `../serif/sym/iso-literal` 表 B |
|  | sans 2 项 | `sym/iso-literal` 表 B |
