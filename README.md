# xenomath

> A LuaLaTeX package that adds an italic-first fallback for rare/extended Unicode
> characters (Coptic, Cherokee, Vai, Linear A, archaic Greek, Cyrillic, Latin Extended, …)
> **inside math mode**. Nothing else.

`xenomath` does one job: when a character your math font doesn't have shows up in a
formula, it walks a fallback chain (your math font's own real italic → a FakeSlant clone
of your math font → a broad-coverage serif → dedicated rare-script fonts) and renders it
as an italic (or fake-slanted) variable, automatically. It does not set your main font,
your math font, or load CJK support, and it provides no text-mode/prose tool — that is
entirely your document's own business, the same way CJK support requires you to load
`ctex`/`xeCJK` yourself.

## Install (LuaLaTeX)

`xenomath` needs LuaLaTeX (fontspec + unicode-math) and a LaTeX kernel from 2022-06-01 or
later (TeX Live 2022, or a current MiKTeX); older distributions such as the TeX Live 2021 packaged
by Ubuntu 22.04 are too old. Register this repo as a TeX tree once per machine:

```
# MiKTeX
initexmf --register-root="<path>/xenomath"
initexmf --update-fndb
luaotfload-tool --update

# TeX Live: add <path>/xenomath to your TEXMF trees, then
luaotfload-tool --update
```

Verify: `kpsewhich xenomath.sty` should point inside this repo.

## Use

You bring your own main font and math font; `xenomath` only adds fallback on top.
**Load `xenomath` before calling `\setmathfont`** — it hooks unicode-math's internal
font-setting function to auto-register your math font for fallback, and that hook has to
be in place before you call `\setmathfont` for the first time:

```latex
\documentclass{article}
\usepackage{fontspec}
\usepackage{unicode-math}
\usepackage{xenomath}
\setmainfont{Latin Modern Roman}
\setmathfont{Latin Modern Math}
\registerfont[serif]{Noto Sans Vai}       % Vai and Linear A are not in the default
\registerfont[serif]{Noto Sans Linear A}  % fallback, so register a font for them
\begin{document}
$Ꭲ\;ꗓ\;𐘀\;Ϩ\;т$   % Cherokee / Vai / Linear A / Coptic / Cyrillic — just type them
\end{document}
```

Cherokee, Coptic and Cyrillic need nothing extra: the built-in New Computer Modern fallback
has them (see below). `[serif]` puts these sans-only Noto fonts into the chain that bare and
italic characters use (see "Which chain a registered font serves").

`\usepackage{xenomath}` must come *before* `\setmathfont`: the package hooks
unicode-math's font loading to build its rescue fonts for your math font (layer 1 below).
If `\setmathfont` was already called, loading the package stops with an error asking you to
move `\usepackage{xenomath}` up.

`xenomath` ships only a broad-coverage New Computer Modern final fallback by default
(Greek, Cyrillic, Hebrew, Cherokee, Coptic, Armenian, Georgian, each with real italic,
bold and bold italic; New Computer Modern Sans for the sans commands; skipped with a
warning if the `newcomputermodern` fonts are not installed). Noto Serif covers some rarer Latin and Cyrillic extensions that New Computer
Modern lacks (medievalist Latin, Old Church Slavonic) — add `\registerfont{Noto Serif}`
if you need those. Register whatever else your document needs with
`\registerfont{<font>}`, either by system/TEXMF name or with `[path=<dir>/]` pointing
at fonts bundled inside your own project.

For **Overleaf** (no central tree on the server): copy `xenomath.sty` and
`xenomath-runtime.lua` to the project root, put your fallback fonts in the
project's `notation/fonts/`, and register each one with
`\registerfont[path=./notation/fonts/]{<file>}` — the fonts load by relative path
instead of by TEXMF name. `examples/bundled-overleaf/` is a ready-to-copy starting point.

## Examples

Each directory under `examples/` compiles standalone with `lualatex main.tex`:

