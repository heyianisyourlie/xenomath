# xenomath 手册

[English](manual.md) | 中文

这是 **xenomath** 的完整参考。xenomath 是 LuaLaTeX 宏包，为数学字体缺失的 Unicode 字符提供一套回退机制。本文假定读者已熟悉 LaTeX、`fontspec` 与 `unicode-math`，只讲本宏包特有的内容。

尚未安装 xenomath 的话，请先读仓库根目录的 README，那里还有一个最小可编译示例。

## 目录

1. [概念](#1-概念)
2. [加载、顺序与开关](#2-加载顺序与开关)
3. [命令](#3-命令)
4. [字体](#4-字体)
5. [宏包选项](#5-宏包选项)
6. [花体与书法体字母](#6-花体与书法体字母)
7. [部署](#7-部署)
8. [疑难排查](#8-疑难排查)

[附录 A：命令速查](#附录-a命令速查) ·
[附录 B：术语表](#附录-b术语表)

---

## 1. 概念

### 1.1 xenomath 做什么、不做什么

xenomath 做两件事，都只限数学模式：

- **回退。** 公式里出现数学字体没有的字符时，xenomath 找一个含它的字体，在那里排版。查找分三级（见下），字符保持命令要求的样式：裸变量用斜体，`\mathbf` 里用粗正体，`\mathsf` 里用正体 sans，依此类推。
- **少量样式纠正**——这几处 unicode-math 留给文档自己处理。默认把裸打字母排成斜体（含大写希腊字母），让 `\mathbf` 保持粗正体、`\mathsf` 保持正体 sans，把 `\mathit{1}` 排成斜体数字，并给 `\mathscr`、`\mathcal` 可用的默认字体。这些都在 §1.4 说明，可用 `native-style` 选项（§5.2）一并关掉。

它**不**做这些：

| 你可能以为它会…… | 实际情况 |
|---|---|
| 选正文主字体或数学字体 | 由你选；xenomath 只在上面加一层回退 |
| 管正文里的字符 | 正文模式不动；那是正文字体的职责 |
| 提供 CJK 支持 | 不提供；公式里的 CJK 不在其范围内 |
| 自带稀有文字字体 | 不带任何字体文件；字体由你安装或注册 |

宏包依赖 unicode-math 的路由：unicode-math 本来就能排的内容一律不动，只有上面的样式纠正适用时才动。`native-style` 模式下连这些纠正也去掉，只剩回退。

### 1.2 三级查找

对当前字体提供不了的每个字符，xenomath 依次查：

1. **第 1 级——当前字体及其搭档。** 当前字体是数学字体（`sym` 模式）、text 路线字体（`text` 模式），或用 `\setmathfont[range=...]` 指定的字体。搭档是字体设计者与它配对的同族正文字体（Latin Modern Math → Latin Modern Roman，Cambria Math → Cambria）。字符取自两者的真字形，或取自真字形上合成的斜、合成的粗。
   两者谁先查，取决于命令，也取决于谁有真字形：裸打字母与 `\mathit` 优先用搭档的真斜体，`\mathrm` 从当前字体本身查起，`\mathbf` 按质量在两者间穿插。各命令的顺序见 §3。
2. **第 2 级——用 `\registerfont` 注册的字体**（§4.1）。默认先把所有字体的真字形试完，再试任何合成样式，范围覆盖全部注册字体；`fallback-priority` 选项（§5.1）会改变这个次序。
3. **第 3 级——最终兜底**（§4.2），无论何时注册，永远最后查。

没有字体含这个字符时，按缺字处理（TeX 的 `Missing character` 警告），不会悄悄向另一条链借。唯一例外是 `native-style`，它保留 unicode-math 自己的选择（§5.2）。

几个例子：数学字体用 Latin Modern Math，不注册任何字体，保留默认最终兜底。

| 输入 | 来源 | 原因 |
|---|---|---|
| `α` | 第 1 级，Latin Modern Math | 数学字体带斜体字母表 |
| `\mathit{1}` | 第 1 级，Latin Modern Roman Italic（搭档） | 数学字体没有斜体数字，搭档有真字形 |
| `т`（西里尔文） | 第 3 级，New Computer Modern Italic | 数学字体与搭档都没有，也没注册字体 |
| `ꗓ`（瓦伊文） | 缺字；加上 `\registerfont[serif]{Noto Sans Vai}` 后走第 2 级 | 最终兜底没有瓦伊文 |

![三级各取几个样本，并注明每个字来自哪个字体](images/fallback-levels.png)

*出自 [`examples/fallback-levels/`](../examples/fallback-levels/main.pdf)：数学字体是 Cambria Math，注册了 Noto Sans Vai 与 Gadugi，等宽最终兜底换成了 DejaVu Sans Mono。*

### 1.3 三条链：衬线、sans 与等宽

回退字体分成三条独立的链。用哪条链由命令决定，与字体本身无关：

| 链 | 命令 | 内容 |
|---|---|---|
| 衬线 | 裸字符、`\mathit`、`\mathrm`、`\mathbf`、`\mathbfit` | 普通数学字母 |
| sans | `\mathsf`、`\mathsfup`、`\mathsfit`、`\mathbfsf`、`\mathbfsfup`、`\mathbfsfit` | sans 字母 |
| 等宽 | `\mathtt`（以及 `\symtt`） | 等宽字母 |

链与链之间从不借字形。sans 链里没有含 `ℵ` 的字体时，即使衬线链能给，`\mathsf{ℵ}` 也算缺字。`\mathtt` 同理。

补充两点：

- sans 链与等宽链**只管字母和数字**。其余字符（`∂`、`∇`、运算符、标点）在 Unicode 里没有 sans 或等宽样式，仍留在数学字体里，与纯 unicode-math 完全一样。
- 用 `native-style` 时保留 unicode-math 自己的选择。unicode-math 认识但没有 sans 形的字符（如 `ϝ`）在 sans 命令里仍用普通衬线字形，`\mathtt` 的 text 路线里非字母可能来自衬线链。这是有意为之：该选项承诺的是 unicode-math 的行为，不是本宏包的行为。

`[serif]` 这样的注册键说明字体该**服务**哪条链，与字体本身是什么无关。`\registerfont[serif]{Noto Sans Vai}` 合法；裸打瓦伊文字符要用只有 sans 的字体时，就这么写。

![同一组字符在 sans 与等宽命令下的结果](images/styles-sans-mono.png)

*出自 [`examples/styles/`](../examples/styles/main.pdf)：Latin Modern Math，没有注册字体。`ℵ` 在衬线链里能排出，这里却缺字，因为 sans 链和等宽链里没有字体收它；`∂` 是符号，留在数学字体里。*

### 1.4 宏包替你设定了什么

表中列出所有会改变文档输出效果的默认值。`native-style` 选项一次去掉全部样式行，保留回退。

| 设定 | 默认值 | 修改或撤销方式 |
|---|---|---|
| `normal-style` | `ISO`：裸打大写希腊字母为斜体（小写希腊字母与拉丁字母本来就是斜体） | `\usepackage[math-style=...]{unicode-math}` 或 `\unimathsetup`（§2.4） |
| `mathrm`、`mathit`、`mathbf`、`mathsf`、`mathtt` | `sym`：用数学字体的字母表，不用正文字体 | `\unimathsetup{...=text}` |
| `\mathbf` | 永远是粗正体，不管 `bold-style=` 怎么写 | `native-style`，或改用 `\mathbfit` 求粗斜体 |
| `\mathsf`、`\mathbfsf` | 永远是正体 sans，不管 `sans-style=` 怎么写 | `native-style` |
| `\mathit` 数字 | 斜体，借自数学字体的搭档 | `native-style` |
| `\mathbfit`、`\mathsfit`、`\mathbfsf`、`\mathbfsfit` | `sym`（这几个开关由 xenomath 添加） | `\unimathsetup{...=text}` |
| `\mathscr` | STIX（STIX 缺失时给警告，不设默认） | 自行声明（§6） |
| `\mathcal` | 经典 `cmsy`，只认 A–Z | 自行声明（§6） |
| 最终兜底 | 衬线用 New Computer Modern（少数符号另加 New Computer Modern Math），sans 用 New Computer Modern Sans，等宽用 New Computer Modern Mono | `\registerfont[final-fallback]...`（§4.2） |

---

## 2. 加载、顺序与开关

### 2.1 加载顺序

`fontspec` 与 `unicode-math` 在前，然后 xenomath，最后 `\setmathfont`：

```latex
\usepackage{fontspec}
\usepackage{unicode-math}
\usepackage{xenomath}       % before the first \setmathfont
\setmainfont{Latin Modern Roman}
\setmathfont{Latin Modern Math}
```

顺序要紧，因为 xenomath 必须看到你设置数学字体，才能据此建立派生字体。先调 `\setmathfont` 的话，编译停在这里：

```
! Package xenomath Error: \usepackage{xenomath} must be loaded before \setmathfont.
```

**正文主字体**在 xenomath 之前或之后设置都行；只有数学字体的顺序是固定的。

在文档正文里调 `\setmathfont` 允许，但会给警告：由数学字体派生的族在 `\begin{document}` 时建好，之后不再重建。数学字体设置请放导言区。

### 2.2 xenomath 自己加载什么

xenomath 加载 `amsmath`、`fontspec`、`unicode-math` 与 `keyval`。可以自行先加载 `fontspec` 与 `unicode-math`——想给它们传选项时也应该这么做，因为选项必须写在自己的 `\usepackage` 行上，而那一行得排在 xenomath 之前。

需要 2022-06-01 或更新的 LaTeX 内核（TeX Live 2022，或较新的 MiKTeX）。过旧的发行版会由宏包给出明确的版本要求而停下，而不是稍后抛出一串互不相干的错误。

### 2.3 宏包选项

xenomath 只有两个宏包选项，都在加载时读取：

```latex
\usepackage[fallback-priority=true-design]{xenomath}
\usepackage[native-style]{xenomath}
```

`fallback-priority` 见 §5.1，`native-style` 见 §5.2。未知选项给出警告，其余场合忽略。没有字体选项：字体一律用 `\registerfont` 与 `\setcompanion` 设定，从不作为宏包选项。

### 2.4 `\unimathsetup` 放在哪里

unicode-math 自己的开关（`math-style=`、`bold-style=`、`sans-style=`、`mathrm=text` 等）可以写在三处，效果并不等价：

| 位置 | 结果 |
|---|---|
| 作为 unicode-math 宏包选项，如 `\usepackage[math-style=upright]{unicode-math}` | 总是有效：xenomath 设完自己的默认值后会重放这些选项，你的选择获胜 |
| `\usepackage{xenomath}` **之后**的 `\unimathsetup{...}` | 总是有效 |
| unicode-math 与 xenomath **之间**的 `\unimathsetup{...}` | 只部分有效：与 unicode-math 内置 `TeX` 状态不同的样式能保留（`upright`、`french`、`literal`；`ISO` 本来也是 xenomath 要设的值），但 `math-style=TeX` 与 `normal-style=TeX` 和“什么都没设”分不开，常规样式（`normal-style`）就被换成 ISO（其中的 `bold-style` / `sans-style` 部分照常生效）。`mathrm=text` 这类开关则重置为 `sym`。 |

这是全篇唯一一处“看起来该管用”却会误导的地方。想让大写希腊字母按 TeX 惯例取正体，下面写法是**错的**：

```latex
\usepackage{unicode-math}
\unimathsetup{math-style=TeX}   % looks right, is silently replaced by ISO
\usepackage{xenomath}
```

结果裸打 `Γ` 成了斜体（ISO），而非正体。请改用下面任意一种：

```latex
\usepackage[math-style=TeX]{unicode-math}
\usepackage{xenomath}
```

```latex
\usepackage{unicode-math}
\usepackage{xenomath}
\unimathsetup{math-style=TeX}
```

与 unicode-math 本身一样，在 `\setmathfont` **之后**设定样式对数学字体的字母表没有作用。请设在 `\setmathfont` 之前。

xenomath 自己的开关——`mathbfit=`、`mathsfit=`、`mathbfsf=`、`mathbfsfit=`——必须写在 `\usepackage{xenomath}` 之后，不能作为 unicode-math 宏包选项（unicode-math 不认识它们）。可以和 unicode-math 的键写在同一处调用里：

```latex
\unimathsetup{mathbf=text, mathbfit=text}
```

---

## 3. 命令

### 3.1 概览

| 命令 | 给出的样式 | 链 | 默认路线 | 路线由谁改 |
|---|---|---|---|---|
| 裸字符 | 斜体（随你的 `math-style`） | 衬线 | — | `math-style` |
| `\mathit` | 斜体 | 衬线 | `sym` | `mathit=` |
| `\mathrm` | 正体 | 衬线 | `sym` | `mathrm=` |
| `\mathbf` | 粗正体 | 衬线 | `sym` | `mathbf=` |
| `\mathbfit` | 粗斜体 | 衬线 | `sym` | `mathbfit=`（xenomath 添加） |
| `\mathsf` | 正体 sans | sans | `sym` | `mathsf=` |
| `\mathsfup` | 正体 sans | sans | 跟随 `mathsf=` | `mathsf=` |
| `\mathsfit` | 斜体 sans | sans | `sym` | `mathsfit=`（xenomath 添加） |
| `\mathbfsf` | 粗正体 sans | sans | `sym` | `mathbfsf=`（xenomath 添加） |
| `\mathbfsfup` | 粗正体 sans | sans | 跟随 `mathbfsf=` | `mathbfsf=` |
| `\mathbfsfit` | 粗斜体 sans | sans | `sym` | `mathbfsfit=`（xenomath 添加） |
| `\mathtt` | 正体等宽 | 等宽 | `sym` | `mathtt=` |
| `\sym...` 形式 | 同其对应命令 | 同其对应命令 | 永远 `sym` | — |

`sym` 指“数学字体及其搭档”；`text` 指“text 路线字体”（`\mathrm` 用 `\setmathrm` 的字体，没写就用正文主字体；sans 用 `\setmathsf`；等宽用 `\setmonofont`）。这些开关是 unicode-math 的键，按 §2.4 用 `\unimathsetup` 设置。xenomath 把 unicode-math 的五个键与自己的四个键都设为 `sym`。

![同一组字符在各衬线命令下的结果](images/styles-serif.png)

*出自 [`examples/styles/`](../examples/styles/main.pdf)：Latin Modern Math，没有注册字体。每格给出字形、所在级别和字体（LMR = Latin Modern Roman，LMM = Latin Modern Math，NCM = New Computer Modern；-I、-B、-BI = 斜体、粗体、粗斜体；+sl、+bd、+sb = 合成斜、合成粗、两者都合成）。*

### 3.2 裸字符与 `\mathit`

裸打字母是斜体变量。xenomath 设上 unicode-math 的 `normal-style=ISO`，所以大写希腊字母也算在内；小写希腊字母与拉丁字母在 unicode-math 内置的 `TeX` 样式下本来就是斜体。unicode-math 完全不认识的文字（西里尔文、切罗基文、科普特文等）不经它的路由；xenomath 找到这些字，按斜体变量排。

**你的 `math-style` 仍然优先。** 用 `math-style=upright`、`french`、`literal` 或 `TeX` 时，该样式保持正体的字母不会强行拉成斜体：它们按 `\mathrm` 的同一套查找取正体。unicode-math 不认识的文字跟随拉丁字母的规则——用 `french` 时裸打 `ж` 是斜体，`Ж` 是正体。`math-style=TeX` 要按 §2.4 设置，写在两个宏包之间不起作用。

默认 `sym` 模式下 **`\mathit`** 与裸字符完全一致：一样的回退查找，一样的斜体。两个细节：

- 数字是例外。裸打 `1` 是正体，`\mathit{1}` 则是斜体数字，取自数学字体的搭档（Latin Modern Math → Latin Modern Roman Italic）。Unicode 没有数学斜体数字，只能向正文字体借。
- `text` 模式（`\unimathsetup{mathit=text}`）下，`\mathit` 改用 text 路线字体的斜体：`\setmathrm` 的字体，没写就用正文主字体。

默认模式下 `\symit` 的行为与 `\mathit` 相同；`\sym...` 形式永远留在公式侧（§3.7）。

```latex
\[
  α \quad Γ \quad \mathit{α} \quad \mathit{1} \quad \mathrm{α}
\]
```

链上所有字体都没有这个字符时，它就算缺字。

### 3.3 `\mathrm` 与 `\mathbf`

这两个命令从不走斜体那套逻辑。都从当前字体开始（`sym` 下是数学字体，`text` 下是 text 路线字体），然后是其搭档，再是注册链，最后是最终兜底。

- **`\mathrm`** 排正体。`sym` 模式下先查数学字体自己的正体字母表；那里没有，就查搭档的正体字面，再查你注册的正体字体，最后查最终兜底。
- **`\mathbf`** 排粗正体，不管 `bold-style=` 怎么写。查找按质量排序：当前字体的真粗体、搭档的真粗体、当前字体上合成的粗、搭档上合成的粗，然后是注册链（先所有真粗体，再合成粗），最后是最终兜底。同一家族里合成的粗特意排在别家真粗体前面；这是设计选择，不是缺陷。跨家族的次序由 `fallback-priority`（§5.1）改变。

两者都不用正文主字体，除非切到 text 路线。text 路线下，你给 `\setmainfont` 或 `\setmathrm` 的字体选项——例如 `BoldItalicFont=` 或 `Path=`——会保留。

`\symup` 与 `\symbf` 永远走 `sym` 路线，即使设了 `mathrm=text` 或 `mathbf=text`。

### 3.4 `\mathbfit`

unicode-math 没有给 `\mathbfit` 提供 `sym` / `text` 开关：它永远用数学字体的粗斜字母表。xenomath 补了一个开关，语法与其他开关相同：

```latex
\unimathsetup{mathbfit=sym}    % default
\unimathsetup{mathbfit=text}   % the text-route font's bold italic
```

`sym` 模式下，有些字符不直接取数学字体的粗斜字母表：大写希腊字母、digamma 和希伯来字母符号 ℵ ℶ ℷ ℸ（这几类都跟裸字符一样处理），没有粗斜码位的普通字母如 `ð`、`Ƶ`，以及所有数字。它们按下列质量次序查找：真粗斜体、真斜体加合成粗、真粗体加合成斜，最后是完全合成的粗斜体。搭档有真字形时优先用搭档，真字形永远排在合成之前。数字在同一次查找里一并补齐，没有真粗斜数字时可能得到合成结果。

`text` 模式下的字面完全来自你设置的 text 路线字体（`BoldItalicFont=`、`Path=` 等选项保留）。`range=` 字体管着的字符要加样式，仍在该字体家族内完成。

`\symbfit` 永远走 `sym` 路线，即使 `mathbfit=text`。

### 3.5 sans 命令

sans 命令与衬线命令一一对应；`\mathsfup`、`\mathbfsfup` 分别是 `\mathsf`、`\mathbfsf` 的另一种写法。

| sans | 对应的衬线命令 | 样式 |
|---|---|---|
| `\mathsf` | `\mathrm` | 正体 sans |
| `\mathsfup` | `\mathrm` | 正体 sans（正体写法） |
| `\mathsfit` | `\mathit` | 斜体 sans |
| `\mathbfsf` | `\mathbf` | 粗正体 sans |
| `\mathbfsfup` | `\mathbf` | 粗正体 sans（正体写法） |
| `\mathbfsfit` | `\mathbfit` | 粗斜体 sans |

每个命令都有 `sym` / `text` 开关，默认都是 `sym`。`\mathsf` 与 `\mathsfup` 跟随 unicode-math 的 `mathsf=`；`\mathsfit`、`\mathbfsf`、`\mathbfsfup`、`\mathbfsfit` 跟随 xenomath 的同名键：

```latex
\unimathsetup{mathsf=text}
\unimathsetup{mathsfit=text, mathbfsf=text, mathbfsfit=text}
```

- **`sym`**：先查数学字体的 sans 字母。Unicode 只定义了 sans 字母表的一部分——拉丁字母四种样式齐全，数字只有正体与粗体，希腊字母只有粗体样式——其余字符来自数学字体的官方 sans 搭档（Latin Modern Math → Latin Modern Sans，TeX Gyre Termes Math → TeX Gyre Heros 等，完整列表见 §4.5），再是你注册到 sans 链的字体，最后是 sans 的最终兜底（默认 New Computer Modern Sans）。
  没有已知 sans 搭档的数学字体改用*风格后备*：New Computer Modern Sans 补第 1 级，但只补数学字体本身已有的字符（所以 `\mathsfit{1}` 能拿到真斜体 1）。数学字体没有的字符跳过风格后备，直接进第 2 级。
- **`text`**：用 `\setmathsf` 的字体，没写就用文档的 sans 字体（`\setsansfont`），取对应字面；你的字体选项保留。

不管 `sans-style=` 怎么写，`\mathsf` 永远是正体 sans，`\mathbfsf` 永远是粗正体 sans；要斜体请写 `\mathsfit` 或 `\mathbfsfit`。

sans 链只管字母和数字。`∂`、`∇`、`ℏ` 这类字符，以及运算符、标点，仍留在数学字体里，不从 sans 字体补。sans 也从不退回衬线：搭档、你注册的 sans 字体、sans 最终兜底都没有某个字母时，就是缺字。（`native-style` 下保留 unicode-math 自己的选择：`\mathsf` 里的 `ϝ` 仍是衬线字形，因为 unicode-math 认识它但没有 sans 形。）

### 3.6 `\mathtt`

`\mathtt` 永远是正体等宽，有自己的一条链。xenomath 默认设 `mathtt=sym`（unicode-math 的默认是 `text`）：

```latex
\unimathsetup{mathtt=text}   % the text monospaced font, as in plain unicode-math
```

- **`sym`**：先查数学字体的等宽字母与数字；再查数学字体自己的等宽家族成员（Latin Modern Math → Latin Modern Mono，TeX Gyre Termes Math → TeX Gyre Cursor 等，完整列表见 §4.5）；然后是 `[mono]` 注册的字体；最后是等宽的最终兜底（默认 New Computer Modern Mono）。没有已知等宽成员的数学字体跳过找等宽家族成员这一步。
- **`text`**：先查 `\setmonofont` 的字体；它没有的字符交给 `[mono]` 注册字体与等宽最终兜底。

只有字母和数字交给等宽链。其余字符按普通数学内容排版（用数学字体自己的符号），等宽链也从不向衬线链或 sans 链借字。`native-style` 下，text 路线里的非字母可能来自衬线链，与 unicode-math 的做法一致。

把 `range=tt` 交给正文等宽字体时（例如 Consolas），`\mathtt{1}` 用该字体普通的数字 1：这类字体没有数学等宽数字，普通数字就是同样的字形。见 §4.4.5。

### 3.7 `\sym...` 形式

`\symrm`、`\symit`、`\symbf`、`\symbfit`、`\symsfup`、`\symsfit`、`\symbfsfup`、`\symbfsfit` 与 `\symtt` 永远走 `sym` 路线，不管开关怎么设。`\symbfit` 在 `mathbfit=text` 时如此，`\symit` 在 `mathit=text` 时也如此。

想要数学字体自己的字母表、不受全局开关影响时，就用它们：

```latex
\unimathsetup{mathbf=text}
$\mathbf{α}$    % text-route bold
$\symbf{α}$     % the math font's bold alphabet
```

---

## 4. 字体

### 4.1 `\registerfont`

`\registerfont` 把字体加入回退机制。语法是

```latex
\registerfont[<mode>, <side>, <feature keys>]{<font>}
```

所有可选参数写在同一组方括号里。`<font>` 是 fontspec 认识的字体名（系统字体或 TEXMF 字体），给了 `path=` 时则是文件名。字体请在导言区注册；由数学字体派生的族在 `\begin{document}` 时建立。

#### 4.1.1 模式

至多写一个模式：

| 模式 | 作用 |
|---|---|
| `add-fallback`（默认） | 把字体追加到按顺序排列的回退链 |
| `final-fallback` | 改为替换最后兜底的槽位；见 §4.2 |

#### 4.1.2 边

边可以任意组合：

| 写法 | 作用 |
|---|---|
| `[serif]{X}` | X 只服务衬线链 |
| `[sans]{X}` | X 只服务 sans 链 |
| `[mono]{X}` | X 只服务等宽链；只建一个正体族 |
| `[serif,sans]{X}` | X 同时服务两条链（三个键可任意组合） |
| `\registerfont{X}` | xenomath 判断 X 属于哪一边，放到那一边；若 X 的对应字体已安装，也把它放到另一边 |

键说明字体服务哪条链，与字体本身是什么无关：`\registerfont[serif]{Noto Sans Vai}` 完全可以，裸打瓦伊文字符要用只有 sans 的字体时就这么写。

**不写边键**时，xenomath 按下列顺序判断字体类别：

1. 已知衬线 / sans 配对表（Latin Modern Roman ↔ Latin Modern Sans，New Computer Modern ↔ New Computer Modern Sans，DejaVu，Libertinus，Liberation，PT，IBM Plex，CMU，Source Serif/Sans，Aptos，Lucida，FreeSerif/FreeSans，BIZ UDMincho/UDGothic 等）；
2. 一小份等宽字体清单，这些字体的文件没有把自己标成固定宽度（New Computer Modern Mono、Libertinus Mono）；
3. 字体自身的固定宽度标记，所以 `Noto Sans Mono`、`DejaVu Sans Mono` 归等宽，不归 sans；
4. Noto / 思源（Source Han）的命名规律（`Noto Serif X` ↔ `Noto Sans X`）；
5. 已知“只有衬线”“只有 sans”的短清单；
6. 字体自身的 OS/2 分类。

以上都定不下来时，报错并要求写 `[serif]`、`[sans]` 或 `[mono]`。判断出类别后，若对应字体已安装，就把它放到另一边。下面的渲染键对对应字体同样生效；文件键（`path=`、`italicfont=`、`boldfont=`、`bolditalicfont=`）不生效。

已知配对的**家族名**也可以：`\registerfont{DejaVu}` 同时注册 DejaVu Serif 与 DejaVu Sans（`Latin Modern`、`Libertinus`、`Liberation`、`PT`、`IBM Plex`、`CMU` 同理）。家族名不能与文件键合用；请按名字注册具体的成员。字体未安装时只给一条清楚的错误，而不是一整页 fontspec 报错。

#### 4.1.3 特性键

| 键 | 默认值 | 作用 | 对对应字体也生效 |
|---|---|---|---|
| `italic` | 自动探测 | 强制该字体用真斜体字面做斜体样式 | 是 |
| `upright` | 关 | 从不倾斜：正体字面同时充当正体与斜体样式（供符号字体用）；粗体不受影响 | 是 |
| `fakeslant=<number>` | `0.2` | 用该倾斜度的斜切副本，不去找真斜体（粗斜体仍用字体自带的真粗斜体） | 是 |
| `path=<dir>/` | — | 从该目录加载字体文件（末尾必须有斜杠） | 否 |
| `italicfont=<file>` | 自动探测 | 指定斜体字面的文件 | 否 |
| `boldfont=<file>` | 自动探测 | 指定粗体字面的文件 | 否 |
| `bolditalicfont=<file>` | 自动探测 | 指定粗斜体字面的文件 | 否 |
| `fakebold=<number>` | 自动 | 强制按该强度合成粗体 | 是 |
| `nofakebold` | 关 | 从不合成粗体，改用普通字重 | 是 |

细节：

- 斜体与粗体在注册时静默探测。有真斜体字面就用；没有真粗体时，xenomath 按字体全名再找一次（这样能接住 Cambria 这类各字面装在一个 `.ttc` 里的字体），仍找不到就按强度 2 合成粗体。
- 两个都写时 `upright` 优先于 `italic`。写了 `fakeslant=` 就完全跳过真斜体查找。
- `fakebold=` 覆盖探测结果，永远合成；`nofakebold` 关掉合成，改用普通字重。
- 文件键连同 `path=`（若给出）以 `ItalicFont=`、`BoldFont=`、`BoldItalicFont=` 交给 fontspec；其值是文件名，按 fontspec 的常规规则定位。渲染键（`fakeslant=`、`fakebold=`）作用于合成样式，不是 fontspec 选项。

```latex
% a font from the system, used for bare/italic characters
\registerfont[serif]{Noto Serif}

% a font whose files are inside the project
\registerfont[serif, path=./fonts/, italicfont=MyFont-Italic.otf]{MyFont-Regular.otf}

% a symbol font: never slant it
\registerfont[serif, upright]{SomeSymbolFont}
```

### 4.2 最终兜底

最终兜底是第 3 级。每条链有一个槽位：

- **衬线**：New Computer Modern；
- **sans**：New Computer Modern Sans；
- **等宽**：New Computer Modern Mono。

此外，仅当默认衬线兜底仍在时，会额外注册一个衬线条目：New Computer Modern Math。它提供只有数学字体才有的类字母符号（ℵ ℶ ℏ ℘），衬线兜底因而仍是同一家族。

New Computer Modern 覆盖的每种文字都有真斜体、粗体与粗斜体字面。因此希腊文、西里尔文、希伯来文、切罗基文、科普特文、亚美尼亚文、格鲁吉亚文（衬线），以及 sans 与等宽命令，默认无需任何注册即可使用。

修改方法：

- `\registerfont[final-fallback]{X}` 替换 X 所属的那一边；X 有对应字体时，另一边也替换。等宽的 X 只替换等宽槽位。
- `\registerfont[final-fallback, serif]{X}`、`[final-fallback, sans]{X}`、`[final-fallback, mono]{X}` 只替换对应的一边。
- `\registerfont[final-fallback]{None}` 清空三个槽位；与边键合用可只清一个（`[final-fallback, mono]{None}`）。
- `None`、`Null`、`Remove` 三者等价（不区分大小写）。只在 `final-fallback` 下特殊；`add-fallback` 模式下按普通字体名处理。

替换或清空衬线槽位时，New Computer Modern Math 条目一并去掉：它只属于默认兜底。替换 sans 或等宽槽位不影响它。

New Computer Modern 字体未安装时，给出警告，该链没有最终兜底。Noto Serif 覆盖一些 New Computer Modern 缺少的罕见拉丁与西里尔扩展（中世纪拉丁文、教会斯拉夫文）；`\registerfont{Noto Serif}` 可补上，Noto Sans 已安装时也会把它注册到 sans 那一侧。

### 4.3 `\setcompanion`

第 1 级不只是“当前字体”：当前字体缺什么，先查它的官方搭档，也查真样式（用真斜体而不是斜切副本）。内置配对表见 §4.5。`\setcompanion` 替换某个位置上的搭档：

```latex
\setcompanion{Cambria}                              % serif, sym route
\setcompanion[route=text]{TeX Gyre Termes Math}     % serif, text route
\setcompanion[target=sf]{Calibri}                   % sans, sym route
\setcompanion[target=sf, route=text]{Calibri}       % sans, text route
\setcompanion[target=tt]{Noto Sans Mono}            % mono (there is no text slot)
\setcompanion[target=sf, scale=0.92]{TeX Gyre Heros} % scale the borrowed glyphs
\setcompanion{None}                                 % no companion for that slot
```

两个键决定槽位：

| `target=` | `route=` | 服务对象 |
|---|---|---|
| `rm`（默认） | `sym`（默认） | 公式侧的裸字符、`\mathit`、`\mathrm`、`\mathbf`、`\mathbfit` |
| `rm` | `text` | 切到 text 路线后的 `\mathit`、`\mathrm`、`\mathbf`、`\mathbfit` |
| `sf` | `sym` | 公式侧的 sans 命令 |
| `sf` | `text` | 正文侧的 sans 命令 |
| `tt` | `sym` | 公式侧的 `\mathtt`（没有 `tt` 的 text 槽位） |

行为说明：

- **你指定的搭档先于内置表、也先于注册字体使用。** 它作用于 `\begin{document}` 时正在使用的数学或正文字体，因此写在导言区任何位置都可以。
- **`None`** 去掉该槽位的搭档与表外后备。此后当前字体自己合成样式，再查注册字体与最终兜底。
- **text 路线的槽位只在相应命令切到 `text` 后才起作用**（`\unimathsetup{mathrm=text}` 等）。text 路线从不使用文档的数学字体。
- **`scale=`** 只能用于 `sf` 与 `tt`。借来的字形相对正文字体偏大或偏小时用它（给 Termes 借 TeX Gyre Heros 是常见情况）。不写 `scale=` 时，为 sans text 路线借的字形跟随你 sans 字体自己的 `Scale=`，再加上 §4.5 列出的内置校正。
- **用 `range=` 指定的字体**保留内置搭档，`\setcompanion` 改不了它。风格后备则照样适用：没有已知搭档的 range 字体会用它，`\setcompanion[fallback]` 可以换掉或去掉。
- **只在导言区。** 在 `\begin{document}` 之后用 `\setcompanion` 会报错。同一槽位以最后一次设定为准。

表外后备是单独的槽位。当前字体没有已知搭档、你也没指定时用它：衬线用 New Computer Modern（sans 用 New Computer Modern Sans）。与手动指定的搭档不同，它只改变当前字体已有字符的样式，从不补缺字。

```latex
\setcompanion[fallback]{Cambria}            % use another style backup
\setcompanion[fallback]{None}               % no backup: synthesise instead
\setcompanion[fallback, target=sf]{None}    % the same for the sans commands
```

### 4.4 给指定字符选字体：`range=`

xenomath 没有另造命令，而是扩展 unicode-math 的 `range=` 键：

```latex
\setmathfont{Latin Modern Math}
\setmathfont[range=Cyrillic]{Libertinus Serif}               % all Cyrillic letters, every serif style
\setmathfont[range=it/Greek]{STIX Two Text}                   % Greek, only when it is italic
\setmathfont[range=sf/cyrillic]{Fira Sans}                    % lowercase Cyrillic, four sans styles
\setmathfont[range="13A0-"13FF]{Noto Serif Cherokee}          % code points, if you have that font
```

![按文字名把西里尔文交给两款字体](images/per-character-fonts.png)

*出自 [`examples/per-character-fonts/`](../examples/per-character-fonts/main.pdf)：`range=Cyrillic` 把西里尔文交给 Libertinus Serif，随后 `range=CYRILLIC` 把大写交给 DejaVu Serif。小写来自 Libertinus，大写来自 DejaVu，各按命令要求的样式排出。*

#### 4.4.1 range 字体得到什么

- **它排在最前。** range 覆盖的字符即使在数学字体里有，也在 X 里排。X 缺这个字符时，查找继续走 X 的搭档、注册字体、最终兜底——不会因为 X 缺字就算缺字。
- **样式取自 X 的家族。** X 自己的字面（X Italic、X Bold 等）占据数学字体家族通常的位置，然后是 X 的搭档，再是在 X 上合成的斜或粗。之后是注册字体与最终兜底，次序由 `fallback-priority` 决定。X 没有已知搭档时，由风格后备（§4.3，默认 New Computer Modern）顶替搭档的位置：X 有的字先用风格后备的真斜体或真粗体，然后才在 X 上合成。
- **斜体仍是斜体。** 交给没有数学字母表的正文字体（Libertinus Serif、Segoe UI 等）时，纯 unicode-math 会把字母排成正体。xenomath 改用 X 的斜体（`\mathbfit` 用粗斜体）；X 没有斜体时，按上一条用风格后备的真斜体或合成斜切。X 自己带数学斜体 / 粗体码位时（Cambria Math 就是），改用那些码位。
- **后写的赢。** 多个 range 以同一样式覆盖同一字符时，用最后写的那个。

#### 4.4.2 range 覆盖什么

| 写法 | 覆盖范围 |
|---|---|
| 码位、区间、符号命令、数学类别：`"0416`、`"0400-"04FF`、`\aleph`、`\alpha`、`\Omega`、`\mathop` | 这些字符的四种衬线样式。写正体码位时，其斜体、粗体、粗斜体形式也一并交出：`range="03B1` 把 `$α$`、`\mathit{α}`、`\mathbf{α}`、`\mathbfit{α}` 都放进 X。希腊字母命令指该字母的正体码位（`\alpha` = `"03B1`，`\Omega` = `"03A9`，`\phi` = ϕ `"03D5`，`\varphi` = φ `"03C6`）。写带样式的码位（`"1D6FC`，斜体 α）只交出那一个样式。unicode-math 符号表外的码位（西里尔文、切罗基文、瓦伊文等）同样可用。`\mathop` 这样的数学类别按 unicode-math 的定义覆盖该类别，不挑选字母。 |
| 文字名：`latin`、`greek`、`coptic`、`cyrillic`、`armenian`、`georgian`、`hebrew`、`cherokee`、`vai`、`lineara` | 该文字的字母，四种衬线样式；拼写规则见下 |
| 整条样式：`up`、`it`、`bfup`、`bfit`、`sfup`、`sfit`、`bfsfup`、`bfsfit`、`tt`，或 `sf`（四种 sans 样式） | 该命令排出的全部内容 |
| 样式加子集：`it/Greek`、`bfup/{"0400-"04FF}`、`sf/cyrillic`、`tt/{latin,"2135}` | 只管这些字符，且只管该样式。`sf/` 指四种 sans 样式。写普通码位或带样式的码位都行（`bfup/{"03B1}` 与 `bfup/{"1D6C2}` 等价），也可以写符号命令（`it/{\partial, Greek}`） |

文字名有三种拼法：全小写（`greek`）是小写字母，全大写（`GREEK`）是大写字母（含 ǅ 这类标题大小写字母），首字母大写（`Greek`）是该文字的全部字母——大小写都有，再加上修饰字母与无大小写字母。没有大小写的文字（`hebrew`、`vai`、`lineara`）哪种拼法都指全部字母。某文字的字母指 Unicode `Scripts.txt` 划给它的那些；`latin` 与 `greek` 另含各自的数学字母区。名字只管自己这种文字：把 `range=sf/Greek` 交给 Fira Sans 不会动 `\mathsf{Ж}`。

文字名需要 `unicode-data` 宏包（提供 `Scripts.txt`）。TeX Live 与 MiKTeX 都自带；没有它时，用文字名会报错，而不是悄悄退化。

#### 4.4.3 斜体仍是斜体

没有数学字母表的正文字体用 X 的斜体（或合成斜切）；带数学斜体码位的数学字体则用那些码位。你的 `math-style` 保持正体的字母仍是正体。`math-style=TeX` 必须按 §2.4 设置：写在两个宏包之间就换成 ISO，大写 `Γ` 便成斜体。

#### 4.4.4 影响哪些命令

按字符给出的 range（码位、符号命令、文字名、数学类别）不带前缀时只服务**衬线**命令：裸字符、`\mathit`、`\mathrm`、`\mathbf`、`\mathbfit` 及其 `\sym...` 形式。整条样式给出的 range（`up`、`it`、`bfup`、`bfit`、`tt` 等）按定义服务该样式。sans 命令与 `\mathtt` 只在 range 明说时才跟随字符范围（`sf/`、`sfup/` 等、`tt/`），与 X 本身是什么字体无关：把 `range=Greek` 交给 Fira Sans，裸打希腊字母进 Fira Sans，`\mathsf{α}` 不受影响。切到 text 路线的命令仍用正文字体；range 对它们从不生效。

#### 4.4.5 注意事项

- `Greek`、`Latin` 等首字母大写的名字在 xenomath 里指*大写和小写都算*，而 unicode-math 的 `Greek` / `Latin` 只指大写。只要大写请写 `GREEK`，或改用 `native-style`。
- unicode-math 拒绝 `range=` 里的 `bf`、`bfsf` 和它自己的 `sf`；xenomath 接受 `sf` 与 `sf/`（没有 `bf/` 组）。请写 `bfup` / `bfit`、`bfsfup` / `bfsfit` 或 `sf/`。
- 日志里可能出现 unicode-math 的警告，如 `I am trying to set up alphabet "sfup/"0400-"04FF" but there are no configuration settings for it`。unicode-math 会忽略带码位列表的样式；xenomath 自己处理它，所以这类警告是预期的。
- 把 `range=tt` 交给正文等宽字体时（例如 Consolas），`\mathtt{1}` 用该字体普通的数字 1：这类字体没有数学等宽数字，普通数字就是同样的字形。
- `native-style` 下 range 保持 unicode-math 的原义：`Greek` 只指大写，`GREEK` 按 `Greek` 处理，`sf` / `sf/` 按 `sfup` / `sfup/` 处理，各自在日志里给警告而不是报错；交给正文字体的字母像纯 unicode-math 一样排成正体。unicode-math 表外的字符仍进 X。

#### 4.4.6 range 与链

range 字体对覆盖的字符而言就是第 1 级。它缺某个字符时，查找照常继续走它的搭档、注册字体与最终兜底。range 字体保留内置搭档（`\setcompanion` 改不了它），没有搭档时用风格后备（§4.3）。

### 4.5 内置搭档字体

以下表格仅供参考，名单会随版本增补。匹配忽略大小写、空格、连字符与下划线，用的是字体自报的家族名——所以按文件名加载的字体（带 `Path=`）也能认出来。“表外”指找不到已知搭档：改用风格后备（衬线用 New Computer Modern，sans 用 New Computer Modern Sans）。`\mathtt` 没有风格后备：数学字体在表外时，用它自己的等宽字母，然后直接进第 2 级。

**衬线**（数学字体 → 正文字体搭档；已知正文字体时，`\mathrm` / `\mathbf` 会用反方向）：

| 数学字体 | 搭档 |
|---|---|
| Cambria Math | Cambria |
| Latin Modern Math | Latin Modern Roman |
| New Computer Modern Math | New Computer Modern |
| STIX Two Math | STIX Two Text |
| XITS Math | XITS |
| Libertinus Math | Libertinus Serif |
| TeX Gyre Termes Math | TeX Gyre Termes |
| TeX Gyre Pagella Math | TeX Gyre Pagella |
| TeX Gyre Schola Math | TeX Gyre Schola |
| TeX Gyre Bonum Math | TeX Gyre Bonum |
| TeX Gyre DejaVu Math | DejaVu Serif |
| Garamond Math | EB Garamond |
| Erewhon Math | Erewhon |
| Fira Math | Fira Sans |

**Sans**（数学字体 → sans 家族；`scale` 是施加于借来字形的尺寸校正）：

| 数学字体 | sans 搭档 | `scale` |
|---|---|---|
| Latin Modern Math | Latin Modern Sans | — |
| New Computer Modern Math | New Computer Modern Sans | — |
| Libertinus Math | Libertinus Sans | — |
| TeX Gyre Termes Math | TeX Gyre Heros | 0.92 |
| TeX Gyre Bonum Math | TeX Gyre Heros | 0.92 |
| TeX Gyre Pagella Math | DejaVu Sans | 0.92 |
| TeX Gyre DejaVu Math | DejaVu Sans | — |
| TeX Gyre Schola Math | Lato | — |
| Fira Math | Fira Sans | — |

**等宽**（数学字体 → 等宽家族）：

| 数学字体 | 等宽搭档 | `scale` |
|---|---|---|
| Latin Modern Math | Latin Modern Mono | — |
| New Computer Modern Math | New Computer Modern Mono | — |
| TeX Gyre Termes Math | TeX Gyre Cursor | — |
| TeX Gyre Bonum Math | TeX Gyre Cursor | — |
| TeX Gyre Schola Math | TeX Gyre Cursor | 1.125 |
| TeX Gyre Pagella Math | Latin Modern Mono Light Condensed | — |
| TeX Gyre DejaVu Math | DejaVu Sans Mono | — |
| Fira Math | Fira Mono | — |

sans 与等宽两张表在 text 路线下也反着用：拿正文字体的名字去匹配搭档那一栏，找出提供其 sans 或等宽码位的数学字体。

---

## 5. 宏包选项

### 5.1 `fallback-priority`

每个可能回退的命令都有质量档位：

- 斜体：真斜体先于合成斜；
- 粗体：真粗体先于合成粗；
- 粗斜体：四档（真粗斜体；真斜体加合成粗；真粗体加合成斜；两者都合成）；
- 正体：只有一档。

选项决定三组字体在这些档位之间如何排序：

- 当前字体与其搭档（text 模式下：text 路线字体与其搭档）；
- 你注册的字体；
- 最终兜底。

```latex
\usepackage[fallback-priority=default]{xenomath}          % the default
\usepackage[fallback-priority=true-design]{xenomath}
\usepackage[fallback-priority=registry-chain]{xenomath}
```

- **`default`——分层。** 先当前字体的家族，含合成样式（同家族的合成粗压过别家的真粗体）；再按档位查注册字体（所有注册字体的真斜体都排在合成斜前面）；最后是最终兜底。
- **`true-design`——并成一池。** 从当前字体到最终兜底的所有字体按档位逐轮查，谁有真字形谁上。同一档内先当前字体，再注册字体，最后最终兜底。
- **`registry-chain`——逐字体查完。** 先当前字体的家族，再按顺序把每个注册字体的所有档位查完，最后是最终兜底。

它作用于所有多档命令：裸字符、`\mathit`、`\mathbf`、`\mathbfit`、`\mathsfit`、`\mathbfsf`、`\mathbfsfit`，`sym` 与 `text` 模式都适用。正体命令（`\mathrm`、`\mathsf`、`\mathtt`）只有一档，不受影响。

怎么选：`default` 适合多数文档，能保持数学字体自家家族的一致。`true-design` 适合精心搭配过的一套字体，只求最好的真字形，不在乎家族。`registry-chain` 适合这样的场合：前一个注册字体查完，才轮到下一个。

该选项在加载时读取。

### 5.2 `native-style`

```latex
\usepackage[native-style]{xenomath}
```

它关掉宏包的全部样式主张，只保留回退引擎。unicode-math 自己能排的内容，输出与纯 unicode-math 完全相同，跟随其 `normal-style=`、`bold-style=`、`sans-style=` 设置。

关掉的内容：

| 项目 | 无 `native-style` | 有 `native-style` |
|---|---|---|
| `normal-style` | 设为 `ISO` | 保持 unicode-math 的值 |
| `mathrm`、`mathit`、`mathbf`、`mathsf`、`mathtt` | 设为 `sym` | unicode-math 自己的默认（`text`） |
| `\mathbf` | 永远粗正体 | 跟随 `bold-style=` |
| `\mathsf`、`\mathbfsf` | 永远正体 sans | 跟随 `sans-style=` |
| `\mathit` 数字 | 斜体 | unicode-math 的行为 |
| `\mathscr`、`\mathcal` | 默认字体 | unicode-math 的行为 |
| `range=` 文字名 | xenomath 的拼法与前缀 | unicode-math 的原义（见 §4.4.5） |
| `\mathsfup` | 跟随 `mathsf=` | 永远走公式侧 |

保留：三级回退查找，所有用 `\registerfont` 注册的字体，所有用 `\setcompanion` 设定的搭档，所有 `range=` 字体，以及 xenomath 新增的四个开关（`mathbfit=`、`mathsfit=`、`mathbfsf=`、`mathbfsfit=`），它们保持 `sym` 默认值。

unicode-math 排不了的字符照样能补上。样式按 unicode-math *认识这些字符时会采用* 的样子来定：当成拉丁字母，跟随当前样式设置（`math-style=TeX` 下裸打 `ж` 是斜体，`\mathbf{ж}` 是粗正体，`\mathsf{ж}` 是正体 sans；`bold-style=ISO` 下 `\mathbf{ж}` 是粗斜体）。unicode-math 认识但没有样式形式的字符（`ϝ`、`ℵ`、符号）按正体补。大小写由 Unicode 的字符数据判定。

“保留 unicode-math 的选择”带来三个值得知道的后果：

- unicode-math 认识但没有 sans 形的字符（如 `ϝ`）在 sans 命令里仍用衬线字形；
- `\mathtt` 的 text 路线里，非字母可能来自衬线链；
- `\mathbf` 的 text 路线里，xenomath 找到真粗体文件就用它，即使 unicode-math 会选普通字重。

该选项只在加载时读取。

---

## 6. 花体与书法体字母

`\mathscr` 与 `\mathcal` 是 unicode-math 的字母表，很多数学字体并不完整，xenomath 因此给它们默认字体。这两项是便利设置，与回退机制无关。

- **`\mathscr`** 默认用 STIX。STIX 未安装时，宏包给警告并跳过默认值，`\mathscr` 用数学字体自己的花体字母。
- **`\mathcal`** 默认用经典 Computer Modern 的 `cmsy` 字体。那里只有 A–Z 有书法体字形，其余位置放的是符号（经典 LaTeX 把 `\mathcal{1}` 印成 ∞ 就是这个原因）。xenomath 只用 `cmsy` 的 A–Z，`\mathcal{...}` 里其余字符按裸字符排版。

自行声明即可覆盖——写在 xenomath 之后，或者，如果你做的是替换命令本身，写在它之前也行——只要到 `\begin{document}` 时该命令已不是 unicode-math 原来那个：

```latex
\setmathfont[range=\mathscr]{Some Script Font}
\usepackage[mathcal]{euscript}   % replaces \mathcal itself
```

`\mathcal` 用经典的 `\DeclareMathAlphabet{\mathcal}{...}` 也算。unicode-math 接受的任何写法都算（`range=scr`、`\symscr`、`range=cal`）。替换命令本身也算：只有 `\mathcal` / `\mathscr` 仍是 unicode-math 原装时，宏包才填默认值。

`native-style` 下两个默认值都不设，两个命令的行为与纯 unicode-math 相同。

---

## 7. 部署

### 7.1 本地 TEXMF 树

把仓库本身注册为 TEXMF 根（它已是 `tex/latex/xenomath/` 的目录结构），或者把 `tex/latex/xenomath/` 复制到现有树里的 `<TEXMF>/tex/latex/xenomath/`。每台机器做一次。

MiKTeX：

```sh
initexmf --register-root="<path>/xenomath"
initexmf --update-fndb
luaotfload-tool --update
```

TeX Live：把 `tex/latex/xenomath/` 复制到 `TEXMFHOME`（通常是 `~/texmf`）或 `TEXMFLOCAL` 下的 `tex/latex/xenomath/`，运行 `mktexlsr` 更新文件数据库，再跑一次 `luaotfload-tool --update`，让树里的字体进入索引。

验证：

```sh
kpsewhich xenomath.sty
```

结果应指向仓库内部。注册是按机器、按用户账号的，不会随仓库一起走。

升级时替换两个宏包文件（`xenomath.sty` 与 `xenomath-runtime.lua`）；树里用 `ls-R` 的话再跑 `mktexlsr`。不需要重建格式。只有增删字体文件时才需要 `luaotfload-tool --update`。

### 7.2 Overleaf 与其他自包含项目

Overleaf 没有中心 TEXMF 树，宏包得随项目一起走：

1. 把 `xenomath.sty` 与 `xenomath-runtime.lua` 复制进项目（通常放根目录，与 `main.tex` 并列）。两个文件放在一起：宏包按文件名找它的引擎文件。
2. 回退字体放到项目里的某个目录，例如 `notation/fonts/`，按相对路径逐个注册：

   ```latex
   \registerfont[serif, path=./notation/fonts/]{SomeFont-Regular.otf}
   ```

`path=` 末尾的斜杠不能省。同样做法适用于任何自包含目录，不只 Overleaf。

`examples/bundled-overleaf/` 就是这种布局的可复制示例。随项目分发的字体保留各自许可；该示例里的 Noto 字体按 SIL Open Font License 1.1 授权，许可文本随字体一起分发。

### 7.3 仓库结构

| 路径 | 内容 |
|---|---|
| `tex/latex/xenomath/xenomath.sty` | 宏包 |
| `tex/latex/xenomath/xenomath-runtime.lua` | 回退引擎 |
| `doc/manual.md` | 本手册（英文） |
| `doc/manual.zh-CN.md` | 本手册（中文） |
| `examples/` | 独立示例文档 |
| `LICENSE` | CC0 1.0 |

`tex/latex/xenomath/` 下的两个文件就是宏包的全部；其余是示例与文档。

---

## 8. 疑难排查

**1. 某个字符什么都不显示，日志里是 `Missing character`。**
链上没有字体含这个字形。先检查链：衬线字符不能由 `[sans]` 注册的字体来补，`\mathsf{ℵ}` 除非有 sans 字体含 `ℵ`，否则一直缺字（§1.3）。把含该字符的字体注册到正确的一边。字符若是数学字体已有字母的斜体或粗体形式，设一个搭档就能取到真样式（§4.3）。

**2. `\registerfont` 报错。**
- `can't tell whether 'X' is a serif, a sans or a monospaced font`：补上 `[serif]`、`[sans]` 或 `[mono]`。
- `font 'X' not found`：字体未安装，或 `path=` / 文件名写错。家族名与 `path=`、`italicfont=`、`boldfont=`、`bolditalicfont=` 合用的情况，请改按自己的名字注册具体成员。
- `[mono]` 配家族名：直接注册等宽的那个成员（例如 `DejaVu Sans Mono`）。

**3. 加载顺序相关报错。**
- `\usepackage{xenomath} must be loaded before \setmathfont`：把 `\usepackage` 行往上挪（§2.1）。
- 关于正文里 `\setmathfont` 的警告：数学字体派生的族在 `\begin{document}` 建好，之后不重建；把调用挪到导言区。

**4. `Out of math families`。**
LuaTeX 有 256 个数学族，xenomath 为每个注册字体、每个 `range=` 字体都要建几个族。少注册一些字体，或少给一些 `range=` 字体。这个错误故意中断编译：继续下去会破坏不相干的数学字母表。

**5. `\setcompanion` 报错。**
- 只能在导言区使用。
- 非法组合：`scale=` 只能配 `target=sf` 或 `target=tt`；`fallback` 不能与 `route=` 合用；`target=tt` 没有 `route=text`，也没有 `fallback`。
- 字体名未安装会报错，且不做任何改动。

**6. 预期内的警告。**
- unicode-math：`I am trying to set up alphabet "sfup/"0400-"04FF" but there are no configuration settings for it`——xenomath 自己处理该 range（§4.4.5）。
- `native-style` 下的 `range=sf` 与全大写文字名：保留 unicode-math 的原义，并给警告。
- 默认兜底字体缺失：一条警告，该链没有最终兜底（§4.2）。
- STIX 缺失：`\mathscr` 用数学字体自己的花体字母（§6）。

**7. 引擎与非数学内容。**
xenomath 只支持 LuaLaTeX；用 pdfLaTeX 或 XeLaTeX 编译会失败。它在正文模式里什么都不做。公式里的 CJK 请加载 `ctex` 或 `luatexja`，按没有本宏包时的做法处理；CJK 不在 xenomath 的范围内。

**8. “正体 x、斜体 x 或斜体数字怎么排？”**
用语义就是所需样式的命令：正体用 `\mathrm{x}`，斜体用 `\mathit{x}`，粗正体用 `\mathbf{x}`，粗斜体用 `\mathbfit{x}`。裸打数字是正体；`\mathit{1}` 是斜体数字。见 §3。

---

## 附录 A：命令速查

| 命令 | 样式 | 链 | 默认路线 | 第 1 级优先 | 章节 |
|---|---|---|---|---|---|
| 裸打 | 斜体（按 `math-style`） | 衬线 | — | 搭档的真斜体 → 数学字体斜切 → 搭档斜切 | §3.2 |
| `\mathit` | 斜体 | 衬线 | `sym` | 同裸打 | §3.2 |
| `\mathrm` | 正体 | 衬线 | `sym` | 当前字体 → 搭档 | §3.3 |
| `\mathbf` | 粗正体 | 衬线 | `sym` | 真粗体（当前字体 → 搭档） → 合成粗 | §3.3 |
| `\mathbfit` | 粗斜体 | 衬线 | `sym` | 真粗斜体 → 真斜体 + 合成粗 → 真粗体 + 合成斜 → 两者合成 | §3.4 |
| `\mathsf` | 正体 sans | sans | `sym` | sans 搭档（真字形优先） → 风格后备 | §3.5 |
| `\mathsfup` | 正体 sans | sans | `mathsf=` | 同 `\mathsf` | §3.5 |
| `\mathsfit` | 斜体 sans | sans | `sym` | 同 `\mathsf` | §3.5 |
| `\mathbfsf` | 粗正体 sans | sans | `sym` | 同 `\mathsf` | §3.5 |
| `\mathbfsfup` | 粗正体 sans | sans | `mathbfsf=` | 同 `\mathsf` | §3.5 |
| `\mathbfsfit` | 粗斜体 sans | sans | `sym` | 同 `\mathsf` | §3.5 |
| `\mathtt` | 正体等宽 | 等宽 | `sym` | 数学字体的等宽成员 | §3.6 |
| `\sym...` | 同名命令的样式 | 同名命令的链 | 永远 `sym` | 同对应命令 | §3.7 |

## 附录 B：术语表

- **搭档（companion）**：数学字体设计者与之配对的同族正文字体；text 路线下方向相反。当前字体缺字符或缺真样式时先查它。
- **当前字体（font in use）**：本该排这个字符的字体：`sym` 模式下是数学字体，`text` 模式下是 text 路线字体；`range=` 覆盖的字符则以 range 字体为准。
- **第 1 级 / 第 2 级 / 第 3 级（level 1 / level 2 / level 3）**：查找的三级——当前字体及其搭档；你注册的字体；最终兜底。
- **真字形与合成（real vs synthesised）**：真字形是字体真正含有的字面（真斜体、真粗体）；合成样式由真字面斜切或加粗得到。
- **注册链（registered chain）**：用 `\registerfont` 加入的字体列表，按注册顺序排列（受 `fallback-priority` 影响）。
- **最终兜底（final fallback）**：每条链最后兜底的槽位，永远最后查。
- **风格后备（style backup）**：当前字体没有已知搭档、你也没指定时的表外替补；只改变字体已有字符的样式，从不补缺字。
- **range 字体（range font）**：用 `\setmathfont[range=...]` 按一组字符或某个样式指定的字体；对这些字符而言它成为当前字体。
- **`sym` / `text` 路线（route）**：命令用的是数学字体的字母表还是 text 路线字体。xenomath 里多数命令默认 `sym`。
