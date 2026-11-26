# xenomath

[English](README.md) | 中文

**数学模式下的罕见与扩展 Unicode 字符回退。**

`xenomath` 是 LuaLaTeX 宏包，用于公式里出现数学字体没有的字符——科普特文、切罗基文、瓦伊文、线形文字 A、古体希腊文、西里尔文、拉丁扩展等。打出字符即可，xenomath 会找一个含它的字体，按命令要求的样式排出来：裸变量用斜体，`\mathbf` 里用粗正体，`\mathrm` 用正体，依此类推。回退链上没有字体含这个字形时，字符就空着，TeX 记录一条 `Missing character` 警告。

它只管数学模式：不替你选正文主字体与数学字体，不加载 CJK 支持，也不提供正文功能；这些仍归你的文档管。

![同一组公式：只用 unicode-math（左）与加载 xenomath（右）](doc/images/before-after.png)

*同一组公式、同一套字体，不加载与加载 xenomath 各编一次（[`examples/before-after/`](examples/before-after/)）。左边的空格是 TeX 排不出来的字符。*

```latex
\documentclass{article}
\usepackage{fontspec}
\usepackage{unicode-math}
\usepackage{xenomath}          % must come before \setmathfont
\setmainfont{Latin Modern Roman}
\setmathfont{Latin Modern Math}

\begin{document}
\[
  \alpha \quad т \quad Ϩ \quad Ꭲ
\]
\end{document}
```

上面用到的希腊文、西里尔文、科普特文、切罗基文都无需配置：宏包默认注册覆盖面很广的 New Computer Modern 作为最终兜底（这些字体来自 `newcomputermodern` 宏包，xenomath 本身不带任何字体）。这些字体没装时，宏包给出警告，照常编译，只是没有这个最终兜底。

## 安装

要求 LuaLaTeX 和 2022-06-01 或更新的 LaTeX 内核（TeX Live 2022，或较新的 MiKTeX）。`fontspec` 与 `unicode-math` 由宏包加载；要给它们传选项时，请自行加载。

```sh
# MiKTeX: register this repository as a TeX root
initexmf --register-root="<path>/xenomath"
initexmf --update-fndb
luaotfload-tool --update

# TeX Live: copy tex/latex/xenomath/ to <TEXMF>/tex/latex/xenomath/
# (for example under TEXMFHOME, usually ~/texmf), then
mktexlsr
luaotfload-tool --update
```

确认 `kpsewhich xenomath.sty` 指向仓库内部。`range=` 的文字名（`range=Greek`、`range=cherokee` 等）还需要 `unicode-data` 宏包，两个发行版都随其余组件一并安装。Overleaf 需要把文件放进项目本身——见[部署](doc/manual.zh-CN.md#7-部署)。

## 快速上手

1. **加载顺序。** 把 `\usepackage{xenomath}` 放在 `fontspec` / `unicode-math` 之后、第一个 `\setmathfont` 之前。顺序颠倒时，编译会停下并报错，告诉你该移动哪一行。
2. **添加字体。** 不写键时，`\registerfont{X}` 会判断 X 是衬线、sans 还是等宽字体。用 `[serif]`、`[sans]` 或 `[mono]`（可任意组合）说明它服务哪条回退链。项目自带的字体用 `[path=./fonts/]` 加载。
3. **三条链，互不借用。** 裸字符、`\mathit`、`\mathrm`、`\mathbf`、`\mathbfit` 走衬线链；`\mathsf` 等走 sans 链；`\mathtt` 走等宽链。一条链不会向另一条借字形（sans 链与等宽链只管字母和数字，符号留在数学字体里）。
4. **默认会改动什么。** 裸打字母是斜体，`\mathbf` 是粗正体，`\mathsf` 是正体 sans，`\mathit{1}` 是斜体数字，`\mathscr` / `\mathcal` 有默认字体。`\usepackage[native-style]{xenomath}` 把这些全部关掉，只留回退。

以上都不碰正文：只影响公式。

## 示例

`examples/` 下每个目录里是能独立编译、自带讲解的文档（英文），每个文件旁边放着编好的 PDF；要重新编译，在各自目录里运行 `lualatex`。每个文件开头几行列出所需字体；除表中注明的以外，都只用 TeX 发行版自带的字体。

| 目录 | 演示 | PDF |
|---|---|---|
| `minimal/` | 最小配置：什么都不配，默认最终兜底起作用 | [main](examples/minimal/main.pdf) |
| `before-after/` | 同一组公式，不加载与加载 xenomath 对比（两份文件） | [without](examples/before-after/without-xenomath.pdf) · [with](examples/before-after/with-xenomath.pdf) |
| `styles/` | 同一组字符在各样式命令下的结果，并注明每个字形来自哪里 | [main](examples/styles/main.pdf) |
| `fallback-levels/` | 三级查找、`\registerfont` 与选链的键；需要 Windows 字体（Cambria Math、Gadugi）和 Noto Sans Vai | [main](examples/fallback-levels/main.pdf) |
| `per-character-fonts/` | `range=`：文字名、样式前缀、码位；需要两款 Noto 字体 | [main](examples/per-character-fonts/main.pdf) |
| `text-route/` | `sym` 与 `text` 两种路线、`\setmathrm`、`\setcompanion` | [main](examples/text-route/main.pdf) |
| `package-options/` | `fallback-priority`（三份）与 `native-style`（两份）对照 | [default](examples/package-options/default.pdf) · [registry-chain](examples/package-options/registry-chain.pdf) · [true-design](examples/package-options/true-design.pdf) · [xenomath-style](examples/package-options/xenomath-style.pdf) · [native-style](examples/package-options/native-style.pdf) |
| `custom-mathscr/` | 换掉默认的 `\mathscr` 与 `\mathcal` | [main](examples/custom-mathscr/main.pdf) |
| `bundled-overleaf/` | 自带字体的自包含项目，可直接上传 Overleaf | [main](examples/bundled-overleaf/main.pdf) |

![同一组字符在各衬线命令下的结果](doc/images/styles-serif.png)

*出自 [`examples/styles/`](examples/styles/main.pdf)：Latin Modern Math，没有注册字体。每格给出字形、所在级别（L1、L3）和来源字体；图例以及 sans 与等宽那张表见 PDF。*

## 文档

完整手册在 [`doc/manual.zh-CN.md`](doc/manual.zh-CN.md)：

- [概念](doc/manual.zh-CN.md#1-概念)——宏包做什么，三级查找，三条链
- [命令](doc/manual.zh-CN.md#3-命令)——每个数学命令及其产出
- [字体](doc/manual.zh-CN.md#4-字体)——`\registerfont`、`\setcompanion`、`range=`
- [宏包选项](doc/manual.zh-CN.md#5-宏包选项)——`fallback-priority`、`native-style`
- [疑难排查](doc/manual.zh-CN.md#8-疑难排查)——缺字与报错信息

## 许可

宏包代码、文档与示例按 **CC0 1.0** 放弃版权、献给公有领域（见 `LICENSE`）。可任意使用、修改、再分发与出售，无需询问，无需署名。

`examples/bundled-overleaf/notation/fonts/` 里的 Noto 字体仍按 SIL Open Font License 1.1 授权（见该目录下的 `OFL.txt`）。你自己注册的字体保留各自许可。
