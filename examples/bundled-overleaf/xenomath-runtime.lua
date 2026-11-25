-- xenomath-runtime.lua —— v1 运行时覆盖驱动 fallback（数学侧引擎）。
--
-- 数学侧机制：pre_mlist_to_hlist_filter 遍历数学列，对每个 math_char 查「当前数学族字体
-- 是否实有该字形」；缺则按注册顺序（FBFAMS 链）逐级重指后备数学族的 fam 字段。
-- 层0 = 当前族有字形（unicode-math 原生路由，零触碰）；层1 = 只对裸字符/\mathit 这条
-- 默认路径生效，分三级：(a) 主字体真斜体字重（M.mathit_fam，探测得来）有字形 → 直接用；
-- (b) 用户显式 \registermathfontname 声明过，family 0 现场 FakeSlant 克隆
-- （M.layer1_fakeslant_fam）有字形 → 用克隆（比直接查 family 0 原生字形更可能真正倾斜，
-- 见 conversationlog：实测 family 0 对表外字符大概率只是正体复制，非真斜体设计）；
-- (c) 都没声明/都没有 → 退回 family 0 原生字形直接用（不假斜，向后兼容未调用
-- \registermathfontname 的文档）。三级都失败，或不是默认路径，才进两轮链式回退（合并原"层2/层3"——两者在代码层面从来就是同一条扁平链，只是
-- 注册时一次性定死真斜体/假斜体策略；实测 7 款数学字体证实"层1命中≠真斜体"是结构性
-- 现象后，改成注册时自动探测每个字体有没有真斜体，运行时分两轮扫：第一轮扫全部探测到
-- 真斜体的候选，全灭了才进第二轮扫"至少有正体、假斜顶上"的候选，见 fix() 与 .sty 的
-- \pn@addnf）。\mathrm/\mathbf 不吃层1——它们各自命中的族本就是用户主字体的正体/粗体
-- 字重（unicode-math 自身路由决定，非本包逻辑），已经起到同等作用；\mathbfit 没有
-- unicode-math 路由可蹭，主字体粗斜体字重改由 .sty 侧主动构建（\bfseries\itshape 抓取），
-- 同样在链前优先查。链上全无字形 → 不动 noad（静默，同 v0 盲区行为；debug 模式下告警）。
--
-- 范围声明：本包只管**数学模式**。正文/prose 环境永远不提供任何工具（不管自动还是显式
-- 调用型）——字符渲染完全由用户自行负责，如同 CJK 需要用户自己 \setCJKmainfont。曾经有
-- 一个显式正体工具 `\up{}`，因 `\mathrm{}` 现在已经能正确处理后备字符（见下）而退役——
-- 公式内直接写 `\mathrm{<text>}` 即可，不需要专门的替代命令；正文场景本就不在范围内，
-- 没有替代品，也不打算再造一个（详见 known_pits.md 与 REPORT.md 的退役记录）。
--
-- TeX 侧接口：
--   xenomath.register_default_realitalic(fam)  默认路径第一轮候选（真斜体，探测到/
--                                                    声明真斜体时注册，优先级=注册顺序）
--   xenomath.register_default_fakeslant(fam)   默认路径第二轮候选（假斜体/显式 upright，
--                                                    第一轮全灭才查，优先级=注册顺序）
--   xenomath.register_family_upright(fam)  同上，正体重指链（供 \mathrm/\mathup 用）
--   xenomath.register_family_bold(fam)     同上，粗体重指链（供 \mathbf 用）
--   xenomath.register_family_bolditalic(fam) 同上，粗斜体重指链（供 \mathbfit/\symbfit 用）
--   xenomath.set_alphabet_fam(which, fam)  登记 \mathrm/\mathit/\mathbf 各自探测出的族号
--                                               （which = "rm"/"it"/"bf"，见 .sty 侧一次性探针）
--   xenomath.set_mainfont_bfit_fam(fam)    登记 \mathbfit 用的主字体粗斜体族号（主动
--                                               构建，非探测，见 .sty 侧 \pn@capturemainbfit）
--   xenomath.set_layer1_fakeslant_fam(fam) 登记层1第二轮用的 family 0 FakeSlant 克隆
--                                               族号（用户显式调用 \registermathfontname
--                                               才会注册，见 .sty）
--   xenomath.style_attr_id                 LuaTeX attribute 编号（数字常量，模块加载时
--                                               分配），供 .sty 侧向 unicode-math 内部样式切换
--                                               token list 插桩时构造 \attribute<N>=<value>
--   xenomath.enable()                      注册数学侧回调（幂等）
--   xenomath.set_debug(true)                编译日志输出重指过程
xenomath = xenomath or {}
local M = xenomath

