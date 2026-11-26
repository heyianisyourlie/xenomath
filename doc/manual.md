# xenomath manual

English | [中文](manual.zh-CN.md)

This is the complete reference for **xenomath**, a LuaLaTeX package that adds a
fallback mechanism for Unicode characters that your math font does not contain.
It assumes you know LaTeX, `fontspec` and `unicode-math`; it explains everything
that is specific to this package.

If you have not installed xenomath yet, start with the README in the repository
root, which also contains a minimal working example.

## Contents

1. [Concepts](#1-concepts)
2. [Loading, order and switches](#2-loading-order-and-switches)
3. [Commands](#3-commands)
4. [Fonts](#4-fonts)
5. [Package options](#5-package-options)
6. [Script and calligraphic letters](#6-script-and-calligraphic-letters)
7. [Deployment](#7-deployment)
8. [Troubleshooting](#8-troubleshooting)

[Appendix A: command quick reference](#appendix-a-command-quick-reference) ·
[Appendix B: glossary](#appendix-b-glossary)

---

## 1. Concepts

### 1.1 What xenomath does and does not do

xenomath does two things, both in math mode only:

- **Fallback.** When a character your math font does not have appears in a
  formula, xenomath searches for a font that has it and typesets it there. The
  search has three levels (below), and the character keeps the style that the
  command asks for: italic for a bare variable, bold upright inside `\mathbf`,
  upright sans inside `\mathsf`, and so on.
- **A small set of style corrections** that unicode-math leaves to the document.
  By default it makes bare letters italic (including capital Greek), keeps
  `\mathbf` bold upright, keeps `\mathsf` upright sans, makes `\mathit{1}` an
  italic digit, and gives `\mathscr` and `\mathcal` a usable default font. All of
  these are described in §1.4 and can be turned off together with the
  `native-style` option (§5.2).

It does **not**:

| You might expect it to… | Reality |
|---|---|
| choose a main font or a math font | you choose them; xenomath only adds fallback on top |
| fix characters in running text | text mode is untouched; that is your text font's job |
| provide CJK support | no; CJK in formulas is outside its scope |
| ship rare-script fonts | no font files are bundled; you install or register them |

The package relies on unicode-math's routing: whatever unicode-math can already
typeset is left alone, except where a style correction above applies. In
`native-style` mode even those corrections are dropped and only the fallback
remains.

### 1.2 The three-level search

For every character that the font in use cannot supply, xenomath searches:

1. **Level 1 — the font in use and its companion.** The font in use is your
   math font (in `sym` mode), the text-route font (`text` mode), or a font given
   with `\setmathfont[range=...]`. Its companion is the same-family text font
   that the font's designer pairs with it (Latin Modern Math → Latin Modern
   Roman, Cambria Math → Cambria). The character is taken from one of their real
   faces, or from a slant or a bold synthesised on top of a real face.
   Which of the two comes first depends on the command and on which has a real
   design: bare letters and `\mathit` prefer the companion's real italic,
   `\mathrm` starts with the font itself, `\mathbf` interleaves them by quality.
   §3 gives the order for each command.
2. **Level 2 — the fonts you registered** with `\registerfont` (§4.1). By
   default every font's real design is tried before any synthesised one, across
   all registered fonts; the `fallback-priority` option (§5.1) changes that.
3. **Level 3 — the final fallback** (§4.2), always tried last regardless of when
   it was registered.

If no font has the character, it is reported as a missing character (TeX's
`Missing character` warning) and is not silently borrowed from another chain.
The one exception is `native-style`, which keeps unicode-math's own choices
(§5.2).

A few examples with Latin Modern Math, nothing registered and the default final
fallback:

| Input | Where it comes from | Why |
|---|---|---|
| `α` | level 1, Latin Modern Math | the math font has the italic alphabet |
| `\mathit{1}` | level 1, Latin Modern Roman Italic (the companion) | the math font has no italic digits; its companion has a real one |
| `т` (Cyrillic) | level 3, New Computer Modern Italic | neither the math font nor its companion has it, and nothing is registered |
| `ꗓ` (Vai) | missing; level 2 once you add `\registerfont[serif]{Noto Sans Vai}` | the final fallback has no Vai |

![Samples from each of the three levels, with the font each came from](images/fallback-levels.png)

*From [`examples/fallback-levels/`](../examples/fallback-levels/main.pdf): Cambria
Math as the math font, Noto Sans Vai and Gadugi registered, the monospaced final
fallback replaced by DejaVu Sans Mono.*

### 1.3 Three chains: serif, sans and mono

The fallback fonts are kept in three separate chains. The chain is chosen by the
command, not by the font:

| Chain | Commands | Contents |
|---|---|---|
| serif | bare characters, `\mathit`, `\mathrm`, `\mathbf`, `\mathbfit` | ordinary math letters |
| sans | `\mathsf`, `\mathsfup`, `\mathsfit`, `\mathbfsf`, `\mathbfsfup`, `\mathbfsfit` | sans-serif letters |
| mono | `\mathtt` (and `\symtt`) | monospaced letters |

A chain never borrows a glyph from another chain. If the sans chain has no font
with `ℵ`, then `\mathsf{ℵ}` is missing even when the serif chain could supply it.
The same holds for `\mathtt`.

Two qualifications:

- The sans and mono chains cover **letters and digits only**. Other characters
  (`∂`, `∇`, operators, punctuation) are not sans- or mono-styled by Unicode;
  they stay in the math font, exactly as with plain unicode-math.
- With `native-style`, unicode-math's own choice is kept. A character that
  unicode-math knows but has no sans form for (for example `ϝ`) keeps its
  ordinary serif glyph inside a sans command, and a non-letter in the text route
  of `\mathtt` may come from the serif chain. This is deliberate: the option
  promises unicode-math's behavior, not the package's.

A registration key such as `[serif]` says which chain a font should **serve**,
not what the font is. `\registerfont[serif]{Noto Sans Vai}` is legal and is how
you let bare Vai characters use a sans-only font.

![The sans and monospaced commands on the same characters](images/styles-sans-mono.png)

*From [`examples/styles/`](../examples/styles/main.pdf): Latin Modern Math with
nothing registered. `ℵ` is printed by the serif chain but is missing here, since
no font in the sans or mono chain has it; `∂` is a symbol and stays in the math
font.*

### 1.4 What the package sets for you

The table lists every default that changes what your document produces. The
`native-style` option drops all the style rows at once and keeps the fallback.

| Setting | Default | Change or undo with |
|---|---|---|
| `normal-style` | `ISO`: bare capital Greek is italic (lowercase Greek and Latin already were) | `\usepackage[math-style=...]{unicode-math}` or `\unimathsetup` (§2.4) |
| `mathrm`, `mathit`, `mathbf`, `mathsf`, `mathtt` | `sym`: the math font's alphabets, not the text fonts | `\unimathsetup{...=text}` |
| `\mathbf` | always bold upright, whatever `bold-style=` says | `native-style`, or write `\mathbfit` for bold italic |
| `\mathsf`, `\mathbfsf` | always upright sans, whatever `sans-style=` says | `native-style` |
| `\mathit` digits | italic, borrowed from the math font's companion | `native-style` |
| `\mathbfit`, `\mathsfit`, `\mathbfsf`, `\mathbfsfit` | `sym` (these switches are added by xenomath) | `\unimathsetup{...=text}` |
| `\mathscr` | STIX (a warning and no change if STIX is absent) | declare your own (§6) |
| `\mathcal` | classic `cmsy`, A–Z only | declare your own (§6) |
| final fallback | New Computer Modern for serif (plus New Computer Modern Math for a few symbols), New Computer Modern Sans for sans, New Computer Modern Mono for mono | `\registerfont[final-fallback]...` (§4.2) |

---

## 2. Loading, order and switches

### 2.1 Load order

`fontspec` and `unicode-math` come first, then xenomath, then `\setmathfont`:

```latex
\usepackage{fontspec}
\usepackage{unicode-math}
\usepackage{xenomath}       % before the first \setmathfont
\setmainfont{Latin Modern Roman}
\setmathfont{Latin Modern Math}
```

The order matters because xenomath has to see your math font being set in order
to build the fonts it derives from it. If you call `\setmathfont` first,
compilation stops with:

```
! Package xenomath Error: \usepackage{xenomath} must be loaded before \setmathfont.
```

Setting your **main** font before or after xenomath is free; only the math font
order is fixed.

`\setmathfont` inside the document body is allowed but gives a warning: the
families derived from the math font are built at `\begin{document}` and are not
rebuilt afterwards. Put math font settings in the preamble.

### 2.2 What xenomath loads itself

xenomath loads `amsmath`, `fontspec`, `unicode-math` and `keyval`. You may load
`fontspec` and `unicode-math` yourself — and you should, if you want to pass
options to them, because package options have to be given on their own
`\usepackage` lines before xenomath is loaded.

It needs a LaTeX kernel from 2022-06-01 or later (TeX Live 2022 or a current
MiKTeX). Older distributions stop with a version request from the package rather
than a series of unrelated errors later.

### 2.3 Package options

xenomath has exactly two package options, both read at load time:

```latex
\usepackage[fallback-priority=true-design]{xenomath}
\usepackage[native-style]{xenomath}
```

`fallback-priority` is described in §5.1, `native-style` in §5.2. An unknown
option produces a warning and is otherwise ignored. There are no font options:
fonts are always set with `\registerfont` and `\setcompanion`, never as package
options.

### 2.4 Where to put `\unimathsetup`

unicode-math's own switches (`math-style=`, `bold-style=`, `sans-style=`,
`mathrm=text`, …) can be given in three places. They are not equivalent:

| Placement | What happens |
|---|---|
| as a unicode-math package option, e.g. `\usepackage[math-style=upright]{unicode-math}` | always works: xenomath replays these options after setting its own defaults, so your choice wins |
| `\unimathsetup{...}` **after** `\usepackage{xenomath}` | always works |
| `\unimathsetup{...}` **between** unicode-math and xenomath | only partly: a style that differs from unicode-math's built-in `TeX` state survives (`upright`, `french`, `literal`; `ISO` is what xenomath sets anyway), but `math-style=TeX` and `normal-style=TeX` cannot be told apart from "nothing was set", so the normal style is replaced by ISO (their `bold-style`/`sans-style` parts still apply). Switches such as `mathrm=text` are reset to `sym`. |

This is the one place where "it looks like it should work" is misleading. The
following is **wrong** if you want TeX's capital Greek upright:

```latex
\usepackage{unicode-math}
\unimathsetup{math-style=TeX}   % looks right, is silently replaced by ISO
\usepackage{xenomath}
```

The result is that a bare `Γ` is italic (ISO), not upright. Use either of these
instead:

```latex
\usepackage[math-style=TeX]{unicode-math}
\usepackage{xenomath}
```

```latex
\usepackage{unicode-math}
\usepackage{xenomath}
\unimathsetup{math-style=TeX}
```

Like unicode-math itself, a style set **after** `\setmathfont` has no effect on
the math font's alphabet. Set it before `\setmathfont`.

xenomath's own switches — `mathbfit=`, `mathsfit=`, `mathbfsf=`, `mathbfsfit=` —
must come after `\usepackage{xenomath}`, and cannot be given as unicode-math
package options (unicode-math does not know them). They can be combined with
unicode-math's keys in one call:

```latex
\unimathsetup{mathbf=text, mathbfit=text}
```

---

## 3. Commands

### 3.1 Overview

| Command | Style it gives | Chain | Default route | Route changed by |
|---|---|---|---|---|
| bare characters | italic (your `math-style`) | serif | — | `math-style` |
| `\mathit` | italic | serif | `sym` | `mathit=` |
| `\mathrm` | upright | serif | `sym` | `mathrm=` |
| `\mathbf` | bold upright | serif | `sym` | `mathbf=` |
| `\mathbfit` | bold italic | serif | `sym` | `mathbfit=` (added by xenomath) |
| `\mathsf` | upright sans | sans | `sym` | `mathsf=` |
| `\mathsfup` | upright sans | sans | follows `mathsf=` | `mathsf=` |
| `\mathsfit` | italic sans | sans | `sym` | `mathsfit=` (added by xenomath) |
| `\mathbfsf` | bold upright sans | sans | `sym` | `mathbfsf=` (added by xenomath) |
| `\mathbfsfup` | bold upright sans | sans | follows `mathbfsf=` | `mathbfsf=` |
| `\mathbfsfit` | bold italic sans | sans | `sym` | `mathbfsfit=` (added by xenomath) |
| `\mathtt` | upright monospaced | mono | `sym` | `mathtt=` |
| `\sym...` forms | as their command | as their command | always `sym` | — |

`sym` means "the math font and its companion"; `text` means "the text-route
font" (the font of `\setmathrm` for `\mathrm`, else the main font; `\setmathsf`
for sans; `\setmonofont` for mono). The switches are unicode-math's keys; set
them with `\unimathsetup` as described in §2.4. xenomath sets all five of
unicode-math's keys to `sym` and its own four to `sym` as well.

![The serif commands on the same characters](images/styles-serif.png)

*From [`examples/styles/`](../examples/styles/main.pdf): Latin Modern Math with
nothing registered. Each cell gives the glyph, its level and its font (LMR =
Latin Modern Roman, LMM = Latin Modern Math, NCM = New Computer Modern; -I, -B,
-BI = italic, bold, bold italic; +sl, +bd, +sb = synthesised slant, bold, both).*

### 3.2 Bare characters and `\mathit`

A bare letter is an italic variable. xenomath sets unicode-math's
`normal-style=ISO`, so this includes capital Greek; lowercase Greek and Latin
were italic under unicode-math's built-in `TeX` style already. Characters from
scripts unicode-math does not know at all (Cyrillic, Cherokee, Coptic, …) are
not routed by unicode-math; xenomath finds them and sets them as italic
variables.

**Your `math-style` still wins.** With `math-style=upright`, `french`,
`literal` or `TeX`, the letters that style keeps upright are not forced italic:
they are found upright through the same search as `\mathrm`. Characters from
scripts unicode-math does not know follow the Latin rule — with `french`, a bare
`ж` is italic and `Ж` is upright. Set `math-style=TeX` as described in §2.4;
writing it between the two packages does not work.

**`\mathit`** in the default `sym` mode is identical to bare characters: same
fallback search, same italic. Two details:

- Digits are the exception. A bare `1` is upright, while `\mathit{1}` is an
  italic digit taken from the math font's companion (Latin Modern Math →
  Latin Modern Roman Italic). Unicode has no mathematical italic digits, so the
  digit is borrowed from a text font.
- In `text` mode (`\unimathsetup{mathit=text}`), `\mathit` uses the text-route
  font's italic instead: the font of `\setmathrm`, else the main font.

`\symit` behaves like `\mathit` in the default mode; the `\sym...` forms always
stay on the math side (§3.7).

```latex
\[
  α \quad Γ \quad \mathit{α} \quad \mathit{1} \quad \mathrm{α}
\]
```

If no font in the chain has the character, it is left missing.

### 3.3 `\mathrm` and `\mathbf`

These two never go through the italic logic. Both start with the font in use
(the math font in `sym`, the text-route font in `text`), then its companion,
then the registered chain, then the final fallback.

- **`\mathrm`** is upright. In `sym` mode it first uses the math font's own
  upright alphabet; if that lacks the character, it uses the companion's
  upright face, then your registered upright fonts, then the final fallback.
- **`\mathbf`** is bold upright, whatever `bold-style=` says. Its search ranks
  by quality: the font's real bold, the companion's real bold, a bold
  synthesised on the font, a bold synthesised on the companion, then the
  registered chain (all real bold first, then synthesised), then the final
  fallback. A bold synthesised in the same family deliberately beats a real bold
  from another family; this is a design choice, not a bug. `fallback-priority`
  (§5.1) changes the cross-family order.

Neither uses your main text font unless it is switched to the text route. In the
text route, font options that you gave to `\setmainfont` or `\setmathrm` — for
example `BoldItalicFont=` or `Path=` — are kept.

`\symup` and `\symbf` always take the `sym` route, even when `mathrm=text` or
`mathbf=text` is set.

### 3.4 `\mathbfit`

unicode-math has no `sym`/`text` switch for `\mathbfit`: it is always the math
font's bold-italic alphabet. xenomath adds a switch with the same syntax as the
others:

```latex
\unimathsetup{mathbfit=sym}    % default
\unimathsetup{mathbfit=text}   % the text-route font's bold italic
```

In `sym` mode some characters are not simply taken from the math font's
bold-italic alphabet: capital Greek, digamma and the Hebrew letter symbols
ℵ ℶ ℷ ℸ (all handled as for bare letters), ordinary letters such as `ð` or `Ƶ`
that have no bold-italic code point, and all digits. They are searched for in this
quality order: a real bold italic, a real italic with a synthesised bold, a real
bold with a synthesised slant, and finally a fully synthesised bold italic. The
companion's real faces are preferred where they exist, and a real design always
beats a synthesised one. Digits are rescued in the same search, so a digit may
end up synthesised when no real bold italic digit exists.

In `text` mode the faces come from the text-route font exactly as you set it up
(`BoldItalicFont=`, `Path=` and other options are kept). A style added to a
character that a `range=` font holds stays inside that font's family.

`\symbfit` always takes the `sym` route, even when `mathbfit=text`.

### 3.5 The sans commands

The sans family mirrors the serif family; `\mathsfup` and `\mathbfsfup` are
alternate spellings of `\mathsf` and `\mathbfsf`.

| Sans | Serif counterpart | Style |
|---|---|---|
| `\mathsf` | `\mathrm` | upright sans |
| `\mathsfup` | `\mathrm` | upright sans (the upright spelling) |
| `\mathsfit` | `\mathit` | italic sans |
| `\mathbfsf` | `\mathbf` | bold upright sans |
| `\mathbfsfup` | `\mathbf` | bold upright sans (the upright spelling) |
| `\mathbfsfit` | `\mathbfit` | bold italic sans |

Each has a `sym`/`text` switch, all defaulting to `sym`. `\mathsf` and
`\mathsfup` follow unicode-math's `mathsf=`; `\mathsfit`, `\mathbfsf`,
`\mathbfsfup` and `\mathbfsfit` follow xenomath's keys of the same name:

```latex
\unimathsetup{mathsf=text}
\unimathsetup{mathsfit=text, mathbfsf=text, mathbfsfit=text}
```

- **`sym`**: the math font's sans letters come first. Unicode defines only part
  of the sans alphabet — Latin in the four styles, digits in the upright and bold
  styles only, and Greek only in the bold styles — so everything else comes from
  the math font's official sans companion (Latin Modern Math → Latin Modern Sans,
  TeX Gyre Termes Math → TeX Gyre Heros, …; the full list is in §4.5), then from
  fonts you registered to the sans chain, then from the sans final fallback (New
  Computer Modern Sans by default).
  A math font without a known sans companion gets a *style backup* instead: New
  Computer Modern Sans fills level 1, but only for characters the math font
  itself has (so `\mathsfit{1}` can get a real italic 1). Characters the math
  font lacks skip the backup and go to level 2.
- **`text`**: `\setmathsf`'s font, else the document's sans font
  (`\setsansfont`), in the matching face; your font options are kept.

`\mathsf` is always upright sans and `\mathbfsf` always bold upright sans,
whatever `sans-style=` says; for italic, write `\mathsfit` or `\mathbfsfit`.

The sans chain covers letters and digits only. A character such as `∂`, `∇` or
`ℏ`, or an operator or punctuation mark, stays in the math font; it is not
filled from a sans font. And sans never falls back to serif: if neither the
companion, your sans registrations nor the sans final fallback has a letter, it
is missing. (With `native-style`, unicode-math's own choice is kept: `ϝ` in
`\mathsf` stays serif because unicode-math knows it but has no sans form.)

### 3.6 `\mathtt`

`\mathtt` is always monospaced upright and has its own chain. xenomath sets
`mathtt=sym` by default (unicode-math's default is `text`):

```latex
\unimathsetup{mathtt=text}   % the text monospaced font, as in plain unicode-math
```

- **`sym`**: the math font's monospaced letters and digits; then the math font's
  own monospaced family member (Latin Modern Math → Latin Modern Mono, TeX Gyre
  Termes Math → TeX Gyre Cursor, …; full list in §4.5); then fonts registered
  with `[mono]`; then the mono final fallback (New Computer Modern Mono by
  default). Math fonts with no known monospaced member skip that step.
- **`text`**: `\setmonofont`'s font first; what it lacks goes to your `[mono]`
  fonts and the mono final fallback.

Only letters and digits are routed to the mono chain. Everything else is
typeset as ordinary math (the math font's own symbol), and mono never borrows
from the serif or sans chain. With `native-style`, non-letters in the text
route may come from the serif chain, as unicode-math would do.

With `range=tt` given to a text monospaced font (for example Consolas),
`\mathtt{1}` is that font's ordinary digit 1: such fonts have no mathematical
monospace digits, and the ordinary one is the same design. See §4.4.5.

### 3.7 The `\sym...` forms

`\symrm`, `\symit`, `\symbf`, `\symbfit`, `\symsfup`, `\symsfit`, `\symbfsfup`,
`\symbfsfit` and `\symtt` always use the `sym` route, whatever the switches say.
This holds for `\symbfit` even when `mathbfit=text` and for `\symit` even when
`mathit=text`.

Use them when you want the math font's own alphabet regardless of the
document-wide switches:

```latex
\unimathsetup{mathbf=text}
$\mathbf{α}$    % text-route bold
$\symbf{α}$     % the math font's bold alphabet
```

---

## 4. Fonts

### 4.1 `\registerfont`

`\registerfont` adds a font to the fallback machinery. The syntax is

```latex
\registerfont[<mode>, <side>, <feature keys>]{<font>}
```

All optional arguments go in one bracket list. `<font>` is a font name known to
fontspec (system or TEXMF), or a file name when `path=` is given. Register fonts
in the preamble; the families derived from your math font are built at
`\begin{document}`.

#### 4.1.1 Modes

Give at most one mode:

| Mode | Effect |
|---|---|
| `add-fallback` (default) | append the font to the ordered fallback chain |
| `final-fallback` | replace the last-resort slot(s) instead; see §4.2 |

#### 4.1.2 Sides

Give any combination of sides:

| You write | Effect |
|---|---|
| `[serif]{X}` | X serves the serif chain only |
| `[sans]{X}` | X serves the sans chain only |
| `[mono]{X}` | X serves the mono chain only; one upright family is built |
| `[serif,sans]{X}` | X serves both chains (any combination of the three keys works) |
| `\registerfont{X}` | xenomath works out which side X is, puts X there and, if installed, puts X's counterpart on the other side |

The key says which chain the font should serve, not what the font is:
`\registerfont[serif]{Noto Sans Vai}` is fine and is how you let bare Vai
characters use a sans-only font.

**Without a side key** xenomath classifies the font, in this order:

1. a table of known serif/sans pairs (Latin Modern Roman ↔ Latin Modern Sans,
   New Computer Modern ↔ New Computer Modern Sans, DejaVu, Libertinus,
   Liberation, PT, IBM Plex, CMU, Source Serif/Sans, Aptos, Lucida,
   FreeSerif/FreeSans, BIZ UDMincho/UDGothic, …);
2. a short list of monospaced fonts whose files do not mark themselves as fixed
   pitch (New Computer Modern Mono, Libertinus Mono);
3. the font's own fixed-pitch flag, so `Noto Sans Mono` and `DejaVu Sans Mono`
   are mono, not sans;
4. the Noto / Source Han naming scheme (`Noto Serif X` ↔ `Noto Sans X`);
5. short lists of known serif-only and sans-only fonts;
6. the font's own OS/2 classification.

If none of these settles it, you get an error asking for `[serif]`, `[sans]` or
`[mono]`. When the font is classified, its counterpart is put on the other side
if it is installed. The rendering keys below apply to the counterpart too; the
file keys (`path=`, `italicfont=`, `boldfont=`, `bolditalicfont=`) do not.

**Family names** of known pairs work as well: `\registerfont{DejaVu}` registers
both DejaVu Serif and DejaVu Sans (`Latin Modern`, `Libertinus`, `Liberation`,
`PT`, `IBM Plex`, `CMU` likewise). Family names cannot be combined with file
keys; register the specific member by name instead. A font that is not installed
produces one clear error rather than a page of fontspec errors.

#### 4.1.3 Feature keys

| Key | Default | Effect | Also for counterpart |
|---|---|---|---|
| `italic` | auto-detect | force the font's real italic face for the italic style | yes |
| `upright` | off | never italicise: the upright face serves the upright and italic styles alike (for symbol fonts); bold is unaffected | yes |
| `fakeslant=<number>` | `0.2` | use a slanted copy with this skew instead of looking for a real italic (a real bold-italic face is still used for bold italic) | yes |
| `path=<dir>/` | — | load the font file from this directory (trailing slash required) | no |
| `italicfont=<file>` | auto-detect | explicit file for the italic face | no |
| `boldfont=<file>` | auto-detect | explicit file for the bold face | no |
| `bolditalicfont=<file>` | auto-detect | explicit file for the bold-italic face | no |
| `fakebold=<number>` | automatic | force a synthesised bold of this strength | yes |
| `nofakebold` | off | never synthesise bold; use the normal weight instead | yes |

Details:

- Italic and bold are detected at registration time, silently. If the font has a
  real italic face it is used; if it has no real bold face, xenomath looks for
  one under the font's full name (this catches fonts such as Cambria, whose
  faces live in one `.ttc`) and otherwise synthesises a bold of strength 2.
- `upright` wins over `italic` if you give both. `fakeslant=` skips the search
  for a real italic entirely.
- `fakebold=` overrides the detection and always synthesises; `nofakebold`
  disables synthesis and keeps the normal weight instead.
- The file keys are passed to fontspec as `ItalicFont=`, `BoldFont=` and
  `BoldItalicFont=`, together with `path=` when given; their values are file
  names, located by the usual fontspec rules. The rendering keys (`fakeslant=`,
  `fakebold=`) apply to the synthesised styles and are not fontspec options.

```latex
% a font from the system, used for bare/italic characters
\registerfont[serif]{Noto Serif}

% a font whose files are inside the project
\registerfont[serif, path=./fonts/, italicfont=MyFont-Italic.otf]{MyFont-Regular.otf}

% a symbol font: never slant it
\registerfont[serif, upright]{SomeSymbolFont}
```

### 4.2 The final fallback

The final fallback is level 3. There is one slot per chain:

- **serif**: New Computer Modern;
- **sans**: New Computer Modern Sans;
- **mono**: New Computer Modern Mono.

In addition, and only while the default serif fallback is in place, an extra
serif entry is registered: New Computer Modern Math. It supplies the letterlike
symbols that only math fonts carry (ℵ ℶ ℏ ℘), so that the serif fallback is
still a single family.

Each script New Computer Modern covers has real italic, bold and bold-italic
faces. The default therefore works without any registration for Greek, Cyrillic,
Hebrew, Cherokee, Coptic, Armenian and Georgian (serif), and for the sans and
monospaced commands.

How to change it:

- `\registerfont[final-fallback]{X}` replaces X's side and, if X has a
  counterpart, the other side too. A monospaced X replaces only the mono slot.
- `\registerfont[final-fallback, serif]{X}`, `[final-fallback, sans]{X}` and
  `[final-fallback, mono]{X}` replace one side only.
- `\registerfont[final-fallback]{None}` clears all three slots; combine with a
  side key to clear one (`[final-fallback, mono]{None}`).
- `None`, `Null` and `Remove` are interchangeable (case-insensitive). They are
  only special with `final-fallback`; in `add-fallback` mode they are treated as
  an ordinary font name.

If you replace or clear the serif slot, the New Computer Modern Math entry is
dropped with it: it belongs to the default fallback only. Replacing the sans or
mono slot does not affect it.

If the New Computer Modern fonts are not installed, you get one warning and no
final fallback for that chain. Noto Serif covers some rare Latin and Cyrillic
extensions that New Computer Modern lacks (medievalist Latin, Old Church
Slavonic); `\registerfont{Noto Serif}` adds them, and also registers Noto Sans on
the sans side if that font is installed.

### 4.3 `\setcompanion`

Level 1 is not only "the font in use": its official companion is tried first for
anything the font lacks, and for real styles (a real italic instead of a slanted
copy). The built-in pairing tables are listed in §4.5. `\setcompanion` replaces
the companion for one position:

```latex
\setcompanion{Cambria}                              % serif, sym route
\setcompanion[route=text]{TeX Gyre Termes Math}     % serif, text route
\setcompanion[target=sf]{Calibri}                   % sans, sym route
\setcompanion[target=sf, route=text]{Calibri}       % sans, text route
\setcompanion[target=tt]{Noto Sans Mono}            % mono (there is no text slot)
\setcompanion[target=sf, scale=0.92]{TeX Gyre Heros} % scale the borrowed glyphs
\setcompanion{None}                                 % no companion for that slot
```

The two keys choose the slot:

| `target=` | `route=` | Serves |
|---|---|---|
| `rm` (default) | `sym` (default) | bare characters, `\mathit`, `\mathrm`, `\mathbf`, `\mathbfit` on the math side |
| `rm` | `text` | `\mathit`, `\mathrm`, `\mathbf` and `\mathbfit` when they are switched to the text route |
| `sf` | `sym` | the sans commands on the math side |
| `sf` | `text` | the sans commands on the text side |
| `tt` | `sym` | `\mathtt` on the math side (there is no `tt` text slot) |

How it behaves:

- **A companion you choose is used before the built-in table and before your
  registered fonts.** It applies to whatever math or text font is in use at
  `\begin{document}`, so it can go anywhere in the preamble.
- **`None`** removes the companion and the off-table backup for that slot. The
  font in use then synthesises the style itself, after which the registered
  fonts and the final fallback are tried.
- **The text-route slots only matter after the corresponding command is switched
  to `text`** (`\unimathsetup{mathrm=text}` and so on). The text route never uses
  the document's math font.
- **`scale=`** is accepted for `sf` and `tt` only. Use it when the borrowed glyphs
  come out too large or too small relative to the text font (TeX Gyre Heros
  borrowed for Termes is a common case). Without `scale=`, glyphs borrowed for
  the sans text route follow your sans font's own `Scale=` together with the
  built-in correction listed in §4.5.
- **Fonts given with `range=`** keep their built-in companion; `\setcompanion`
  does not change it. The style backup does apply to them: a range font with no
  known companion uses it, and `\setcompanion[fallback]` changes or removes it.
- **Preamble only.** Using `\setcompanion` after `\begin{document}` is an error.
  The last setting for a slot wins.

The off-table backup is a separate slot. It is used when the font in use has no
known companion and you set none: New Computer Modern for serif (New Computer
Modern Sans for sans). Unlike a chosen companion, it only changes the style of
characters the font in use already has; it never supplies missing characters.

```latex
\setcompanion[fallback]{Cambria}            % use another style backup
\setcompanion[fallback]{None}               % no backup: synthesise instead
\setcompanion[fallback, target=sf]{None}    % the same for the sans commands
```

### 4.4 Choosing the font for given characters: `range=`

Instead of adding a command of its own, xenomath extends unicode-math's
`range=` key:

```latex
\setmathfont{Latin Modern Math}
\setmathfont[range=Cyrillic]{Libertinus Serif}               % all Cyrillic letters, every serif style
\setmathfont[range=it/Greek]{STIX Two Text}                   % Greek, only when it is italic
\setmathfont[range=sf/cyrillic]{Fira Sans}                    % lowercase Cyrillic, four sans styles
\setmathfont[range="13A0-"13FF]{Noto Serif Cherokee}          % code points, if you have that font
```

![Cyrillic handed to two fonts by script name](images/per-character-fonts.png)

*From [`examples/per-character-fonts/`](../examples/per-character-fonts/main.pdf):
`range=Cyrillic` gives Cyrillic to Libertinus Serif, then `range=CYRILLIC`
gives the capitals to DejaVu Serif. Lowercase letters come from Libertinus,
capitals from DejaVu, each in the style the command asks for.*

#### 4.4.1 What the range font gets

- **It comes first.** A character covered by a range is set in X even when the
  math font has it. If X lacks the character, the search continues with X's
  companion, then your registered fonts, then the final fallback — the character
  is not left missing just because X lacks it.
- **Styles come from X's family.** X's own faces (X Italic, X Bold, …) take the
  place that the math font's family normally holds, then X's companion, then a
  slant or bold synthesised on X. After that come your registered fonts and the
  final fallback, in the order set by `fallback-priority`. If X has no known
  companion, the style backup (§4.3; New Computer Modern by default) takes the
  companion's place: characters X has get its real italic or bold before
  anything is synthesised on X.
- **Italic stays italic.** Given a text font with no mathematical alphabets
  (Libertinus Serif, Segoe UI, …), plain unicode-math sets the letters upright.
  xenomath gives them X's italic (bold italic for `\mathbfit`); when X has no
  italic, the style backup's real italic or a synthesised slant, as described
  above. If X has the mathematical italic/bold code points
  itself (Cambria Math does), those are used instead.
- **The last one wins.** When several ranges cover the same character in the
  same style, the range written last is used.

#### 4.4.2 What a range covers

| You write | It covers |
|---|---|
| code points, ranges, symbol commands, classes: `"0416`, `"0400-"04FF`, `\aleph`, `\alpha`, `\Omega`, `\mathop` | those characters in all four serif styles. Giving the upright code point hands over its italic, bold and bold-italic forms too: `range="03B1` puts `$α$`, `\mathit{α}`, `\mathbf{α}` and `\mathbfit{α}` in X. A Greek letter command means that letter's upright code point (`\alpha` = `"03B1`, `\Omega` = `"03A9`, `\phi` = ϕ `"03D5`, `\varphi` = φ `"03C6`). A styled code point (`"1D6FC`, italic α) hands over that style only. Code points outside unicode-math's symbol table (Cyrillic, Cherokee, Vai, …) work too. A math class such as `\mathop` covers that class the way unicode-math defines it; it does not select letters. |
| a script name: `latin`, `greek`, `coptic`, `cyrillic`, `armenian`, `georgian`, `hebrew`, `cherokee`, `vai`, `lineara` | that script's letters in all four serif styles; spellings below |
| a whole style: `up`, `it`, `bfup`, `bfit`, `sfup`, `sfit`, `bfsfup`, `bfsfit`, `tt`, or `sf` (the four sans styles) | everything that command typesets |
| a style with a subset: `it/Greek`, `bfup/{"0400-"04FF}`, `sf/cyrillic`, `tt/{latin,"2135}` | only those characters, only in that style. `sf/` means the four sans styles. The plain or the styled code point may be given (`bfup/{"03B1}` and `bfup/{"1D6C2}` are the same), and so may a symbol command (`it/{\partial, Greek}`) |

Script names come in three spellings: lowercase (`greek`) is the lowercase
letters, all capitals (`GREEK`) the capitals (including titlecase letters such
as ǅ), and a capital initial (`Greek`) every letter of the script — both cases
plus modifier and caseless letters. Scripts without case (`hebrew`, `vai`,
`lineara`) mean all their letters in every spelling. A script's letters are the
ones Unicode's `Scripts.txt` assigns to it; `latin` and `greek` also cover
their mathematical alphanumerics. A name covers only its own script:
`range=sf/Greek` given to Fira Sans leaves `\mathsf{Ж}` alone.

Script names need the `unicode-data` package (for `Scripts.txt`). It is part of
both TeX Live and MiKTeX; without it, using a script name is an error rather
than a silent fallback.

#### 4.4.3 Italic stays italic

Text fonts without mathematical alphabets get X's italic (or a synthesised
slant); math fonts that have the mathematical italic code points use them.
Letters that your `math-style` keeps upright stay upright. `math-style=TeX` must
be set as described in §2.4: written between the two packages, it is replaced by
ISO and a capital `Γ` comes out italic.

#### 4.4.4 Which commands are affected

A range given as characters (code points, symbol commands, script names, math
classes) without a prefix serves the **serif** commands only: bare characters,
`\mathit`, `\mathrm`, `\mathbf`, `\mathbfit` and their `\sym...` forms. A range
given as a whole style (`up`, `it`, `bfup`, `bfit`, `tt`, …) serves that style
by definition. The sans commands and `\mathtt` follow a character range only
when it says so (`sf/`, `sfup/`, …, `tt/`), whatever X looks like: `range=Greek`
given to Fira Sans puts bare Greek in Fira Sans and leaves `\mathsf{α}` alone.
Commands switched to the text route keep using the text font; ranges never apply
to them.

#### 4.4.5 Things to know

- `Greek`, `Latin` and the other capitalised names mean *both* cases in
  xenomath, whereas unicode-math uses `Greek`/`Latin` for capitals only. Write
  `GREEK` for capitals only, or use `native-style`.
- unicode-math rejects `bf`, `bfsf` and its own `sf` in `range=`; xenomath
  accepts `sf` and `sf/` (there is no `bf/` group). Write `bfup`/`bfit`,
  `bfsfup`/`bfsfit`, or `sf/`.
- The log may contain unicode-math warnings such as `I am trying to set up
  alphabet "sfup/"0400-"04FF" but there are no configuration settings for it`.
  unicode-math ignores a style with a list of code points; xenomath applies it
  itself, so these warnings are expected.
- With `range=tt` given to a text monospaced font (for example Consolas),
  `\mathtt{1}` is that font's ordinary digit 1: such fonts have no mathematical
  monospace digits, and the ordinary one is the same design.
- With `native-style`, ranges keep unicode-math's own meaning: `Greek` is
  capitals only, `GREEK` is treated as `Greek` and `sf`/`sf/` as `sfup`/`sfup/`,
  each with a warning in the log rather than an error; letters given to a text
  font come out upright as in plain unicode-math. Characters outside
  unicode-math's table still go to X.

#### 4.4.6 Ranges and the chains

A range font is level 1 for the characters it covers. If it lacks a character,
the search continues with its companion, your registered fonts and the final
fallback, as usual. A range font keeps its built-in companion (`\setcompanion`
does not change it) and, when it has none, uses the style backup (§4.3).

### 4.5 Built-in companion fonts

These tables are informative; the lists grow between versions. Matching ignores
case, spaces, hyphens and underscores, and it uses the family name the font
reports about itself — so a font loaded by file name (with `Path=`) is
recognised too. "Off-table" means that no companion is known: the style backup
is used (serif: New Computer Modern; sans: New Computer Modern Sans). `\mathtt`
has no style backup: with an off-table math font it uses the math font's own
monospaced letters and then goes straight to level 2.

**Serif** (math font → text companion; the reverse direction is used for
`\mathrm`/`\mathbf` when the text font is known):

| Math font | Companion |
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

**Sans** (math font → sans family; `scale` is the size correction applied to
borrowed glyphs):

| Math font | Sans companion | `scale` |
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

**Mono** (math font → monospaced family):

| Math font | Mono companion | `scale` |
|---|---|---|
| Latin Modern Math | Latin Modern Mono | — |
| New Computer Modern Math | New Computer Modern Mono | — |
| TeX Gyre Termes Math | TeX Gyre Cursor | — |
| TeX Gyre Bonum Math | TeX Gyre Cursor | — |
| TeX Gyre Schola Math | TeX Gyre Cursor | 1.125 |
| TeX Gyre Pagella Math | Latin Modern Mono Light Condensed | — |
| TeX Gyre DejaVu Math | DejaVu Sans Mono | — |
| Fira Math | Fira Mono | — |

The sans and mono tables are also used in reverse for the text route: the text
font's name is matched against the companion column to find the math font that
supplies its sans or mono code points.

---

## 5. Package options

### 5.1 `fallback-priority`

Every command that can fall back has quality tiers:

- italic: real italic before a synthesised slant;
- bold: real bold before a synthesised bold;
- bold italic: four tiers (real bold italic; real italic + synthetic bold;
  real bold + synthetic slant; both synthetic);
- upright: a single tier.

The option decides how three groups of fonts are ranked across those tiers:

- the font in use with its companion (in text mode: the text-route font with its
  companion);
- the fonts you registered;
- the final fallback.

```latex
\usepackage[fallback-priority=default]{xenomath}          % the default
\usepackage[fallback-priority=true-design]{xenomath}
\usepackage[fallback-priority=registry-chain]{xenomath}
```

- **`default` — layered.** The font in use's family first, including its
  synthesised styles (a same-family synthetic bold beats a foreign real bold);
  then your registered fonts tier by tier (every registered font's real italic
  before any synthetic slant); then the final fallback.
- **`true-design` — one pool.** Every font from the font in use to the final
  fallback, tier by tier; whoever has the real design wins. Within a tier the
  font in use comes first, then the registered fonts, then the final fallback.
- **`registry-chain` — one font at a time.** The font in use's family, then each
  registered font in order with all its tiers, then the final fallback.

It applies to every multi-tier command: bare characters, `\mathit`, `\mathbf`,
`\mathbfit`, `\mathsfit`, `\mathbfsf` and `\mathbfsfit`, in both `sym` and
`text` mode. Upright commands (`\mathrm`, `\mathsf`, `\mathtt`) have one tier
and are unaffected.

Which to choose: `default` suits most documents and keeps the math font's own
family coherent. `true-design` is for a carefully assembled set of fonts where
you want the best real design regardless of family. `registry-chain` is for when
you want one registered font to be exhausted completely before the next one is
consulted.

The option is read at load time.

### 5.2 `native-style`

```latex
\usepackage[native-style]{xenomath}
```

This turns off every style opinion of the package and keeps the fallback engine.
Whatever unicode-math can typeset itself comes out exactly as plain unicode-math
would, following its `normal-style=`, `bold-style=` and `sans-style=` settings.

Turned off:

| What | Without `native-style` | With `native-style` |
|---|---|---|
| `normal-style` | set to `ISO` | left at unicode-math's value |
| `mathrm`, `mathit`, `mathbf`, `mathsf`, `mathtt` | set to `sym` | unicode-math's own default (`text`) |
| `\mathbf` | always bold upright | follows `bold-style=` |
| `\mathsf`, `\mathbfsf` | always upright sans | follow `sans-style=` |
| `\mathit` digits | italic | unicode-math's behavior |
| `\mathscr`, `\mathcal` | default fonts | unicode-math's behavior |
| `range=` script names | xenomath's spellings and prefixes | unicode-math's meaning (see §4.4.5) |
| `\mathsfup` | follows `mathsf=` | always the math side |

Kept: the fallback search at all three levels, every font registered with
`\registerfont`, every companion set with `\setcompanion`, every `range=` font,
and the four switches that xenomath adds (`mathbfit=`, `mathsfit=`, `mathbfsf=`,
`mathbfsfit=`), which keep their `sym` defaults.

Characters that unicode-math cannot typeset are still rescued. They are styled
the way unicode-math *would* style them if it knew them: as if they were Latin
letters, following the current style settings (with `math-style=TeX`, a bare `ж`
is italic, `\mathbf{ж}` bold upright, `\mathsf{ж}` upright sans; with
`bold-style=ISO`, `\mathbf{ж}` is bold italic). Characters unicode-math knows but
has no styled form for (`ϝ`, `ℵ`, symbols) are rescued upright. Case is decided
from Unicode's character data.

Three consequences of "keep unicode-math's choices" are worth knowing:

- a character unicode-math knows but has no sans form for (for example `ϝ`)
  keeps its serif glyph inside a sans command;
- in the text route of `\mathtt`, a non-letter may come from the serif chain;
- in the text route of `\mathbf`, a real bold font file is used when xenomath
  finds one, even if unicode-math would have picked a regular weight.

The option is read at load time only.

---

## 6. Script and calligraphic letters

`\mathscr` and `\mathcal` are unicode-math alphabets that many math fonts do
not fill, so xenomath gives them default fonts. They are conveniences,
independent of the fallback machinery.

- **`\mathscr`** defaults to STIX. If STIX is not installed, the package skips
  the default with a warning and `\mathscr` uses the math font's own script
  letters.
- **`\mathcal`** defaults to the classic Computer Modern `cmsy` font. Only A–Z
  have calligraphic shapes there; the other slots hold symbols (this is why
  classic LaTeX prints `\mathcal{1}` as ∞). xenomath uses `cmsy` for A–Z only
  and typesets everything else in `\mathcal{...}` like a bare character.

You override either one by declaring your own — after xenomath, or before it
when what you do is replace the command — as long as the command is not still
unicode-math's own at `\begin{document}`:

```latex
\setmathfont[range=\mathscr]{Some Script Font}
\usepackage[mathcal]{euscript}   % replaces \mathcal itself
```

For `\mathcal`, a classic `\DeclareMathAlphabet{\mathcal}{...}` counts as well.
Any spelling unicode-math accepts counts (`range=scr`, `\symscr`, `range=cal`).
Replacing the command itself also counts: the package only fills in a default
when `\mathcal`/`\mathscr` are still unicode-math's own.

With `native-style`, neither default is set; both commands behave as in plain
unicode-math.

---

## 7. Deployment

### 7.1 A local TEXMF tree

Either register the repository itself as a TEXMF root (it already has the
`tex/latex/xenomath/` layout), or copy `tex/latex/xenomath/` to
`<TEXMF>/tex/latex/xenomath/` in an existing tree. Do this once per machine.

MiKTeX:

```sh
initexmf --register-root="<path>/xenomath"
initexmf --update-fndb
luaotfload-tool --update
```

TeX Live: copy `tex/latex/xenomath/` to `tex/latex/xenomath/` under `TEXMFHOME`
(usually `~/texmf`) or `TEXMFLOCAL`, run `mktexlsr` for the file database, then
`luaotfload-tool --update` once so that any fonts in your tree are indexed.

Verify:

```sh
kpsewhich xenomath.sty
```

The result should point inside the repository. The registration is per machine
and per user account; it is not carried along with the repository.

To update, replace the two package files (`xenomath.sty` and
`xenomath-runtime.lua`) and run `mktexlsr` if your tree uses `ls-R`. No format
regeneration is needed. Run `luaotfload-tool --update` only when you add or
remove font files.

### 7.2 Overleaf and other self-contained projects

Overleaf has no central TEXMF tree, so the package travels with the project:

1. Copy `xenomath.sty` and `xenomath-runtime.lua` into the project (normally the
   root directory, next to `main.tex`). Keep the two files together: the package
   looks for its engine file by name.
2. Put fallback fonts in a directory of the project, for example
   `notation/fonts/`, and register each file by relative path:

   ```latex
   \registerfont[serif, path=./notation/fonts/]{SomeFont-Regular.otf}
   ```

The trailing slash in `path=` is required. The same pattern works for any
self-contained directory, not just Overleaf.

`examples/bundled-overleaf/` is a ready-to-copy example of this layout. Fonts
distributed with a project keep their own license; the Noto fonts in that
example are under the SIL Open Font License 1.1, whose text travels with them.

### 7.3 Repository layout

| Path | Contents |
|---|---|
| `tex/latex/xenomath/xenomath.sty` | the package |
| `tex/latex/xenomath/xenomath-runtime.lua` | the fallback engine |
| `doc/manual.md` | this manual |
| `doc/manual.zh-CN.md` | this manual in Chinese |
| `examples/` | standalone example documents |
| `LICENSE` | CC0 1.0 |

The two files under `tex/latex/xenomath/` are the whole package; everything else
is examples and documentation.

---

## 8. Troubleshooting

**1. A character prints nothing and the log says `Missing character`.**
No font in the chain has the glyph. Check the chain first: a serif character
cannot be filled by a font registered for `[sans]`, and `\mathsf{ℵ}` stays
missing unless a sans font has `ℵ` (§1.3). Register a font that has the
character on the right side. If the character is an italic or bold form of a
letter your math font has, setting a companion can supply the real style
instead (§4.3).

**2. `\registerfont` errors.**
- `can't tell whether 'X' is a serif, a sans or a monospaced font`: add
  `[serif]`, `[sans]` or `[mono]`.
- `font 'X' not found`: the font is not installed, or `path=`/the file name is
  wrong. For a family name used with `path=`, `italicfont=`, `boldfont=` or
  `bolditalicfont=`, register the specific member by its own name instead.
- `[mono]` with a family name: register the monospaced member itself (for
  example `DejaVu Sans Mono`).

**3. Loading-order errors.**
- `\usepackage{xenomath} must be loaded before \setmathfont`: move the
  `\usepackage` line up (§2.1).
- A warning about `\setmathfont` in the document body: the families derived from
  the math font are built at `\begin{document}` and are not rebuilt later; move
  the call to the preamble.

**4. `Out of math families`.**
LuaTeX has 256 math families, and xenomath builds several families for every
registered font and every font given to `range=`. Register fewer fonts, or give
fewer `range=` fonts. The error stops compilation on purpose: continuing would
corrupt unrelated math alphabets.

**5. `\setcompanion` errors.**
- It can only be used in the preamble.
- Illegal combinations: `scale=` only with `target=sf` or `target=tt`;
  `fallback` cannot be combined with `route=`; `target=tt` has no `route=text`
  and no `fallback`.
- A font name that is not installed is an error and changes nothing.

**6. Warnings that are expected.**
- unicode-math: `I am trying to set up alphabet "sfup/"0400-"04FF" but there are
  no configuration settings for it` — xenomath applies the range itself
  (§4.4.5).
- `range=sf` and all-uppercase script names under `native-style`: unicode-math's
  meaning is kept, with a warning.
- Missing default fallback fonts: one warning and no final fallback for that
  chain (§4.2).
- Missing STIX: `\mathscr` uses the math font's own script letters (§6).

**7. Engines and non-math content.**
xenomath is LuaLaTeX only; compiling with pdfLaTeX or XeLaTeX fails. It does
nothing in text mode. For CJK inside formulas, load `ctex` or `luatexja` and
handle it as you would without this package; CJK is outside xenomath's scope.

**8. "How do I get an upright x, an italic x, or an italic digit?"**
Use the command whose meaning is the style you want: `\mathrm{x}` for upright,
`\mathit{x}` for italic, `\mathbf{x}` for bold upright, `\mathbfit{x}` for bold
italic. A bare digit is upright; `\mathit{1}` is an italic digit. See §3.

---

## Appendix A: command quick reference

| Command | Style | Chain | Default route | Level 1 prefers | Section |
|---|---|---|---|---|---|
| bare | italic (per `math-style`) | serif | — | companion's real italic → slanted math font → slanted companion | §3.2 |
| `\mathit` | italic | serif | `sym` | as bare | §3.2 |
| `\mathrm` | upright | serif | `sym` | the font in use → companion | §3.3 |
| `\mathbf` | bold upright | serif | `sym` | real bold (font → companion) → synthesised bold | §3.3 |
| `\mathbfit` | bold italic | serif | `sym` | real bold italic → real italic + synthetic bold → real bold + synthetic slant → both synthetic | §3.4 |
| `\mathsf` | upright sans | sans | `sym` | sans companion (real faces first) → style backup | §3.5 |
| `\mathsfup` | upright sans | sans | `mathsf=` | as `\mathsf` | §3.5 |
| `\mathsfit` | italic sans | sans | `sym` | as `\mathsf` | §3.5 |
| `\mathbfsf` | bold upright sans | sans | `sym` | as `\mathsf` | §3.5 |
| `\mathbfsfup` | bold upright sans | sans | `mathbfsf=` | as `\mathsf` | §3.5 |
| `\mathbfsfit` | bold italic sans | sans | `sym` | as `\mathsf` | §3.5 |
| `\mathtt` | upright mono | mono | `sym` | the math font's monospaced member | §3.6 |
| `\sym...` | as named | as named | `sym` always | as the corresponding command | §3.7 |

## Appendix B: glossary

- **companion**: the text font that a math font's designer pairs with it, or the
  reverse for the text route. Used first when the font in use lacks a character
  or a real style.
- **font in use**: the font that would normally typeset the character: the math
  font in `sym` mode, the text-route font in `text` mode, or a `range=` font for
  characters it covers.
- **level 1 / level 2 / level 3**: the three levels of the search — the font in
  use and its companion; the fonts you registered; the final fallback.
- **real vs synthesised**: a real design is a face the font actually contains
  (a true italic, a true bold); a synthesised one is produced by slanting or
  emboldening a real face.
- **registered chain**: the list of fonts added with `\registerfont`, in
  registration order (subject to `fallback-priority`).
- **final fallback**: the last-resort slot per chain, always searched last.
- **style backup**: the off-table stand-in used when the font in use has no
  known companion and you set none; it restyles characters the font already has
  but never supplies missing ones.
- **range font**: a font given with `\setmathfont[range=...]` for a set of
  characters or a style; it becomes the font in use for those characters.
- **`sym` / `text` route**: whether a command uses the math font's alphabets or
  the text-route fonts. Most commands default to `sym` in xenomath.