| directory | shows |
|---|---|
| `minimal/` | the smallest possible setup — three lines beyond fontspec/unicode-math |
| `cm/` | fuller tour: fallback chain, `\mathrm`/`\mathbf` re-targeting, `\mathscr`/`\mathcal` defaults, digamma/varkappa |
| `bundled-overleaf/` | self-contained deployment — fonts and engine travel with the project, no TEXMF needed |
| `custom-mathscr/` | declaring your own `\mathscr`/`\mathcal` to override the package's defaults |
## `\registerfont`

`\registerfont[<mode>, <feature keys...>]{<font>}` is the single entry point for all
font registration, `<mode>` one of:

| mode | effect |
|---|---|
| `add-fallback` (default) | register into the ordered fallback chain — see below |
| `final-fallback` | register/replace the "last resort" font, independent of call order — always tried after every `add-fallback` candidate; give `None`/`Null`/`Remove` to clear it. The package calls this once at load time for New Computer Modern; `\registerfont[final-fallback]{Noto Serif}` swaps it, `\registerfont[final-fallback]{None}` turns it off |
| ~~`register-companion`~~ | removed (2026-11) — use `\setcompanion{<font>}`, see below; `\addmathrmcompanion` is gone too |

**Three fallback chains: serif, sans and mono.** Bare characters, `\mathit`, `\mathrm`, `\mathbf` and
`\mathbfit` use the *serif* chain; the sans commands (`\mathsf`, `\mathsfit`, `\mathbfsf`,
`\mathbfsfit`) use the *sans* chain; `\mathtt` uses the *mono* chain. They never borrow from each
other — a sans font is never used to fill a serif slot, nor the other way round, unless you say so.
If no font of a chain has a character, it is reported as a missing character (TeX's `Missing character`
warning) — it is never typeset with a glyph from another chain or with the formula font's serif design
(e.g. `\mathsf{ℵ}` is missing unless a sans font you use has ℵ).
Which chain a registered font serves:

| you write | effect |
|---|---|
| `\registerfont[serif]{X}` | X goes into the serif chain only |
| `\registerfont[sans]{X}` | X goes into the sans chain only |
| `\registerfont[mono]{X}` | X goes into the mono chain only (one upright family is built) |
| `\registerfont[sans,serif]{X}` | X itself goes into both chains (any combination of the three keys works) |
| `\registerfont{X}` | xenomath works out which side X is, puts X there, and puts X's counterpart (if installed) on the other side; a monospaced X goes into the mono chain only |

The key says which chain to serve, not what the font "is": `\registerfont[serif]{Noto Sans Vai}`
is fine and is how you let bare Vai characters use a sans-only font. Without a key, the side is
found from a small table of known serif/sans pairs (`Latin Modern Roman`↔`Latin Modern Sans`,
`New Computer Modern`↔`… Sans`, `DejaVu Serif`↔`DejaVu Sans`, …), a short list of monospaced fonts
that don't say so themselves (New Computer Modern Mono, Libertinus Mono), the font's own
fixed-pitch flag (so `Noto Sans Mono` and `DejaVu Sans Mono` are mono, not sans), the Noto naming
scheme (`Noto Serif X`↔`Noto Sans X`), two small lists of known serif-only / sans-only fonts, and
finally the font's own OS/2 classification; if none of these settles it you get an error asking
you to add `[serif]`, `[sans]` or `[mono]`. `fakeslant=`, `upright`, `fakebold=` and `nofakebold` also
apply to the counterpart; `path=`, `italicfont=`, `boldfont=` and `bolditalicfont=` only to X.
Family names of known pairs work too: `\registerfont{DejaVu}` registers both DejaVu Serif and
DejaVu Sans (`Latin Modern`, `Libertinus`, `Liberation`, `PT`, `IBM Plex`, `CMU` likewise).
A font that is not installed gives one clear error instead of a page of fontspec errors.