M.debug = false
M.default_realitalic = {}  -- 默认路径第一轮：注册时探测到/声明真斜体的候选，按优先级
M.default_fakeslant = {}   -- 默认路径第二轮：只有正体（含显式 upright 声明）的候选，按优先级
M.fams_upright = {}     -- \mathrm/\mathup 命中时用的正体重指链
M.fams_bold = {}        -- \mathbf 命中时用的粗体重指链
M.fams_bolditalic = {}  -- \mathbfit/\symbfit 命中时用的粗斜体重指链
M.mathrm_fam = nil     -- \mathrm/\mathup 专属族号（运行时探测，见 .sty）
M.mathit_fam = nil     -- \mathit 专属族号（探测出来仅用于 debug 可读性，重指仍走默认链）
M.mathbf_fam = nil     -- \mathbf 专属族号
M.mainfont_bfit_fam = nil  -- \mathbfit 用的主字体粗斜体族号（主动构建，非探测，见 .sty）
M.layer1_fakeslant_fam = nil  -- 层1第二轮：family 0 的现场 FakeSlant 克隆族号（用户显式
                               -- \registermathfontname 声明才有，未声明保持 nil，见 .sty）

-- \mathbfit/整个 \sym... 系列被动无信号（fam 不变、码位对后备字符也不变，已实测确认，见
-- REPORT.md 与 .consult/tasks/completed/task-002-mathbfit-signal-detection）。主动插桩：
-- 向 unicode-math 内部样式切换 token list（g__um_switchto_<style>_tl，私有 API，.sty 侧
-- 挂载时做存在性门禁）追加局部 attribute 赋值，标记随后建立的 math_char 节点。这里只分配
-- attribute 编号本身，具体赋值由 .sty 侧完成（TeX 层面才能拿到 unicode-math 的内部 token
-- list 名字）。四个样式值与 .sty 侧插桩代码一一对应，不在这里改动就不需要同步改 .sty。
M.style_attr_id = luatexbase.new_attribute("xenomath.mathstyle")
local STYLE_UP, STYLE_IT, STYLE_BF, STYLE_BFIT = 1, 2, 3, 4

local MATH_CHAR = node.id("math_char")
local NOAD      = node.id("noad")
local ACCENT    = node.id("accent")
local RADICAL   = node.id("radical")
local FRACTION  = node.id("fraction")

local function dbg(fmt, ...)
  if M.debug then
    texio.write_nl("xenomath: " .. string.format(fmt, ...))
  end
end

-- 数学族 fam 在 text 尺寸档的字体是否实有码位 ch（nullfont/未挂族防御）
local function fam_has(fam, ch)
  local fid = tex.getfontoffamily(fam, 0)
  if not fid or fid <= 0 then return false end
  local f = font.getfont(fid)
  return f and f.characters and f.characters[ch] ~= nil
end

