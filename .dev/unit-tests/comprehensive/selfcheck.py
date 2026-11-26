"""Run the self-checking tests and report each ANCHOR-CHECK summary.

Default dirs: serif/sym/ serif/text/ sans/sym/ sans/text/ mono/sym/ mono/text/ register/ faces/ scr-cal/. The serif/, sans/, mono/
tables (and register/r*, register/native*, scr-cal/*alphabets) check each result cell through _lib/cellcheck.lua;
the few non-table checks (register/g1, faces/, scr-cal/s1) use _lib/anchorcheck.lua. Files starting with "_"
are shared fragments, not tests.

Also by default: the robustness tests in ../robustness/ (Phase 5 batch 1, 2026-11-20; the old v1-stress suite), given as
"robustness/<dir>" (relative to .dev/unit-tests/). They check through ../robustness/_lib/robustcheck.lua and may carry
two directives as comment lines:
  % selfcheck-missing: <n>     the log must report exactly n "Missing character" lines (default: not checked)
  % selfcheck-vanilla-same     compile a second time with \\def\\ccvanilla{} (the document then skips the package);
                               every shipped glyph (code point, font, synthetic slant / embolden) must be identical
  % selfcheck-expect-error: <text>   the compile must FAIL and its log contain <text> (a test of a deliberate error,
                               e.g. robustness/limits/; 2026-11-20). Under --from only the non-zero exit code is checked.

Compiles serially (MiKTeX cannot run concurrent compiles) against the package sources in
tex/latex/xenomath/, build artefacts go to a temp directory. Exit code 1 if any test has a
FAIL, a missing summary line, or a non-zero lualatex exit code.

native*.tex (xenomath[native-style], 2026-11-05): besides their own cell checks, each is compiled a second
time with \\def\\ccvanilla{} (the document then skips the package = plain unicode-math). Every cell where plain
unicode-math produced a real glyph must come out identical with native-style (code point, font, synthetic
slant/bold) -- "unicode-math's own output is kept as is". Cells the document fences off with
cellcheck.novanilla are skipped. Needs a real compile, so it is skipped (with a note) under --from.

Usage: python selfcheck.py [subdir | file.tex ...]     (default: the dirs listed above)
       python selfcheck.py --from <label> [subdir ...]
           read the results a full regression run already produced (.dev/tests/cambria-bold-fix/regress.py
           run <label> saves each file's check lines and exit code) instead of compiling everything again
"""
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
UNIT = HERE.parent
PKG = HERE.parents[2] / "tex" / "latex" / "xenomath"
REGRESS = HERE.parents[1] / "tests" / "cambria-bold-fix"
SUMMARY = re.compile(r"ANCHOR-CHECK SUMMARY pass=(\d+) fail=(\d+)")
MISSING_DIRECTIVE = re.compile(r"^% selfcheck-missing: (\d+)", re.M)
VANILLA_DIRECTIVE = re.compile(r"^% selfcheck-vanilla-same", re.M)
ERROR_DIRECTIVE = re.compile(r"^% selfcheck-expect-error: (.+?)\s*$", re.M)

args = sys.argv[1:]
label = None
if args[:1] == ["--from"]:
    label, args = args[1], args[2:]
    rc_of, missing_of = {}, {}
    for row in (REGRESS / label / "summary.tsv").read_text(encoding="utf-8").splitlines():
        cols = row.split("\t")
        rc_of[cols[0]] = int(cols[1])
        missing_of[cols[0]] = int(cols[2])


def results(tex):
    """((exit code, log text holding the ANCHOR-CHECK lines), per-cell glyph dump or None) -- compiled now,
    or read from the regression run (no dump then)."""
    if label:
        rel = tex.relative_to(UNIT).as_posix()
        checks = REGRESS / label / (rel.replace("/", "__") + ".checks")
        if rel not in rc_of:
            sys.exit(f"{rel} is not in regression run {label!r} (rerun regress.py, or drop --from)")
        return (rc_of[rel], checks.read_text(encoding="utf-8") if checks.exists() else ""), None
    return compile_tex(tex)


robust_dumps = {}  # tex -> ROBUST_DUMP text of its last (package) compile, for "% selfcheck-vanilla-same"


def compile_tex(tex, vanilla=False):
    """lualatex once; returns ((exit code, log text), {cell no: (label, skip, glyphs)} from CELLCHECK_DUMP).
    The ROBUST_DUMP glyph list (robustness tests) is kept in robust_dumps[(tex, vanilla)]."""
    with tempfile.TemporaryDirectory() as build:
        dump = Path(build) / "cells.tsv"
        rdump = Path(build) / "robust.tsv"
        env = dict(os.environ, TEXINPUTS=f".;{PKG.as_posix()};", CELLCHECK_DUMP=str(dump), ROBUST_DUMP=str(rdump))
        src = ("\\def\\ccvanilla{}\\input{" + tex.name + "}") if vanilla else tex.name
        proc = subprocess.run(["lualatex", "-interaction=nonstopmode", f"-output-directory={build}",
                               f"-jobname={tex.stem}", src],
                              cwd=tex.parent, env=env, capture_output=True, text=True,
                              encoding="utf-8", errors="replace")
        cells = {}
        if dump.exists():
            for row in dump.read_text(encoding="utf-8").splitlines():
                n, lab, skip, glyphs = (row.split("\t") + ["", "", "", ""])[:4]
                cells[int(n)] = (lab, skip == "1", glyphs)
        robust_dumps[(tex, vanilla)] = rdump.read_text(encoding="utf-8").splitlines() if rdump.exists() else None
        return (proc.returncode, (Path(build) / f"{tex.stem}.log").read_text(encoding="utf-8", errors="replace")), cells


