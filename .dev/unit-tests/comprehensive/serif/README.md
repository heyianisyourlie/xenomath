# serif 对照表（2026-11-03 起）

裸打 + `\mathit` / `\mathrm` / `\mathbf` / `\mathbfit` 的测试，跟 `../sans/` 对称，按"模式 → 字体配置"分两层：

- `sym/`：轮换**公式字体**（及 range 字体、注册字体、后备设置）；`bodyfont-change` 换正文字体，证明 sym 不受影响。
- `text/`：四个命令都切 text，轮换**正文字体**；`mathfont-change` 换公式字体，证明 text 列不受影响。裸打列不受开关影响，
  仍跟公式字体走，作对照。

每份文档是一套配置：(1) 候选字体原始字形表（第一列是层 0 字体的普通码位）(2) 结果表 (3) 图例 (4) 结论。主表统一测
`a A 1 α Ω ϝ ℵ Ж Ꭰ .`，**五列**——裸打和 `\mathit` 分开（sym 下数字不同：裸打 1 正、`\mathit{1}` 斜；`mathit=text` 时整条链
不同）；各配置需要的字另加附表。每格的"级别 / 落点简称 / 码位"标注同时就是自动检查项（`../_lib/cellcheck.tex`），期望值
一律编译后实测回填、逐格审过。公共部分在 `_serif-common.tex`（不能单独编译；`../register/` 也借用它）。

整理时对照表暴露的五处行为问题 2026-11-03 已修（`.agents/notes/deferred.md` §11），相关格子的结论里注明了修改前的样子。