-- 原生 unicode-math 的 \mathrm{} 缺陷（我们顺手补掉，不是后备字符专属逻辑）：
-- 数学斜体希腊字母（\alpha 等，Unicode 没有独立的"数学正体希腊字母"码位区块）→
-- 换算回基础希腊码位（fam 0 原生数学字体实测两种码位都收录）。经验数据来自
-- .dev/tests/v1-stress/c-mixed/probe-greek-codepoints.tex（全部 24 大写+24 小写实测）与
-- probe-greek-variants.tex（epsilon/phi/sigma/pi 各自 var/非 var 两种字形，fam 0 都收录，
-- 按 LaTeX 惯常语义配对：\epsilon/\phi/\pi 配"常规"码位，\varepsilon/\varphi/\varpi 配
-- "符号变体"码位——两边字形都存在、不会缺字，配对本身只是审美取舍，非功能性风险）。
-- 小写：\mathrm 不换码位（裸打已经是斜体样式码位，\mathrm 也不换，只把 fam 指错）；
-- 大写：\mathrm 反而**把本来已经正确的正体码位换成了斜体样式码位**（bare Γ 用 U+0393，
-- \mathrm{\Gamma} 却变成 U+1D6E4）——同一张表统一处理这两种方向，键都是"\mathrm 传下来的
-- 那个码位"，值是"fam 0 里能正确显示为正体的基础码位"。
local GREEK_ITALIC_TO_UPRIGHT = {
  -- 小写
  [0x1D6FC]=0x03B1, [0x1D6FD]=0x03B2, [0x1D6FE]=0x03B3, [0x1D6FF]=0x03B4,
  [0x1D700]=0x03F5, [0x1D701]=0x03B6, [0x1D702]=0x03B7, [0x1D703]=0x03B8,
  [0x1D704]=0x03B9, [0x1D705]=0x03BA, [0x1D706]=0x03BB, [0x1D707]=0x03BC,
  [0x1D708]=0x03BD, [0x1D709]=0x03BE, [0x1D70A]=0x03BF, [0x1D70B]=0x03C0,
  [0x1D70C]=0x03C1, [0x1D70D]=0x03C2, [0x1D70E]=0x03C3, [0x1D70F]=0x03C4,
  [0x1D710]=0x03C5, [0x1D711]=0x03D5, [0x1D712]=0x03C7, [0x1D713]=0x03C8,
  [0x1D714]=0x03C9, [0x1D716]=0x03B5, [0x1D719]=0x03C6, [0x1D71B]=0x03D6,
  -- 大写
  [0x1D6E2]=0x0391, [0x1D6E3]=0x0392, [0x1D6E4]=0x0393, [0x1D6E5]=0x0394,
  [0x1D6E6]=0x0395, [0x1D6E7]=0x0396, [0x1D6E8]=0x0397, [0x1D6E9]=0x0398,
  [0x1D6EA]=0x0399, [0x1D6EB]=0x039A, [0x1D6EC]=0x039B, [0x1D6ED]=0x039C,
  [0x1D6EE]=0x039D, [0x1D6EF]=0x039E, [0x1D6F0]=0x039F, [0x1D6F1]=0x03A0,
  [0x1D6F2]=0x03A1, [0x1D6F4]=0x03A3, [0x1D6F5]=0x03A4, [0x1D6F6]=0x03A5,
  [0x1D6F7]=0x03A6, [0x1D6F8]=0x03A7, [0x1D6F9]=0x03A8, [0x1D6FA]=0x03A9,
}