def vanilla_diff(tex, nat):
    """native* documents: cells where plain unicode-math has real glyphs must be identical under native-style."""
    _, van = compile_tex(tex, vanilla=True)
    diffs, compared = [], 0
    for n, (lab, skip, vg) in sorted(van.items()):
        if skip or not vg or "(missing)" in vg:
            continue
        compared += 1
        ng = nat.get(n, ("", False, ""))[2]
        if ng != vg:
            diffs.append(f"cell {n} {lab}: unicode-math [{vg}] vs native-style [{ng or 'no glyph'}]")
    return compared, diffs


def robust_vanilla_diff(tex):
    """robustness tests with "% selfcheck-vanilla-same": the package must not change a single shipped glyph."""
    compile_tex(tex, vanilla=True)
    pkg, van = robust_dumps.get((tex, False)), robust_dumps.get((tex, True))
    if pkg is None or van is None:
        return 0, ["no ROBUST_DUMP (robustcheck.lua not loaded?)"]
    diffs = [f"glyph {i + 1}: without package [{v}] vs with package [{p}]"
             for i, (v, p) in enumerate(zip(van, pkg)) if v != p]
    if len(van) != len(pkg):
        diffs.append(f"glyph count: without package {len(van)} vs with package {len(pkg)}")
    return len(van), diffs[:10]


ROBUSTNESS = ["robustness/invariant", "robustness/structures", "robustness/compat", "robustness/deploy/path-fonts",
              "robustness/deploy/overleaf-bundled", "robustness/perf", "robustness/limits"]

bad = 0
total_pass = 0
for sub in args or ["serif/sym", "serif/text", "sans/sym", "sans/text", "mono/sym", "mono/text", "register", "faces",
                    "scr-cal"] + ROBUSTNESS:
    # 参数也可以是单个文件（如 serif/sym/native.tex，2026-11-05）；robustness/ 开头的相对 .dev/unit-tests（2026-11-20）
    base = UNIT if sub.replace("\\", "/").startswith("robustness/") else HERE
    picked = [base / sub] if sub.endswith(".tex") else sorted(
        t for t in (base / sub).glob("*.tex") if not t.name.startswith("_")
        and "\\documentclass" in t.read_text(encoding="utf-8"))  # 不含 \documentclass 的是被 \input 的正文片段
    if sub.endswith(".tex"):
        sub = str(Path(sub).parent).replace("\\", "/")
    for tex in picked:
        (rc, log), cells = results(tex)
        source = tex.read_text(encoding="utf-8")
        want_error = ERROR_DIRECTIVE.search(source)
        if want_error:
            # 故意出错的测试：编不过、且 log 里有那句错误才算过（--from 时只有退出码可看）
            ok = rc != 0 and (label is not None or want_error.group(1) in log)
            if ok:
                total_pass += 1
                print(f"ok    {sub}/{tex.name}: failed as expected ({want_error.group(1)})")
            else:
                bad += 1
                print(f"FAIL  {sub}/{tex.name}: exit={rc}, expected a failed compile with \"{want_error.group(1)}\"")
            continue
        m = SUMMARY.search(log)
        fails = [l for l in log.splitlines() if l.startswith("ANCHOR-CHECK FAIL")]
        vnote, vbad = "", False
        want_missing = MISSING_DIRECTIVE.search(source)
        if want_missing:
            got = missing_of[tex.relative_to(UNIT).as_posix()] if label else log.count("Missing character")
            if got == int(want_missing.group(1)):
                total_pass += 1
            else:
                fails.append(f"MISSING {got} \"Missing character\" line(s) in the log (expected {want_missing.group(1)})")
                vbad = True
        if VANILLA_DIRECTIVE.search(source):
            if cells is None:
                vnote = " (without-package comparison skipped under --from)"
            else:
                compared, diffs = robust_vanilla_diff(tex)
                fails += [f"VANILLA-DIFF {d}" for d in diffs]
                vbad = vbad or bool(diffs)
                vnote = f" (vs without the package: {compared} glyphs compared, {len(diffs)} differ)"
        if tex.name.startswith("native"):
            if cells is None:
                vnote = " (plain unicode-math comparison skipped under --from)"
            else:
                compared, diffs = vanilla_diff(tex, cells)
                fails += [f"VANILLA-DIFF {d}" for d in diffs]
                vbad = bool(diffs)
                vnote = f" (vs plain unicode-math: {compared} cells compared, {len(diffs)} differ)"
        if m is None or int(m.group(2)) > 0 or rc != 0 or vbad:
            bad += 1
            print(f"FAIL  {sub}/{tex.name}: exit={rc} summary={m.group(0) if m else 'missing'}{vnote}")
            for l in fails:
                print("      " + l)
        else:
            total_pass += int(m.group(1))
            print(f"ok    {sub}/{tex.name}: pass={m.group(1)}{vnote}")
print(f"\n{'ALL OK' if bad == 0 else f'{bad} test file(s) failed'}; {total_pass} checks passed")
sys.exit(1 if bad else 0)