| 文件 | 配置 | 主要看的补救情况 |
|---|---|---|
| `sym/lm` | LM Math（默认） | 搭档 LM Roman；附表：unicode-math 认领边界、希腊符号变体、希伯来 / 科普特落兜底；`\mathit` 数字例外边角；默认配对角色检查 |
| `sym/cambria` | Cambria Math | 搭档 Cambria（粗斜按全名找到）；`\mathbf{Ж}` 取 Cambria 真粗（公式字体只有普通字重） |
| `sym/cambria-registered` | + 注册 Segoe UI Symbol / Gadugi / Ebrima / Noto Sans Coptic / Linear A | 第 2 级按注册顺序；科普特区块被先注册的 Segoe 抢走；平面外线形文字 A |
| `sym/newcm` | NewCM Math | 搭档 NewCM 斜体钉 10 pt；`\mathbf{ℵ}` 用 NewCM Math 自带 Bold 字面 |
| `sym/asana` | Asana Math（表外），注册 Cambria | 表外后备 NewCM 只给 Asana 有的字补样式；Asana 没有的去第 2 级 |
| `sym/asana-nobackup` | + `\setcompanion[fallback]{None}` | 只用 Asana 自己合成；`\mathbfit` 用粗体码位 + 合成斜 |
| `sym/asana-custombackup` | + `\setcompanion[fallback]{Cambria}` | 后备换成 Cambria；é 的 `\mathbf` = 自定义后备补真粗 |
| `sym/range-up` | Cambria Math + `range=up` LM Roman | range 字体的第 1 级找它自己的搭档；中途切 `mathrm=text` 再切回 |
| `sym/range-it` | + `range=it` LM Math | 大写希腊找 LM Math 的搭档 LM Roman |
| `sym/range-bfup` | + `range=bfup` LM Math | range 字体粗体角色；`\mathbf{α}` 也跟着 range=bfup |
| `sym/range-bfit-text` | + `range=bfit` LM Roman 粗斜字面 | 反查搭档 LM Math 的粗斜码位；`\mathbf{α}` 不被只管粗斜的字面抢走 |
| `sym/range-it-text` | + `range=it` LM Roman 斜字面 | 裸打 / `\mathit` 的 α 用搭档 LM Math 的数学斜体码位（2026-11-09 Phase 4b 批 3a） |
| `sym/range-bfup-text` | + `range=bfup` LM Roman 粗字面 | `\mathbf{α}` 用搭档 LM Math 的粗体码位（同上） |
| `sym/range-bfit-math` | + `range=bfit` LM Math | range 字体六步角色；`\mathbf{α}` 回到公式字体 |
| `sym/range-codepoint` | LM Math + `range={"2135,\beth,"03B2}` 和 `range=\int` 都交给 Cambria Math | 按码位 / 符号命令交出去的 range：覆盖的表项里有 `\mathalpha` 才算含字母、才建角色（`\mathbf{ℵ}` 因此加粗，裸打 ℵ 不再被换回 LM Math）；只交符号的 `\int` 一个角色不建；β 行：有自己码位的样子按码位归属（只交正体 β，斜 / 粗 / 粗斜 β 留在 LM Math）（2026-11-10 Phase 4b 批 3b） |
| `sym/range-codepoint-text` | LM Math + `range={"2135,"03B2}` 交给正文字体 Cambria | 同上，range 字体是正文字体：ℵ 的斜 / 粗 / 粗斜都是 Cambria 合成（搭档 Cambria Math 没有 ℵ 的样式码位）（同上） |
| `sym/range-text-family` | LM Math + `range={"03DD,"00F0,"2135}` Cambria、`range={"1D6FC,"1D6C2,"1D736}` Libertinus Serif | 正文字体当 range 时斜 / 粗 / 粗斜先查同家族真字面（排在搭档数学码位之前），且带样式码位交给正文字体时按码位归属：ϝ 落 Cambria Italic / Bold Italic 真字面，`\mathbf{ð}` 落 Cambria Bold 真粗，ℵ 仍为 Cambria 合成；α 的裸打与 `\mathit`（`1D6FC`）、`\mathbf`（`1D6C2`）、`\mathbfit`（`1D736`）分别落 Libertinus Serif Italic / Bold / Bold Italic（优先于搭档 Libertinus Math 的数学码位，未交出的 `\mathrm{α}` 仍留 LM Math）（2026-11-14 Phase 4b 批 3d） |
| `sym/range-script` | LM Math + `range={"0400-"04FF,"13A0-"13FF}` Cambria、`range="0436` TNR、`range=it/{"0530-"058F}` Cambria，注册 `Noto Sans Cherokee` | 表外码位 range 生效（2026-11-16 Phase 4c 批 1/2a）：Ж 用 Cambria 同家族真字面；ж 由后写的 TNR 覆盖；Cambria 缺的切罗基 Ꭰ 回退注册链；带前缀 `it/{"0530-"058F}` 批 2a 起裸打 / `\mathit` 落 Cambria Italic；附 `\sym...` 与 `\mathsf`/`\mathtt` 对照 |
| `sym/range-script-prefix` | LM Math + `it/` / `up/` / `bfup/` / `bfit/` 与不带前缀混合，注册 `Noto Sans Cherokee` | 衬线单样式前缀生效（2026-11-16 Phase 4c 批 2a）：各前缀只管对应样式且只建对应类角色；与不带前缀项合并按后写赢；X 缺字照常回退注册链；表外非字母符号裸打按 `up/` 算；`\mathsf`/`\mathtt` 不受影响 |
| `sym/range-prefix-intable` | LM Math + `up/{"2135}` Cambria、`bfup/{"03B1,"1D6C3}` / `it/{"1D6FC,"03B3}` / `bfit/{"03B4,"1D739}` Libertinus Serif | 带前缀的表内码位（2026-11-16 Phase 4c 批 2a）：`it/{"1D6FC}`、`bfup/{"1D6C3}`、`bfit/{"1D739}` 只在对应样式生效，且 `bfup/` 码位子集不再误抢其余 `\mathbf` 希腊字母；`up/{"2135}` 与纯 unicode-math 一致维持 L0 |
| `sym/range-script-upright` | LM Math + `range="0400-"04FF` Sylfaen（仅正体），注册 Cambria | 只有正体文件的西里尔 range：Ж/ж 正体用 Sylfaen、斜/粗/粗斜由表外后备 NewCM 补；Sylfaen 缺的 Ѣ 经门禁拦截后落注册 Cambria |
| `sym/range-script-priority-{default,true-design,registry-chain}` | LM Math + `range="0400-"04FF` Sylfaen（关后备与兜底），注册 `Noto Sans Mono`、Cambria | 表外 range 复用 `fallback-priority` 三种模式：Ж（Sylfaen 有）与 Ѣ（Sylfaen 缺）在三种取值下结果各异 |
| `sym/native-range-script` | `native-style` + `range="0400-"04FF` Cambria | native 下表外码位照样按 range 换族、样式按 `native_latin` 走（主表 sym；附表切回 text 不走 range、`\sym...` 仍走） |
| `sym/native-range-script-prefix` | `native-style` + `range=it/{"0400-"04FF}` Cambria、`range=up/{"0436}` TNR | native 下带衬线前缀的表外码位按 `native_latin` 样式匹配并换族（主表 sym；附表切回 text 不走 range、`\sym...` 仍走） |
| `sym/range-greek-shorthand` | LM Math + `range=greek` TNR / `range=GREEK` Libertinus Serif / `range=Greek` Cambria（后写赢） | 文字名三态（2026-11-17 Phase 4c 批 3）：`greek` 只小写、`GREEK` 只大写 + Lt、`Greek` 全部字母 + 衬线四种样式的数学字母区；文首断言逐项核对覆盖范围（含"不含科普特 / 不含别的文字"）；sans / 等宽不受影响 |
| `sym/range-script-names` | LM Math + `latin` / `LATIN` / `Latin`、`cyrillic` / `CYRILLIC` / `Cyrillic`、`range={Latin,"0410}` | 拉丁与西里尔三态、不分大小写字母（ª ʔ ʰ）只进首字母大写名、Lt（ǅ）算大写、名字与码位混写 + 后写覆盖（2026-11-17 Phase 4c 批 3） |
| `sym/range-script-letters` | LM Math + `CHEROKEE` / `hebrew` / `Armenian` / `georgian` / `Coptic` / `vai` / `lineara` 各交自带该文字的字体 | 七种表外文字各管自己的字母、互不串；`CHEROKEE` 只大写，小写（U+AB70）走原回退链（2026-11-17 Phase 4c 批 3） |
| `sym/native-range-script-names` | `native-style` + `range=Greek` Cambria、`range=CYRILLIC` TNR | native 下降级（2026-11-17 Phase 4c 批 3）：首字母大写名只管大写、全大写名降成大写并警告（断言 `script_native` 标记）；表外文字照样换族；跟纯 unicode-math 等价写法逐格一致 |
| `sym/iso-literal` | Cambria Math + `math-style=ISO`，再切 `bold-style=literal` | `\mathbf` 永远粗正 |
| `sym/sym-commands` | 默认 LM，`\symit` / `\symup` / `\symrm` / `\symbf` / `\symbfup` / `\symbfit` | 跟 `sym/lm` 逐格对应；`\symbfup` = `\symbf`（2026-11-08 补标记）；相邻裸字不串样式 |
| `sym/bodyfont-change` | LM Math + 正文 Cambria、`\setmathrm{Arial}` | 跟 `sym/lm` 主表逐格相同 |
| `sym/native` | `native-style`，LM Math，三个开关切 sym | 上游出了字的照上游；上游不认识的字母当拉丁补；附表：小写、别的文字的数字、认识但无样式码位的字 |
| `sym/native-cambria` | `native-style`，Cambria Math | 上游把西里尔分给 cmmi10 而缺字，补回来；`\mathrm` 用公式字体自己的字 |
| `sym/native-iso` | `native-style` + `math-style=ISO` | 补字跟上游样式设置走：`\mathbf{ж}` 补粗斜 |
| `sym/native-french` | `native-style` + `math-style=french` | 补回来的字母分大小写：大写正、小写斜 |
| `sym/native-literal` | `native-style` + `math-style=literal` | 拉丁照输入是正体，补回来的字母（大小写）都正；直接输入的斜体字母照上游 |
| `sym/native-digits` | `native-style` + 注册 Times New Roman | 别的文字的数字按拉丁数字补（只有 `\mathbf` 粗） |
| `sym/native-range-up` | `native-style` + `range-up` 的配置 | 上游缺的 `\mathrm{α}` 以 range 字体为锚补（LM Roman 的搭档 LM Math）；中途切 `mathrm=text` |
| `sym/native-range-it` | `native-style` + `range-it` 的配置 | 斜体字母表照上游；不认识的字母以公式字体为锚补 |
| `text/lmroman` | 默认 LM Roman | 真粗 Bold（`bx`）不是 Demi；`\mathbf{α}` 用 LM Math 粗正码位 |
| `text/cambria-path` | Cambria 按文件 + `Path=`，公式 LM Math | text 路线用 fontspec 建好的字面；按家族名查到 Cambria Math |
| `text/mathfont-change` | Cambria（按名），公式 Cambria Math | text 四列跟 `cambria-path` 逐格相同 |
| `text/setmathrm` | 正文 Cambria + `\setmathrm{Latin Modern Roman}` | X = LM Roman，救援只在 LM 一家 |
| `text/arial` | Arial，注册 Noto Sans Cherokee | 表外后备 NewCM 只补 Arial 有的字；ℵ 落兜底第二档 NewCM Math |
| `text/iso` | Cambria + `math-style=ISO` | 跟 `mathfont-change` 逐格相同（text `\mathbf` 粗正） |
| `text/mixed-switches` | Cambria + LM Math，开关与 `partial=` 同写，中途切换 | 本包开关不干扰上游键；切回 sym / 只切一列 |
| `text/sym-commands` | Cambria + LM Math，三个开关切 text，`\sym...` 写法 | `\symup` / `\symbf` / `\symbfup` 不跟开关，跟 `sym/sym-commands` 逐格相同（2026-11-08 修）；附表 `\math...` 走正文 |
| `text/range-script` | LM Roman + LM Math + `range="0400-"04FF` Cambria + `range=it/{"0401}` TNR，四开关切 text | 正文路线四列不受表外无前缀与带前缀 range 管（落兜底 NewCM），裸打与附表 `\sym...` 仍按前缀走对应 range（2026-11-16 Phase 4c 批 1/2a） |
| `text/native` | `native-style`，默认 LM Roman（上游开关默认 text） | 正文路线缺字按默认模式的正文补救链补；附表 `\mathtt`、`\sym...` 写法 |
| `text/native-cambria` | `native-style`，正文 Cambria | text `\mathbf` 用真 Cambria Bold（plan Q7），这一列不跟纯 unicode-math 比 |