-- \mathrm/\mathup/\mathbf 各自把内容路由到 unicode-math 自己的专属族（与字符本身无关，
-- 实测证实：mc.fam 在到达这里之前已经被换成该命令的专属族号），链上没有覆盖时该族的
-- 字体（通常是主文本字体）大概率也没有这个字符——这正是「层0 放行」检测不到、需要走
-- 后备链的触发点。按原始 fam 命中哪个探测出的族号，选用对应的重指链：
--   命中 mathrm_fam → 正体链（fams_upright）；命中 mathbf_fam → 粗体链（fams_bold）；
--   其余（含 mathit_fam、原生默认族、无法识别的族）→ 默认链（fams，本就是斜体，
--   \mathit 语义正好是斜体，直接复用不需要单独建链）。
--
-- \mathbfit 与全部 \sym... 系列对 fam 不产生信号（原生靠 Unicode 样式码位替换或压根不处理，
-- 都不换族），fam 层面查不出来；用 attribute 兜底——.sty 侧向 unicode-math 内部样式切换
-- token list 插桩，给随后建立的节点打样式标记（见 .consult/tasks/completed/
-- task-002-mathbfit-signal-detection 的探路结论）。attribute 只在 fam 信号完全没命中时才
-- 查（即 chain 仍是默认链的时候）——\mathrm/\mathit/\mathbf 已经被 fam 信号正确分流，
-- attribute 即使同时存在也不会被这里读到，两套信号不冲突、不重复处理。
--
-- 两层兜底（只在命中 mathrm_fam/mathbf_fam，或 attribute 命中 up/bf/bfit 样式，且自身
-- 重指链未命中时才触发，对后备字符是安全 no-op——fam 0 从不收录后备字符，不会误伤）：这些
-- 是 unicode-math 自己的实现缺陷/限制，我们顺手当作默认超集补掉，不是后备字符专属逻辑，
-- 见 REPORT.md D 域记录。
--   ① 希腊字母正体修复：命中上面的表就换码位 + 转 fam 0，实现真正的正体渲染（不只是不崩）。
--   ② 通用符号兜底（hbar/beth/wp 等"没有样式变体"的数学符号）：码位不变，直接查 fam 0——
--      这类符号本来就不该被样式命令影响外观，回退到原生渲染就是正确行为。
local function fix(mc)
  if fam_has(mc.fam, mc.char) then return end     -- 层0：能渲染，放行
  dbg("fam %d lacks U+%04X", mc.fam, mc.char)
  local is_rm = M.mathrm_fam and mc.fam == M.mathrm_fam
  local is_bf = M.mathbf_fam and mc.fam == M.mathbf_fam
  local is_default = true    -- 裸字符/\mathit 自身失败后的默认路径，未被下面任何分支改判
  local chain = nil          -- 仅 rm/bf/bfit 三条专属路径使用，默认路径走两轮扫描不需要它
  local via_attr = false
  local is_bfit = false
  if is_rm then
    chain = M.fams_upright; is_default = false
  elseif is_bf then
    chain = M.fams_bold; is_default = false
  else
    -- fam 没给信号：查 attribute（\mathbfit/\sym... 系列的唯一信号来源）。
    local style = node.get_attribute(mc, M.style_attr_id)
    if style == STYLE_UP then
      chain = M.fams_upright; is_rm = true; via_attr = true; is_default = false
    elseif style == STYLE_BF then
      chain = M.fams_bold; is_bf = true; via_attr = true; is_default = false
    elseif style == STYLE_BFIT then
      chain = M.fams_bolditalic; via_attr = true; is_bfit = true; is_default = false
    end
    -- style == STYLE_IT 或无标记：留在默认路径（\mathit/\symit 语义正好是斜体，
    -- 直接复用；无标记 = 裸打，本来就该走默认路径）。
  end
  -- 层1：仅默认路径（裸字符/\mathit）才查，三级优先级（见文件头注释）。
  -- \mathrm/\mathbf 已经各自命中主字体正体/粗体字重（见上方文件头注释），不需要走这步。
  if is_default then
    -- (a) 主字体真斜体字重：探测得来（M.mathit_fam），命中即真斜体，不需要任何假斜。
    if M.mathit_fam and fam_has(M.mathit_fam, mc.char) then
      mc.fam = M.mathit_fam
      dbg("  -> U+%04X re-pointed to fam %d (mathit real italic, layer1a)", mc.char, M.mathit_fam)
      return
    end
    -- (b)/(c) family 0（用户 \setmathfont 选定的数学字体本身）有这个字形，才谈得上层1
    -- 命中；家族本身没有则直接跳过整个层1，落进下面的两轮默认链。
    if fam_has(0, mc.char) then
      if M.layer1_fakeslant_fam and fam_has(M.layer1_fakeslant_fam, mc.char) then
        mc.fam = M.layer1_fakeslant_fam
        dbg("  -> U+%04X re-pointed to fam %d (family 0 fakeslant clone, layer1b)",
            mc.char, M.layer1_fakeslant_fam)
      else
        mc.fam = 0
        dbg("  -> U+%04X re-pointed to fam 0 (chosen math font, layer1c, unslanted)", mc.char)
      end
      return
    end
  end
  -- \mathbfit 等效层：unicode-math 对它不转 fam，没有路由可探，主字体粗斜体字重改由
  -- .sty 侧主动构建（\bfseries\itshape 抓取，见 xenomath.sty 的 \pn@capturemainbfit），
  -- 这里优先查，查不到才落进下面的 fams_bolditalic 链（Noto Serif Bold-Italic 起）。
  if is_bfit and M.mainfont_bfit_fam and fam_has(M.mainfont_bfit_fam, mc.char) then
    mc.fam = M.mainfont_bfit_fam
    dbg("  -> U+%04X re-pointed to fam %d (main font bold-italic)", mc.char, M.mainfont_bfit_fam)
    return
  end
  if is_default then
    -- 默认路径两轮扫描（合并原"层2/层3"——两者在代码层面从来就是同一条扁平链，注册时
    -- 一次性定死真斜体/假斜体策略，见 .sty 的 \pn@addnf；这里改成两轮，不再要求用户
    -- 在注册时手动声明策略）：
    --   第一轮：扫全部注册字体里探测到/声明为真斜体的候选，谁先命中用谁；
    --   第二轮：第一轮全灭才进，扫"至少有正体、需要假斜"的候选（含显式 upright 声明、
    --           不假斜直接用）。
    for _, fam in ipairs(M.default_realitalic) do
      if fam_has(fam, mc.char) then
        mc.fam = fam
        dbg("  -> U+%04X re-pointed to fam %d (default chain, real italic)", mc.char, fam)
        return
      end
    end
    for _, fam in ipairs(M.default_fakeslant) do
      if fam_has(fam, mc.char) then
        mc.fam = fam
        dbg("  -> U+%04X re-pointed to fam %d (default chain, fakeslant/upright)", mc.char, fam)
        return
      end
    end
  else
    for _, fam in ipairs(chain) do
      if fam_has(fam, mc.char) then
        mc.fam = fam
        dbg("  -> U+%04X re-pointed to fam %d%s", mc.char, fam, via_attr and " (via attribute)" or "")
        return
      end
    end
  end
  if is_rm then
    local base = GREEK_ITALIC_TO_UPRIGHT[mc.char]
    if base and fam_has(0, base) then
      mc.char = base
      mc.fam = 0
      dbg("  -> Greek upright remap U+%04X -> U+%04X in native fam 0", mc.char, base)
      return
    end
  end
  if (is_rm or is_bf or via_attr) and fam_has(0, mc.char) then
    mc.fam = 0
    dbg("  -> fallback to native fam 0 (unchanged glyph, no style variant exists)")
    return
  end
  dbg("  !! no fallback family has U+%04X", mc.char)