**Breaking change (2026-11):** a sans-only font registered without a key (most rare-script
Noto fonts: `Noto Sans Vai`, `Noto Sans Linear A`, …; Windows' Ebrima, Gadugi) now serves only
the sans chain. If bare/italic characters relied on it, write `[serif]` (or `[sans,serif]`).
Scripts New Computer Modern covers (Cherokee, Coptic, Hebrew, Armenian, Georgian, Greek,
Cyrillic) don't need this — the serif final fallback has them, with real italics.

The final fallback has one slot per chain: New Computer Modern (serif), New Computer Modern
Sans (sans) and New Computer Modern Mono (mono). `\registerfont[final-fallback]{X}` replaces X's
side and, if X has a counterpart, the other side too (a monospaced X replaces the mono slot only);
`[final-fallback, sans]{X}` / `[final-fallback, serif]{X}` / `[final-fallback, mono]{X}` replace one
side; `{None}` clears all three (or the sides you name).

### `\setcompanion` — the companion font a missing glyph or style is borrowed from first

Before going to your registered fonts, xenomath borrows from the *companion* of the font in
use: the text font of the same family as the math font (Latin Modern Math → Latin Modern Roman,
Cambria Math → Cambria), its sans family member for the sans commands, its monospaced one for
`\mathtt`; in `text` mode, the other way round (Latin Modern Roman → Latin Modern Math). These come
from built-in tables. `\setcompanion` picks your own:

Two keys pick the slot: `target=rm|sf|tt` (the `\mathrm`, `\mathsf` or `\mathtt` family; default
`rm`) and `route=sym|text` (the math font, or the text-route font when that family's switch is set
to `text`; default `sym`).

```latex
\setcompanion{Cambria}                        % the math font's companion (bare letters, \mathit, \mathrm, \mathbf, \mathbfit)
\setcompanion[route=text]{TeX Gyre Termes Math}   % the text-route font's (\setmathrm's font, else the main font)
\setcompanion[target=sf]{Calibri}             % for the sans commands; add route=text for their text route
\setcompanion[target=tt]{Noto Sans Mono}      % for \mathtt (it has no text-route slot)
\setcompanion[target=sf, scale=0.92]{...}     % scale the borrowed glyphs (sans and mono only)
\setcompanion{None}                           % no companion at all for that slot
```

The `route=text` slots only matter after `\unimathsetup{mathrm=text}` (or `mathsf=text`, …): the
text route borrows from the text font's own math counterpart (Latin Modern Roman → Latin Modern
Math), never from the document's math font. Set it when your text font isn't in the built-in table
and you know its math counterpart, e.g. Times New Roman → TeX Gyre Termes Math.

A companion you choose is used for anything the font in use lacks, ahead of your registered
fonts; `None` skips the companion step (the font in use synthesises the style itself, then the
registered fonts and the final fallback). It applies to whatever math / text font is in use at
`\begin{document}`, so it can go anywhere in the preamble. Fonts set with `\setmathfont[range=...]`
keep their built-in companion.

**Fonts with no known companion.** When the font in use isn't in the built-in table and you set
no companion, a *style backup* fills the slot — New Computer Modern (New Computer Modern Sans for
the sans commands). Unlike a companion you choose, it only restyles characters that font itself
has (e.g. Cyrillic `т` that a math font only has upright gets New Computer Modern's real italic,
instead of a slanted upright `т`); characters the font lacks never come from the backup, they go
to your registered fonts first and the final fallback last. `\mathtt` has no backup.

```latex
\setcompanion[fallback]{Cambria}   % use another font as the style backup
\setcompanion[fallback]{None}      % no backup: those characters are fake-slanted/-bolded instead
\setcompanion[fallback, target=sf]{None}   % the same for the sans commands
```

Preamble only. **Breaking change (2026-11):** `\addmathrmcompanion{<math font>}{<text font>}` and
`\registerfont[register-companion]{...}` are removed (they now raise an error); write
`\setcompanion{<text font>}`.

