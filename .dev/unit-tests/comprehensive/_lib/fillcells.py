"""回填对照表的期望值（2026-11-05，写 native 对照表时加的辅助）。

对照表的期望值约定是"先写占位 ?/? 编译，读实际值逐格审过再回填"（见 ../README.md）。本脚本做"读实际值、
写回去"这一步的机械部分，**审还是要人做**：

  1. 编译一次，设 CELLCHECK_OUT=<文件> 拿到每格的 "cell n <标签>: got [...]" 行；
  2. 按文档里 \\ccabbr 登记的简称（PostScript 名 + 合成斜 / 粗）把实际字形对回简称；
  3. 文档里的 ?/? 按出现顺序对应期望值还是 ?/? 的那些格（已填好的格跳过，所以可以在已有文档里加新格；格子要都是
     \\serifrow / \\sansrow / \\symrow / \\ccell 这种"一格一个期望值"的写法），依次换成 <级>/<简称>[/<码位>]。级别按
     --level 简称=级 给（不给的简称用 L1），L0 格带码位；没有字形 = L2/MISSING。

用法: python fillcells.py <文档.tex> [--level LMM=L0 --level NC=L2 ...]
      （自己编译：TEXINPUTS 指向本仓 tex/latex/xenomath；编不过就报错退出，不改文档）
"""
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
PKG = ROOT / "tex" / "latex" / "xenomath"
GOT = re.compile(r"^(?:PASS|FAIL) cell (\d+) .*?: got \[(.*)\], expected (\S+)")
GLYPH = re.compile(r"U\+([0-9A-F]+) (\S+)((?: \+slant| \+bold)*)( \(missing\))?")


def main():
    tex = Path(sys.argv[1]).resolve()
    levels = {}
    args = sys.argv[2:]
    while args:
        if args[0] == "--level":
            k, v = args[1].split("=")
            levels[k] = v
            args = args[2:]
        else:
            sys.exit(f"unknown argument {args[0]}")
    src = tex.read_text(encoding="utf-8")
    abbrs = []   # (简称, ps, slant, bold)
    # 公共文件（_serif-common / _sans-common）里宏定义的简称（\ncabbrs、\ncsabbrs）也算；register/、scr-cal/
    # 下的文档借用 serif/ 的公共文件，所以两个都读（2026-11-08）
    commons = "".join(p.read_text(encoding="utf-8")
                      for p in Path(__file__).resolve().parents[1].glob("*/_*-common.tex"))
    for m in re.finditer(r"\\ccabbr(?:\[([^\]]*)\])?\{([^}]*)\}\{([^}]*)\}", src + commons):
        flags = m.group(1) or ""
        abbrs.append((m.group(2), m.group(3), "slant" in flags, "bold" in flags))
    with tempfile.TemporaryDirectory() as build:
        out = Path(build) / "cells.txt"
        env = dict(os.environ, TEXINPUTS=f".;{PKG.as_posix()};", CELLCHECK_OUT=str(out))
        r = subprocess.run(["lualatex", "-interaction=nonstopmode", f"-output-directory={build}", tex.name],
                           cwd=tex.parent, env=env, capture_output=True, text=True, encoding="utf-8",
                           errors="replace")
        if r.returncode != 0 or not out.exists():
            sys.exit(f"compile failed (exit {r.returncode}); see {build}")
        lines = out.read_text(encoding="utf-8").splitlines()
    vals = {}
    holes = []   # 期望值还是占位 ?/? 的格（按格号顺序 = 文档里 ?/? 出现的顺序；已填好的格跳过，2026-11-08）
    for line in lines:
        m = GOT.match(line)
        if not m:
            continue
        n, got = int(m.group(1)), m.group(2)
        if m.group(3) != "?":
            continue
        holes.append(n)
        gl = GLYPH.findall(got)
        if not gl or any(g[3] for g in gl):
            vals[n] = "L2/MISSING"
            continue
        cp, ps, flags, _ = gl[0]
        slant, bold = "+slant" in flags, "+bold" in flags
        hit = [a for a in abbrs if a[1] == ps and a[2] == slant and a[3] == bold]
        if not hit:
            vals[n] = f"?/?{ps}{flags.replace(' ', '')}"
            continue
        short = hit[0][0]
        lev = levels.get(short, "L1")
        vals[n] = f"{lev}/{short}/{cp}" if lev == "L0" else f"{lev}/{short}"
    count = [0]

    def repl(_):
        count[0] += 1
        return vals.get(holes[count[0] - 1], "?/?") if count[0] <= len(holes) else "?/?"
    new = re.sub(r"\?/\?", repl, src)
    tex.write_bytes(new.encode("utf-8"))
    print(f"filled {count[0]} cells in {tex.name}; unmatched: "
          + ", ".join(f"{n}={v}" for n, v in sorted(vals.items()) if v.startswith("?")))


if __name__ == "__main__":
    main()