end

-- RADICAL 独有 degree 字段（\sqrt[n]{...} 的根指数 n，实测字段名，见 B4 测试踩坑）：
-- node.fields("radical") = id,subtype,attr,nucleus,sub,sup,left,degree,width,options。
-- nucleus/sub/sup 三字段通用于 NOAD/ACCENT/RADICAL，degree 只有 RADICAL 有——用同一循环
-- 顺手带上，对 NOAD/ACCENT 该字段本就是 nil，被下面的 `if v then` 挡住，无副作用。
local NUCLEUS_FIELDS = { "nucleus", "sub", "sup", "degree" }

local function walk(head)
  for n in node.traverse(head) do
    local id = n.id
    if id == NOAD or id == ACCENT or id == RADICAL then
      for _, fld in ipairs(NUCLEUS_FIELDS) do
        local v = n[fld]
        if v then
          if v.id == MATH_CHAR then
            fix(v)
          elseif v.head then                       -- sub_mlist 递归
            walk(v.head)
          end
        end
      end
    elseif id == FRACTION then
      for _, fld in ipairs { "num", "denom" } do
        local v = n[fld]
        if v and v.head then walk(v.head) end
      end
    end
  end
  return head
end

function M.register_default_realitalic(fam)
  M.default_realitalic[#M.default_realitalic + 1] = fam
end

function M.register_default_fakeslant(fam)
  M.default_fakeslant[#M.default_fakeslant + 1] = fam
end

function M.register_family_upright(fam)
  M.fams_upright[#M.fams_upright + 1] = fam
end

function M.register_family_bold(fam)
  M.fams_bold[#M.fams_bold + 1] = fam
end

function M.register_family_bolditalic(fam)
  M.fams_bolditalic[#M.fams_bolditalic + 1] = fam
end

function M.set_alphabet_fam(which, fam)
  if which == "rm" then M.mathrm_fam = fam
  elseif which == "it" then M.mathit_fam = fam
  elseif which == "bf" then M.mathbf_fam = fam
  end
  dbg("alphabet fam registered: %s -> %d", which, fam)
end

function M.set_mainfont_bfit_fam(fam)
  M.mainfont_bfit_fam = fam
  dbg("main font bold-italic fam registered: %d", fam)
end

function M.set_layer1_fakeslant_fam(fam)
  M.layer1_fakeslant_fam = fam
  dbg("layer1 fakeslant fam registered: %d", fam)
end

function M.set_debug(b)
  M.debug = not not b
end

local enabled = false
function M.enable()
  if enabled then return end
  enabled = true
  luatexbase.add_to_callback("pre_mlist_to_hlist_filter",
    function(head) return walk(head) end,
    "xenomath.mathfallback")
end

-- 一次性探针用：找出丢弃公式里第一个 math_char 的 fam，供 .sty 侧的
-- \pn@probealphabetfam 探测 \mathrm/\mathit/\mathbf 各自专属族号（运行时探测，不硬编码，
-- 见 .sty 内 \pn@probealphabetfam 的完整说明与 known_pits.md）。与 M.enable() 注册的真正
-- 重指回调（"xenomath.mathfallback"）在同一个 pre_mlist_to_hlist_filter 事件上共存，
-- 互不影响——探针用的字符是原生字符（有真实覆盖），重指回调对它是层0直接放行。
M.__captured_fam = nil
function M.__capture_next_fam(head)
  for n in node.traverse(head) do
    local id = n.id
    if id == NOAD or id == ACCENT or id == RADICAL then
      local v = n.nucleus
      if v and v.id == MATH_CHAR then
        M.__captured_fam = v.fam
        return head
      end
    end
  end
  return head
end
