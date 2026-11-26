# comprehensive：落点自检

测"每个字最后落在哪个字体、哪个字面"的自动检查。`python selfcheck.py` 跑全部（或 `python selfcheck.py serif/sym` 只跑一个
目录），全过退出码 0。2026-11-03 整理成现在的结构。

| 目录 | 内容 |
|---|---|
| `serif/sym/`、`serif/text/` | 裸打 + `\mathit` / `\mathrm` / `\mathbf` / `\mathbfit` 对照表，一份一套字体配置（`serif/README.md`） |
| `sans/sym/`、`sans/text/` | `\mathsf` / `\mathsfit` / `\mathbfsf` / `\mathbfsfit` 对照表（`sans/README.md`） |
| `mono/sym/`、`mono/text/` | `\mathtt` / `\symtt` 对照表（2026-11-08，条目 2b；公共部分 `mono/_mono-common.tex`）。sym：`lm`、`newcm`（Book 字重配 Book）、`termes`（Cursor）、`schola`（Cursor 放大 1.125，另量字宽）、`pagella`（LM Mono Light Cond）、`fira`（数字由 Fira Mono 补）、`cambria`（表外，没有第 1 级）、`native`（`mathtt=sym`）、`range-tt`（2026-11-10 批 3c：`range=tt` 给 Termes Math 时等宽链以它一家为锚，希腊由 Cursor 补）、`range-script`（2026-11-16 Phase 4c 批 2b：`range=tt/{"0430-"044F}` 交 Consolas，按码位的等宽前缀只管那些字）、`range-script-order`（2026-11-17 第二轮：同一样式里「整条 `range=tt`」与「只写码位的 `tt/` 前缀」按族号比先后）、`range-script-names`（2026-11-17 Phase 4c 批 3：`range=tt/Cyrillic` 交 Consolas，等宽前缀 + 文字名）。text：`lm`、`noto`（`\setmonofont{Noto Sans Mono}`）、`native` |
| `register/` | `\registerfont` / `\setcompanion` 的规则：注册分边（g1）、等宽链（g2：`[mono]`、不写键认等宽、只建一个族、等宽兜底槽）、选项与路径（r2）、用户指定搭档（2026-11-08 `\setcompanion`：r3 公式字体的衬线搭档、c2 text、c3 三个 sym 位置 None、c4 sans 含 `scale=`、c5 sans text、c6 等宽）、第 2 级分轮 / 四档（r4 / r5）、只换一个字面（r6 / r7）；包选项 `fallback-priority` 三个取值同一套配置各一份（r8 default / r9 true-design / r10 registry-chain，公共配置 `_priority-common.tex`，含 text `\mathit` 附表）+ native 一份；2026-11-09 回退优先级统一模型：r11（default 下 `\mathbf` 注册字体先真粗后合成粗）、r12（true-design 下最终兜底进池子）、r13–r15（sans 三种取值，`_priority-sans-common.tex`） |
| `faces/` | 字面挑选：NewCM 光学尺寸不影响用户加载（f1）、斜体标志为 0 的真斜字面（f2） |
| `scr-cal/` | 字母表命令：`\mathscr` / `\mathcal` 不受本包影响（s1）；`\mathscr` / `\mathcal` / `\mathfrak` / `\mathbb` / `\mathtt` / `\symtt` 对照表（alphabets 默认模式含中途切回 `mathtt=text`、native-alphabets 含中途切 `mathtt=sym`；公共部分 `_alphabets-common.tex`；`\mathtt` 细测在 `mono/`） |
| `_lib/` | `cellcheck.{tex,lua}`（对照表逐格检查）、`anchorcheck.lua`（非表格文档的断言）、`fillcells.py`（回填期望值的辅助） |

**`native*.tex`**（2026-11-05，包选项 `native-style`）：serif / sans 四个目录和 `register/`、`scr-cal/` 都有，native 当成一种
字体配置（文件名 `native` 开头，跟同目录的默认模式文档对照），跟别的对照表一样逐格检查；`selfcheck.py` 另把它们加
`\def\ccvanilla{}` 编一遍（文档写 `\ifdefined\ccvanilla\else\usepackage[native-style]{xenomath}\fi`，于是不加载本包 =
纯 unicode-math），**纯 unicode-math 出了字的格子必须逐格相同**（码位、字体、合成标记）。有意不同的格子用
`\directlua{cellcheck.novanilla = true}` … `= false` 圈起来，或设成字符串只排除标签含它的格（如整列 `\mathbf`）。这一步要
真编译，`--from <标签>` 时跳过。native 文档里别写 `\directlua{xenomath...}`（纯 unicode-math 那遍没有这个表），本包的命令
（`\registerfont` 等）用 `\ifdefined` 包起来。

**新测试放哪**：一份文档一套配置（字体 + 包选项 + 开关），按"系列（serif / sans / mono）→ 模式（sym / text）→ 配置"放；跨命令的规则
（注册、包选项）放 `register/`，字面挑选放 `faces/`，字母表命令放 `scr-cal/`。同一配置要测别的写法就加附表（如 `\sym...` 写法的
`symtable`），不另开文件。

## 对照表怎么写（`_lib/cellcheck.tex`）

- `\ccabbr[<slant,bold 或 slant=0.15>]{<简称>}{<PostScript 名>}{<说明>}`：登记落点简称；图例自动排出。
- `\ccrawface{<简称>}{<fontspec 名>}[<选项>]` + `\ccrawtable`：原始字形表的列。
- `\ccell[<前缀>][<后缀>]{<命令>}{<字符>}{<级>/<简称>[/<码位>]}`：结果表一格，同时登记检查项（前缀 / 后缀同在一个公式里但不计入）。
- `\ccellat{<公式>}{<期望>}` + `\ccmark{...}`：只检查公式里圈出的一段。
- `cellcheck.assert` / `cellcheck.role` / `cellcheck.face`（Lua）：表格看不到的内部角色、字面检查。
- 级别：`L0` 层 0 字体自己有；`L1` 搭档 / 表外后备 / 自己合成；`L2` 注册字体、最终兜底；`--` 该命令不管（标点）；简称
  `MISSING` = 预期缺字。
- 期望值先写占位 `?/?` 编译，读实际值逐格审过再回填；说明文字里正文字体没有的字放进公式（`\verb` 用等宽字体，没有希腊等）。
  `python _lib/fillcells.py <文档> --level LMM=L0 --level NC=L2 …` 做机械部分（编译、按 `\ccabbr`（含各 `_*-common.tex` 里的）
  把字形对回简称、依次填进 `?/?`，L0 格带码位；已填好的格跳过，所以能给已有文档加格；只适用于一格一个期望值的写法——
  `\serifrow` / `\sansrow` / `\symrow` / `\ccell`，不含 `\ccellat`），**填完逐格审**（级别要手改：正文路线的第 0 级、搭档补的
  格脚本按 `--level` 一刀切；标点改 `--`）。
