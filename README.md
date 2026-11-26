# xenomath

English | [中文](README.zh-CN.md)

**Math-mode fallback for rare and extended Unicode characters.**

`xenomath` is a LuaLaTeX package for formulas that need characters your math
font does not have — Coptic, Cherokee, Vai, Linear A, archaic Greek, Cyrillic,
extended Latin, and more. Type the character and xenomath finds a font that has
it, in the style the command asks for: italic for a bare variable, bold upright
inside `\mathbf`, upright for `\mathrm`, and so on. If no font in the fallback
chain has the glyph, the character is left out and TeX logs a `Missing
character` warning.

It only touches math mode. It does not choose your main font or your math font,
does not load CJK support and provides no text-mode features; those remain your
document's business.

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

Greek, Cyrillic, Coptic and Cherokee above need no setup: the package registers
a broad-coverage New Computer Modern final fallback by default (those fonts come
from the `newcomputermodern` package; xenomath itself bundles no fonts). If those
fonts are not installed, the package warns and runs without that final fallback.

## Install

Requires LuaLaTeX and a LaTeX kernel from 2022-06-01 or later (TeX Live 2022 or
a current MiKTeX). `fontspec` and `unicode-math` are loaded by the package; load
them yourself if you want to pass options to them.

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

Check that `kpsewhich xenomath.sty` points inside the repository. `range=` script
names (`range=Greek`, `range=cherokee`, …) also need the `unicode-data` package,
which both distributions install with the rest. Overleaf needs the files inside
the project itself — see [Deployment](doc/manual.md#7-deployment).

## Quick start

1. **Load order.** Put `\usepackage{xenomath}` after `fontspec`/`unicode-math`
   and before the first `\setmathfont`. If you reverse it, compilation stops
   with an error that tells you what to move.
2. **Add fonts.** Without a key, `\registerfont{X}` works out whether X is a
   serif, sans or monospaced font. Say which fallback chain it should serve with
   `[serif]`, `[sans]` or `[mono]` (any combination). Fonts shipped inside your
   project load with `[path=./fonts/]`.
3. **Three chains, no sharing.** Bare characters, `\mathit`, `\mathrm`,
   `\mathbf` and `\mathbfit` use the serif chain; `\mathsf` and friends use the
   sans chain; `\mathtt` uses the monospaced chain. A chain never borrows a
   glyph from another one (the sans and monospaced chains cover letters and
   digits; symbols stay in the math font).
4. **What changes by default.** Bare letters are italic, `\mathbf` is bold
   upright, `\mathsf` is upright sans, `\mathit{1}` is an italic digit, and
   `\mathscr`/`\mathcal` get a default font. `\usepackage[native-style]{xenomath}`
   turns all of that off and keeps the fallback.

None of this touches your text: only formulas are affected.

## Examples

Each directory under `examples/` holds standalone documents that explain
themselves; compile them with `lualatex` from their own directory. The first
lines of each file list the fonts it needs. All of them use fonts from the TeX
distribution, except where noted.

| Directory | Shows |
|---|---|
| `minimal/` | the smallest setup: nothing configured, the default final fallback at work |
| `before-after/` | the same formulas without and with xenomath (two files) |
| `styles/` | every style command on the same characters, with where each glyph comes from |
| `fallback-levels/` | the three levels, `\registerfont` and its chain keys; needs Windows fonts (Cambria Math, Gadugi) and Noto Sans Vai |
| `per-character-fonts/` | `range=`: script names, style prefixes, code points; needs two Noto fonts |
| `text-route/` | the `sym` and `text` routes, `\setmathrm`, `\setcompanion` |
| `package-options/` | `fallback-priority` (three files) and `native-style` (two files) side by side |
| `custom-mathscr/` | replacing the default `\mathscr` and `\mathcal` |
| `bundled-overleaf/` | a self-contained project with its own fonts, ready for Overleaf |

## Documentation

The full manual is [`doc/manual.md`](doc/manual.md):

- [Concepts](doc/manual.md#1-concepts) — what the package does, the three-level
  search, the three chains
- [Commands](doc/manual.md#3-commands) — every math command and what it produces
- [Fonts](doc/manual.md#4-fonts) — `\registerfont`, `\setcompanion`, `range=`
- [Package options](doc/manual.md#5-package-options) — `fallback-priority`,
  `native-style`
- [Troubleshooting](doc/manual.md#8-troubleshooting) — missing characters and
  error messages

## License

Package code, documentation and examples are dedicated to the public domain under
**CC0 1.0** (see `LICENSE`). You may use, modify, redistribute and sell them
without asking and without attribution.

The Noto fonts in `examples/bundled-overleaf/notation/fonts/` remain under the
SIL Open Font License 1.1 (see the `OFL.txt` there). Fonts you register yourself
keep their own license.