`\mathscr`/`\mathcal` defaults are a separate, unrelated convenience — declare your own
`\setmathfont[range=\mathscr]{...}`/`\DeclareMathAlphabet{\mathcal}{...}` after
`\usepackage{xenomath}` and it overrides the package's default (last declaration wins;
any spelling unicode-math accepts counts, e.g. `range=scr`, `range=\symscr`, `range=cal`).
Replacing the command itself also counts — e.g. `\usepackage[mathcal]{euscript}` (before or after
this package) keeps its Euler script; the package only fills in a default when `\mathcal`/`\mathscr`
are still unicode-math's own at `\begin{document}`.
The `\mathscr` default is STIX; if STIX isn't installed the package skips it with a warning and
`\mathscr` uses your math font's own script letters.
The classic `cmsy` font only has calligraphic glyphs at A–Z (its other slots hold symbols, so classic
LaTeX prints `\mathcal{1}` as ∞); the package uses `cmsy` for A–Z only and typesets everything else
in `\mathcal{...}` exactly like a bare character — which is also what plain unicode-math's `\mathcal` does.

## The fallback chain

For a bare character (or one wrapped in `\mathit`), the noad-level callback walks:

1. **layer 0** — unicode-math's own routing already lands on a font that has the glyph
   (zero-touch, nothing to configure);
2. **layer 1** — your chosen math font itself has the glyph, two tiers in priority order:
   1. the real italic of your math font's *official companion text font* has it (looked
      up from a small built-in pairing table keyed by math font name, e.g. Cambria Math →
      Cambria, and skipped entirely if that companion font isn't installed; `\setcompanion{...}`
      picks your own) — genuinely
      slanted, not faked, and consistent regardless of what your own main font happens to
      be. If your math font isn't in the table, a *style backup* takes this slot instead
      (New Computer Modern by default, see `\setcompanion[fallback]` below) — but only for
      characters your math font itself has: it gives them a real italic instead of a
      FakeSlant. Characters your math font lacks skip it and go straight to your
      registered chain;
   2. otherwise, a FakeSlant clone of your math font itself has it (built automatically —
      see the `\usepackage{xenomath}`-before-`\setmathfont` note above);
3. **the registered chain** — two passes over every font you added with
   `\registerfont{<font>}` (real italic detected automatically at registration time,
   no need to declare `[italic]`/`[fakeslant=x]` yourself unless you want to override the
   auto-detection): first pass tries every candidate's real italic, second pass tries
   every candidate's own upright glyph fake-slanted;
4. **the final fallback** — New Computer Modern by default (see `\registerfont[final-fallback]`
   above), tried last regardless of when it was registered relative to the chain above.

Your own math font always wins over the registered chain — the chain only kicks in once
your math font genuinely lacks the character, italic or not.

**Upright letters**: xenomath sets unicode-math's `normal-style=ISO`, so bare letters are
italic. If you choose another style (`math-style=upright`, `french` or `TeX`, as a unicode-math
package option or with `\unimathsetup` after this package and before `\setmathfont` — like
unicode-math itself, a style set after `\setmathfont` has no effect), the letters it keeps upright are
rescued upright too, through the same chain as `\mathrm` — including letters of scripts
unicode-math doesn't know, which follow the Latin letters (with `french`, a bare `ж` is italic
and `Ж` upright). `\mathit` stays italic.

Add your own fallback fonts with `\registerfont[fakeslant=<x>|upright, ...]{<font>}`
— see the comment block above `\pn@addnf`'s definition in `xenomath.sty` for the
full feature-key list.

`\mathrm{}`/`\mathbf{}` don't go through the italic logic above at all. By default they use
your math font itself (upright / bold upright; xenomath sets unicode-math's `mathrm=sym`
and `mathbf=sym`, see below), then its companion text font, then the registered chain's
upright / bold variants. Only after `\unimathsetup{mathrm=text}` (or `mathbf=text`, or with
`native-style`) do they use your main text font (whatever `\setmainfont` gave it) instead.

### `fallback-priority` — real designs first, or your choices first

Each command has quality tiers: italic is *real italic* before *synthetic slant*, bold is *real bold*
before *synthetic bold*, bold italic has four (real bold italic; real italic + synthetic bold; real
bold + synthetic slant; both synthetic). Upright (`\mathrm`, `\mathsf`, `\mathtt`) has just one.
The package option decides how three groups of fonts are ranked across those tiers — the math
font with its companion (in text mode: the text-route font with its companion), your registered
fonts, and the final fallback:

