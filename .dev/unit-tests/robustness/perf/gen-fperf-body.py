#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""F 域性能测试：生成长文档正文（.dev/tests/v1-stress/f-perf/）。

产出两份正文片段（均被 f1-runtime.tex / f2-v0.tex / f3-runtime-layer0only.tex 三个外壳
文档 \\input 复用，保证 v0/runtime/空跑对照三次编译面对完全相同的排版负载）：
  - fperf-body-mixed.tex        ：~500 条公式，混合层0（原生 unicode-math）/层2（真斜扩展
                                   字母）/层3（假斜罕见文字）三类字符
  - fperf-body-layer0only.tex   ：同样 ~500 条公式，但只含层0原生字符（空跑对照，量化回调
                                   常数开销——层0 命中时 fam_has 直接放行，不触发任何重指）

字符池取自既有 A2/A3 域测试文件（`.dev/tests/v1-stress/a-charset/a2-layer2.tex`/
`a3-layer3.tex`）已验证过的字符，不新造未测试过的码位。
"""
import random

LAYER0 = list("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ") + \
    list("\\alpha\\beta\\gamma\\delta\\epsilon\\theta\\lambda\\mu\\pi\\sigma\\phi\\omega".split("\\")[1:])
LAYER2 = list("тͱϏϐϘϙϞϟϠϡꞙʌ")
LAYER3 = ["Ꭲ", "Ᏸ", "Ꮣ", "Ꮄ", "Ꭶ", "ꗓ", "𐘀", "𐙧", "Ϣ", "ϥ", "Ϩ", "ϩ", "Ⲁ", "ⲁ"]

OPS = ["+", "-", "=", "\\cdot", "\\times", "\\leq", "\\to"]


def layer0_token(rng):
    t = rng.choice(LAYER0)
    return t if len(t) == 1 else "\\" + t


def gen_formula(rng, mixed):
    a = layer0_token(rng)
    op = rng.choice(OPS)
    b = layer0_token(rng)
    if mixed and rng.random() < 0.5:
        extra = rng.choice(LAYER2 + LAYER3)
        return f"${a} {op} {b} {op} {extra}$"
    return f"${a} {op} {b}$"


def gen_body(count, mixed, seed=42):
    rng = random.Random(seed)
    lines = []
    for i in range(count):
        lines.append(gen_formula(rng, mixed))
        if (i + 1) % 8 == 0:
            lines.append("")  # 段落换行，避免整篇变成一行导致排版本身失真
    return "\n".join(lines) + "\n"


def main():
    count = 500
    with open("fperf-body-mixed.tex", "w", encoding="utf-8") as f:
        f.write(gen_body(count, mixed=True))
    with open("fperf-body-layer0only.tex", "w", encoding="utf-8") as f:
        f.write(gen_body(count, mixed=False))
    print(f"generated {count} formulas x2 (mixed / layer0only)")


if __name__ == "__main__":
    main()
