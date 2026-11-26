# robustness/ —— 稳健性测试

原 `v1-stress/`（Phase 2 压测，2026-07），2026-11-20 Phase 5 批 1 改名整理。`comprehensive/` 管"每个字、每个命令落在哪"，
这里管"本包放进真实文档里不出事"：不干扰原生排版、各种数学结构、跟常用宏包共存、自包含部署、性能。

## 怎么跑

跟 `comprehensive/` 一样用 `comprehensive/selfcheck.py`（默认目录已包括这里的六组）：

```
python .dev/unit-tests/comprehensive/selfcheck.py robustness/invariant      # 单组（路径相对 .dev/unit-tests/）
python .dev/unit-tests/comprehensive/selfcheck.py                           # 全部（comprehensive + robustness）
```

全量回归 `.dev/tests/cambria-bold-fix/regress.py` 也会逐字形比这里的文件。

## 判据怎么写

每份测试加载 `_lib/robustcheck.lua`，在导言区写期望，编译结束时逐条检查、打 `ANCHOR-CHECK PASS|FAIL`：

- `robust_lands{[cp] = "PSName"}`：这个码位的每一处都落在这个字体（`"PSName/0.2"` 连合成斜一起查）；
- `robust_avoids{"Noto", "NewCM"}`：没有字落到这些前缀的字体（"本包没插手"）；
- `robust_sequence{{cp, "PSName"}, ...}`：按出现顺序查（同一个字在不同场合该落不同字体时用）；
- `robust_size{[cp] = 5}`：这个码位的每一处都是这个字号（pt）；
- `robust_expect(条件, 说明)`：其他（如 e10 的诊断回调触发过）。

另有三种注释给 selfcheck 读：`% selfcheck-missing: <n>`（log 里 Missing character 的行数）、`% selfcheck-vanilla-same`
（装 / 不装本包各编译一遍，逐字形全同）、`% selfcheck-expect-error: <文字>`（必须编译失败、log 里有这句——测故意报的错）。期望值取自整理时的回归 `rp3`（已人工核对过合理），以后行为有意改变时照改。

## 目录

| 目录 | 测什么 | 原 v1-stress |
|---|---|---|
| `invariant/` | 不含后备字符的文档装不装本包全同（`a0-invariant`）；全套字母表留在第 0 级（`a1-alphabets`）；正文不管（`text-no-load` 缺字、`text-with-load-manual` 用户自己切字体） | a0、a1、text-decoupling |
| `structures/` | 重音 / 根号、上下标、定界符、amsmath 环境、综合压测里的后备字（b1–b5）；`\mathchoice` 分支（b6）；`\text{}` 缺字而 `\mathrm{}` 正体（c1）；多文字混排与 `\verb`（c2）；正文路线的字号跟用户正文字体的 `Scale=`（c3）；主公式字体 `Scale=` 时补出的字（含上下标）跟着缩（c4）；主公式字体 `Path=` 加载时 `\mathbf` 用它自己（c5，编译时把 LM Math 复制进 `_c5-fonts/`）；按文件名加载 New Computer Modern 时内建搭档照样认得（c6）；正文路线粗体 / 粗斜按全名补找时也跟 `Scale=`（c7）；最终兜底换成没有真斜体的字体时旧兜底的真斜体档一并换掉（c8）；range= 样式前缀子集里写符号命令（c9） | b、c1、c2（原名 c2-spchar-mixed）；b6、c3 为 2026-11-20 task-019 新加；c4、c5 为 task-020 新加；c6 为 task-024 新加；c7、c8 为 task-026 新加；c9 为 task-027 新加 |
| `compat/` | 跟 mathtools、siunitx、hyperref、cleveref、tikz / pgfplots、booktabs / array、caption、microtype、physics 共存（e1–e9）；另挂一个 `pre_mlist_to_hlist_filter` 回调互不干扰（e10）；`\setmathfont` 带 unicode-math 自己的选项与 `version=bold`（e11）；`mathrm=text` / `native-style` 下 `\sin`、`\operatorname`、`\DeclareMathOperator` 用正文字体（e12，e13 比装 / 不装本包）；写在 unicode-math 包选项里的 `math-style=` / `mathrm=` 不被本包默认值盖掉（e14）；写在两包之间的 `\unimathsetup{math-style=upright}` 也不被盖掉（e15）；`math-style=upright` / `french` 下 range 交出去的字母与表外字母跟着保持正体（e16、e17）；`\setmathfont` 之后改 math-style 跟 unicode-math 一样不生效（e18）；`mathbf=text` 下 `\mathbf` 的符号也不受 range 影响（e19） | e1–e10；e11 task-019、e12 / e13 task-020、e14 task-022、e15 task-024、e16 / e17 task-027、e18 / e19 task-028 新加 |
| `deploy/path-fonts/` | `\registerfont[path=./notation/fonts/]` 从项目目录加载字体（Overleaf 式部署）；必须在本目录编译 | e13-bundled-runtime |
| `deploy/overleaf-bundled/` | 一份复杂真实文档端到端（取材于物理符号约定笔记），字体随项目携带 | g-overleaf-bundled-e2e |
| `perf/` | 约 500 个公式的长文档：混合负载（f1）与纯第 0 级（f3），`gen-fperf-body.py` 生成正文；只查对错，耗时看回归的 summary | f-perf |
| `limits/` | 资源上限：注册字体多到族号用完时报 "Out of math families" 并结束编译（f1，编译失败才算过） | 2026-11-20 task-019 新加 |

- `_common/`：共享导言区，注册测试用的四种罕见文字字体。`test-preamble.tex`（LM 风格）各测试都在用；
  `test-preamble-cambria.tex`（Cambria 风格）目前没有测试 `\input`，留作参考（`.dev/tests/textroute-nfss/` 照它配）。
- `REPORT-v1-stress.md`：2026-07 的压测报告原文存档（里面的路径、判据是当时的，不再维护）。