```latex
\usepackage[fallback-priority=default]{xenomath}         % the default
\usepackage[fallback-priority=true-design]{xenomath}
\usepackage[fallback-priority=registry-chain]{xenomath}
```

- `default` — **layered**: the math font's own family first (including its synthesised
  styles: a same-family synthetic bold beats a foreign real bold), then your registered fonts
  tier by tier (every registered font's real italic before any synthetic slant), then the final
  fallback.
- `true-design` — **one pool**: every font from the math font to the final fallback, tier by
  tier; whoever has the real design wins.
- `registry-chain` — **one font at a time**: the math font's family, then each registered font
  in order with all its tiers, then the final fallback.

It applies to every multi-tier command (bare letters, `\mathit`, `\mathbf`, `\mathbfit`,
`\mathsfit`, `\mathbfsf`, `\mathbfsfit`, in sym and text mode); upright commands are unaffected.

### `\mathbfit` and the `mathbfit=` switch

unicode-math has no sym/text switch for `\mathbfit` — it is always the math font's
bold-italic alphabet. xenomath adds one with the same look as the others:

```latex
\unimathsetup{mathbfit=sym}    % default: the math font's bold-italic alphabet
\unimathsetup{mathbfit=text}   % the text-route font's bold italic (\setmathrm's font, else the main font)
\unimathsetup{mathbf=text, mathbfit=text}   % combinable with unicode-math's own keys
```

`\unimathsetup{mathbfit=...}` must come after `\usepackage{xenomath}`; it cannot be
given as a unicode-math package option (`\usepackage[mathbfit=text]{unicode-math}` is
rejected by unicode-math, which does not know the key). For unicode-math's own keys, write
`\unimathsetup{...}` after `\usepackage{xenomath}`, or give them as unicode-math package
options (`\usepackage[math-style=upright, mathrm=text]{unicode-math}`), which are applied again
after xenomath sets its defaults. A `\unimathsetup` placed between the two packages keeps its
`math-style=` / `normal-style=`, but switches such as `mathrm=text` are reset to `sym` by
xenomath's defaults.

When the chosen font lacks a glyph, the rescue keeps real italic first and real bold
second, preferring to borrow a real italic from the companion font over synthesising
one, and synthesising bold in place rather than switching families for a real bold;
registered fallback fonts are then tried by quality (real bold italic, then real italic,
then real bold, then fully synthetic), not by registration order. Digits under
`\mathbfit` (which unicode-math leaves in the regular upright weight) are rescued to a
real bold italic too.

In text mode the faces come from the text font exactly as you set it up: options such as
`BoldItalicFont=` or `Path=` given to `\setmainfont` / `\setmathrm` are kept (this also
applies to `mathbf=text` and `mathit=text`). With `\setmathfont[range=bfit]{...}`, glyphs
missing from that font are rescued from that font's own companion, not from the main math
font's.

**Fonts given with `range=`**: a style this package adds to a character the range font holds
(e.g. a bare or bold `ℵ` with `\setmathfont[range="2135]{Cambria Math}`) is built within that
font's family, never borrowed from the main math font. See
[Choosing the font for given characters](#choosing-the-font-for-given-characters-setmathfontrange)
for everything `range=` does.

**Digits under `\mathit`**: in the default sym mode, `\mathit{1}` gives an italic 1 taken
from the math font's companion text font (e.g. Latin Modern Roman Italic for Latin Modern
Math). A bare `1` stays upright.

**`\mathbf` is always bold upright**, in sym and text mode alike, whatever `bold-style=` says:
with `math-style=ISO` (or `bold-style=ISO` / `literal`) unicode-math would give `\mathbf{a}` a
bold italic a in sym mode; xenomath gives the math font's bold upright a. For bold italic,
write `\mathbfit`. (For unicode-math's own behaviour, use the `native-style` option.)

### The sans commands: `\mathsf`, `\mathsfit`, `\mathbfsf`, `\mathbfsfit`

They mirror the serif four one to one — `\mathsf`↔`\mathrm`, `\mathsfit`↔`\mathit`,
`\mathbfsf`↔`\mathbf`, `\mathbfsfit`↔`\mathbfit` (`\mathsfup` and `\mathbfsfup` are the upright
spellings) — with the same sym/text switches, all defaulting to sym:

```latex
\unimathsetup{mathsf=text}                 % unicode-math's own key (it defaults to text; xenomath sets sym)
\unimathsetup{mathsfit=text, mathbfsf=text, mathbfsfit=text}   % added by xenomath
```

- **sym**: the math font's sans letters. Unicode has no sans upright/italic Greek, no sans italic
  digits and no bold-italic sans digits, and no sans Cyrillic, Hebrew, …; unicode-math leaves
  such characters as serif or in the wrong style. xenomath fills them from the math font's
  official sans companion (Latin Modern Math → Latin Modern Sans, New Computer Modern Math → …
  Sans, Libertinus Math → Libertinus Sans, TeX Gyre Termes/Bonum Math → TeX Gyre Heros,
  Pagella Math → DejaVu Sans, DejaVu Math → DejaVu Sans, Schola Math → Lato, Fira Math →
  Fira Sans), then from fonts registered to the sans chain, then from New Computer Modern Sans.
  A math font without a sans companion (Cambria Math, STIX Two, …) gets the sans style backup
  instead (see `\setcompanion[fallback]` above): `\mathsfit{1}` becomes New Computer Modern
  Sans's real italic 1 rather than a slanted upright 1.
- **text**: the sans text family — `\setmathsf`'s font, else the document's `\setsansfont` —
  in the matching face (upright / italic / bold / bold italic), keeping your font options.
- `\mathsf` is always sans upright and `\mathbfsf` always bold sans upright, in sym and text
  mode, whatever `sans-style=` says (unicode-math makes them italic under `math-style=ISO`).
  For italic, write `\mathsfit` / `\mathbfsfit`.
- Sans never falls back to serif: if neither the companion, your sans registrations nor New
  Computer Modern Sans has a character, it is left missing.

### `\mathtt` — always monospaced upright

Monospace is treated like sans: `\mathtt` always gives a monospaced upright glyph, from its own
chain. xenomath sets `mathtt=sym` by default (unicode-math's default is text), like the other
commands:

```latex
\unimathsetup{mathtt=text}   % back to the text-route monospaced font (\setmonofont's, else LM Mono)
```

- **sym** (default): the math font's monospaced letters and digits (Unicode has nothing else in
  monospace — no Greek, no italic or bold monospace). Other characters come from the math font's
  own monospaced family member (Latin Modern Math → Latin Modern Mono, New Computer Modern Math →
  … Mono, DejaVu Math → DejaVu Sans Mono, TeX Gyre Termes/Bonum/Schola Math → TeX Gyre Cursor,
  Pagella Math → Latin Modern Mono Light Condensed, Fira Math → Fira Mono), then from fonts
  registered with `[mono]`, then from New Computer Modern Mono. Math fonts whose monospaced letters
  have no known source (Cambria Math, STIX Two, Libertinus Math, …) skip the first step.
- **text**: the monospaced text font first; what it lacks goes to your `[mono]` fonts and New
  Computer Modern Mono.
- Mono never falls back to serif or sans: `\mathtt{ℵ}` is left missing unless a monospaced font
  you registered has ℵ.

**Breaking change (2026-11):** `\mathtt{a}` now comes from the math font's monospaced letters
instead of the text monospaced font (same shapes with Latin Modern / New Computer Modern), and
characters `\mathtt` lacks are no longer filled with italics. Write `\unimathsetup{mathtt=text}`
for the old text route.

### `native-style` — unicode-math's own styling, with the rescue still on

`\usepackage[native-style]{xenomath}` switches off everything this package does on purpose to
*style* (bare capital Greek italic, `\mathbf` always bold upright, `\mathsf` always upright sans,
`\mathit{1}` italic, the `\mathscr`/`\mathcal` defaults, the five commands defaulting to `sym`, …).
Whatever unicode-math can typeset itself comes out exactly as plain unicode-math would, following
its `normal-style=`, `bold-style=` and `sans-style=` settings.

Characters unicode-math cannot typeset are still rescued. They are styled the way unicode-math
*would* style them if it knew them, i.e. as if they were Latin letters: with `math-style=TeX`, a bare
`ж` is italic, `\mathbf{ж}` bold upright, `\mathsf{ж}` upright sans; with `bold-style=ISO`,
`\mathbf{ж}` is bold italic; `\mathtt{ж}` is monospaced upright. Characters it knows but has no
styled form for (ϝ, ℵ, symbols) are rescued upright. Which font they come from is the usual three-level search (companion, your
registered fonts, the final fallback). The option is read at load time only.

## Choosing the font for given characters: `\setmathfont[range=...]`

xenomath extends unicode-math's own `range=` key instead of adding a command of its own:

```latex
\setmathfont{Latin Modern Math}
\setmathfont[range=Cyrillic]{Cambria}                % all Cyrillic letters, in every serif style
\setmathfont[range=it/Greek]{Libertinus Serif}       % Greek, but only when it is italic
\setmathfont[range=sf/cyrillic]{Fira Sans}           % lowercase Cyrillic in the four sans styles
\setmathfont[range="13A0-"13FF]{Noto Serif Cherokee} % plain code points work too
```

**What the range font X gets.**

- **It comes first.** A character covered by a range is set in X even when the main math font has
  it. If X lacks it, the character goes on to your registered fonts and the final fallback as
  usual — it is not left missing.
- **Styles come from X's family.** X's family takes the place the main math font's family
  normally holds: X's own faces (X Italic, X Bold, …), then X's companion, then a slant or bold
  synthesised on X; after that your registered fonts and the final fallback, in the order
  `fallback-priority` sets.
- **Italic stays italic.** Given a text font with no mathematical alphabets (Libertinus Serif,
  Segoe UI, …), plain unicode-math sets the letters upright. xenomath gives them X's italic
  (bold italic for `\mathbfit`), or a synthesised slant when X has no italic. If X has the
  mathematical italic/bold code points itself (Cambria Math does), those are used. Letters your
  `math-style` keeps upright (`upright`, `french`, `TeX`'s capital Greek) stay upright.
- **The last one wins.** When several ranges cover the same character in the same style, the
  one written last is used, as in unicode-math.

**What a range covers.**

| you write | covers |
|---|---|
| code points, symbols, classes: `"0416`, `"0400-"04FF`, `\aleph`, `\alpha`, `\Omega`, `\mathop` | those characters in all four serif styles: giving the upright code point hands over its italic, bold and bold-italic forms too (`range="03B1` puts `$α$`, `\mathit{α}`, `\mathbf{α}` and `\mathbfit{α}` in X). A Greek letter command means that letter's upright code point (`\alpha` = `"03B1`, `\Omega` = `"03A9`, `\phi` = ϕ `"03D5`, `\varphi` = φ `"03C6`); a styled code point (`"1D6FC`, italic α) hands over that style only. Code points outside unicode-math's symbol table (Cyrillic, Cherokee, Vai, …) work as well |
| a script name: `latin`, `greek`, `coptic`, `cyrillic`, `armenian`, `georgian`, `hebrew`, `cherokee`, `vai`, `lineara` | that script's letters in all four serif styles; see the spellings below |
| a whole style: `up`, `it`, `bfup`, `bfit`, `sfup`, `sfit`, `bfsfup`, `bfsfit`, `tt`, or `sf` (the four sans styles) | everything that command typesets |
| a style with a subset: `it/Greek`, `bfup/{"0400-"04FF}`, `sf/cyrillic`, `tt/{latin,"2135}` | only those characters, only in that style; `sf/` is the four sans styles. The plain or the styled code point may be given (`bfup/{"03B1}` and `bfup/{"1D6C2}` are the same), and so may a symbol command (`it/{\partial, Greek}`; plain unicode-math rejects commands after a prefix, xenomath turns them into their code points) |

Script names come in three spellings: lowercase (`greek`) is the lowercase letters, all capitals
(`GREEK`) the capitals (with titlecase letters such as ǅ), and a capital initial (`Greek`) every
letter of the script, both cases plus modifier and caseless letters. Scripts without case
(`hebrew`, `vai`, `lineara`) mean all their letters in every spelling. A script's letters are
those Unicode's `Scripts.txt` assigns to it (from the `unicode-data` package — a script name
gives an error if it cannot be found); `latin` and `greek` also cover their mathematical
alphanumerics. A name covers only its own script: `range=sf/Greek` given to Fira Sans leaves
`\mathsf{Ж}` alone.

**Which commands.** A range without a prefix serves the serif commands only — bare letters,
`\mathit`, `\mathrm`, `\mathbf`, `\mathbfit` and their `\sym…` forms. The sans commands and
`\mathtt` follow a range only when it says so (`sf/`, `sfup/`, …, `tt/`), whatever X looks like:
`range=Greek` given to Fira Sans puts bare Greek in Fira Sans and leaves `\mathsf{α}` alone.
Commands switched to the text route (`\unimathsetup{mathrm=text}` and so on) keep using the text
font; ranges never apply to them.

**Things to know.**

- `Greek`, `Latin` and the other capitalised names mean *both* cases here, whereas unicode-math
  uses `Greek` / `Latin` for capitals only. Write `GREEK` for capitals only, or use `native-style`
  (below).
- unicode-math rejects `bf`, `bfsf` (and its own `sf`) in `range=` with "Range alphabets cannot
  include alphabets referring to `bf`, `sf`, or `bfsf` …", followed by a few confusing follow-up
  errors. Write `bfup` / `bfit`, `bfsfup` / `bfsfit`, or `sf/` (xenomath accepts `sf` and
  `sf/`; there is no `bf/` group).
- The log may contain unicode-math warnings like `I am trying to set up alphabet "sfup/"0400-"04FF"
  but there are no configuration settings for it`. unicode-math ignores a style with a list of
  code points; xenomath applies it itself, so these warnings are expected.
- With `range=tt` given to a text monospaced font (e.g. Consolas), `\mathtt{1}` is that font's
  ordinary digit 1: such fonts have no mathematical monospace digits, and the ordinary one is the
  same design.
- With `native-style`, ranges keep unicode-math's own meaning: `Greek` is capitals only, `GREEK`
  is treated as `Greek` and `sf` / `sf/` as `sfup` / `sfup/`, each with a warning in the log rather
  than an error; letters given to a text font come out upright as in plain unicode-math.
  Characters outside unicode-math's table still go to X.

## Layout

```
xenomath/
├── tex/latex/xenomath/
│   ├── xenomath.sty                  the package (options: fallback-priority=…, native-style)
│   └── xenomath-runtime.lua          the fallback engine (LuaTeX callback)
├── examples/                         minimal/, cm/, bundled-overleaf/, custom-mathscr/
│   └── bundled-overleaf/notation/fonts/   the only fonts shipped in this repo (self-contained demo)
└── LICENSE                           CC0 1.0 (public domain dedication)
```

`xenomath` bundles no fonts of its own. `examples/bundled-overleaf/notation/fonts/`
carries a handful of Noto fonts (SIL OFL 1.1, see the OFL text alongside them) purely to
demonstrate the self-contained/Overleaf deployment pattern.

## License

- Package code (`.sty`, engine), documentation and examples: **public domain**, dedicated under
  **CC0 1.0 Universal** — see `LICENSE`. To the extent possible under law, the authors have waived
  all copyright and related or neighboring rights to this work. You may use, modify, redistribute
  and sell it, for any purpose, without asking and without attribution.
- The Noto fonts bundled in `examples/bundled-overleaf/notation/fonts/` are **not** covered by the
  above: they remain under the SIL Open Font License 1.1 (see `OFL.txt` in that directory).
- Any fonts you register yourself are under whatever license they ship with.