`native*` 文档另跟纯 unicode-math 逐格比（见 `../README.md`）。`\sym...` 写法的表（`symtable` / `\symrow`）在 `_serif-common.tex`。

## 旧测试的去向（2026-11-03 迁移时逐项对照）

| 旧文件 | 测的是 | 现在在 |
|---|---|---|
| `anchor/a1` 默认配置按文件名加载 LM Math | 5 项配对角色 | `sym/lm` 文首角色检查（字形见 `sym/lm`、`text/lmroman`） |
| `anchor/a2` `\setmathrm` 时 text 救援在 LM 一家 | 4 项 | `text/setmathrm` |
| `anchor/a3` 正文按文件名 + `Path=` | 3 项搭档角色 | `text/cambria-path` 文首 |
| `anchor/a4` `range=up` + 中途切换 | 4 项 | `sym/range-up` |
| `anchor/a5` `range=it` | 3 项 | `sym/range-it` |
| `anchor/a6` `range=bfup` | 1 字形 + 2 角色 | `sym/range-bfup` |
| `anchor/a7` `\mathscr` / `\mathcal` 不受影响 | 3 项 | `../scr-cal/s1`（原样挪过去） |
| `anchor/a8` 用户登记配对 | 1 角色 | `../register/r3-user-pair` |
| `anchor/a9` NewCM 搭档 10 pt | 3 字形 + 2 用户加载 | 字形 `sym/newcm`；用户加载 `../faces/f1` |
| `anchor/a10` 兜底 NewCM | 切罗基 / 希伯来 / 科普特 | `sym/lm`（主表 + 附表末两行） |
| `anchor/a11` 表外后备 | 11 项 | `sym/asana`（附表 ⲁ） |
| `anchor/a12` 表外后备 text | 6 项（Ա א 等） | `text/arial`（附表） |
| `anchor/a13` / `a14` | 后备 None / Cambria | `sym/asana-nobackup` / `sym/asana-custombackup`（a14 失去的"自定义后备补真粗"用 é 补回） |
| `bfit/b1` / `b2` | `\mathbfit` sym（LM / Cambria） | `sym/lm` / `sym/cambria` |
| `bfit/b3` | `\mathbfit=text`、运算符留公式字体、切回 sym | `text/cambria-path`、`text/mixed-switches` |
| `bfit/b4` | `\mathbfit` text + `\setmathrm` | `text/setmathrm` |
| `bfit/b5` | 开关与 `partial=` 同写、中途切换 | `text/mixed-switches` |
| `bfit/b6` | `\mathit` 数字例外 | `sym/lm`（数字行、附表边角）、`sym/sym-commands`（`\symit`） |
| `bfit/b7` / `b11` | 第 2 级分轮 / 四档 | `../register/r4-level2-rounds` / `r5-level2-tiers`（另加 `r6` / `r7`：只换一个字面） |
| `bfit/b8` / `b9` | `range=bfit` 正文 / 数学字体 | `sym/range-bfit-text` / `sym/range-bfit-math`（角色检查一并迁） |
| `bfit/b10` | text 路线保留正文字体设置 | `text/cambria-path`（字面检查一并迁） |
| `bfit/b12` | text 真粗 `bx` | `text/lmroman`（字面检查一并迁） |
| `bfit/b13` | 斜体标志为 0 的真斜字面 | `../faces/f2`（原样挪过去） |
| `mathbf-strict/m1` / `m2` / `m3` | `\mathbf` 不看 `bold-style=` | `text/iso` / `sym/iso-literal` 表 A / 表 B |
| `mathit-modes/mathit-sym-text` | Arial + Cambria Math，sym / text 对照 | sym 部分同 `sym/cambria`（sym 不看正文字体）；text 部分 `text/arial` |
| `mathit-modes/mathit-text-lmroman-cambria` | X 的搭档是 X 自己的数学字体 | `text/setmathrm` |
| `redirect/r1` / `r2` | sym / text 下 `\mathrm`、`\mathbf` 跟哪个字体 | `text/setmathrm`、`text/cambria-path` 及对应 sym 表 |
| `examples/cambria` | 注册 Windows 字体补切罗基 / Vai / 科普特 | `sym/cambria-registered` |
| `v1-stress/a-charset/a2` | 认领边界、拉丁扩展、IPA | `sym/lm` 附表 |
| `v1-stress/a-charset/a3` | 切罗基 / Vai / 科普特 / 平面外线形文字 A | `sym/cambria-registered` 附表 |
| `v1-stress/a-charset/a4` / `a5` / `a6` | `fakeslant=` / `path=` / 按名 | `../register/r2-options`（字体文件挪到 `../register/fonts/`） |
| `v1-stress/c-mixed/c3` | `\sym...` 写法、插桩不干扰 | `sym/sym-commands` |
