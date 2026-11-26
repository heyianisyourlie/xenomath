-- cellcheck.lua —— 对照表的逐格检查（2026-11-03 起，comprehensive/ 表格化测试用；TeX 接口见 cellcheck.tex）。
--
-- 结果表的每个格子打一个属性值（格子编号），shipout 时只收集带这个编号的字形，跟该格登记的期望比：
-- 字体 PostScript 名 + 有没有合成斜 / 合成粗（+ 可选的码位）。原始字形表、说明文字里出现同一个字不会被
-- 数进来——anchorcheck.lua 按"第 n 次出现"匹配，表格化文档用不了。
-- 输出沿用 anchorcheck 的 "ANCHOR-CHECK PASS|FAIL ..." 与 SUMMARY 行，selfcheck.py 直接认。
cellcheck = {}

local attr = luatexbase.new_attribute("cellcheck")
tex.sprint("\\global\\attributedef\\ccattr=" .. attr .. "\\relax")

local abbrs = {}   -- 简称 -> {ps =, slant = bool, bold = bool}；简称 MISSING = 缺字（不出字形，或字体里没有这个字）
local cells = {}   -- 格子编号 -> {abbr =, cp =, label =}
local ncells = 0
local got = {}     -- 格子编号 -> {{cp =, ps =, slant =, bold =, missing =}, ...}
local extra = {}   -- 其他断言 {ok, msg}

-- flags 写 "slant=0.15" 时另比合成斜的确切斜度（测注册选项 fakeslant= 的数值确实生效）
function cellcheck.abbr(short, ps, flags)
  abbrs[short] = {ps = ps, slant = flags:find("slant") ~= nil, bold = flags:find("bold") ~= nil,
                  slantval = tonumber(flags:match("slant=([%d%.]+)"))}
end

-- 跟纯 unicode-math 的核对（2026-11-05，native-style 对照表）：selfcheck.py 把 native* 文档另加 \ccvanilla 编一遍
-- （不加载本包），两遍都设环境变量 CELLCHECK_DUMP，各自把每格的字形写进文件，再逐格比。有意跟上游不同的格子
-- （如 plan Q7 的 Cambria 真粗体）在文档里用 \directlua{cellcheck.novanilla = true} ... = false 圈起来，不参与比较；
-- 设成字符串时只排除标签里含这个字符串的格子（如 "\\mathbf {" = 整列 \mathbf）。
cellcheck.novanilla = false
function cellcheck.cell(n, short, cp, label)
  local nv = cellcheck.novanilla
  cells[n] = {abbr = short, cp = (cp ~= "" and tonumber(cp, 16) or nil), label = label,
              novanilla = nv == true or (type(nv) == "string" and label:find(nv, 1, true) ~= nil)}
  if n > ncells then ncells = n end
end

function cellcheck.assert(ok, msg) extra[#extra + 1] = {ok, msg} end

-- 内部角色检查（从 anchorcheck 的 anchor_expect_role 搬来）：某个本包建的族装的是不是预期家族的字体。
-- 有些角色建了却不一定在表里用上（例如 range 字体的搭档），逐格检查看不到，就用这个。
function cellcheck.role(label, fam, family)
  local id = type(fam) == "number" and node.family_font(fam, 0) or nil
  local f = id and font.getfont(id)
  local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata
  local got = md and md.familyname
  cellcheck.assert(got == family, string.format("%s: role fam=%s family=%s (expected %s)",
    label, tostring(fam), tostring(got), family))
end

local function describe(fid)
  local f = font.getfont(fid)
  if not f then return "?", false, false, nil end
  local feat = f.specification and f.specification.features and f.specification.features.normal or {}
  local slant = tonumber(feat.slant) or 0
  local emb = tonumber(feat.embolden) or 0
  return f.psname or f.fullname or f.name or "?", slant ~= 0, emb ~= 0, f, slant
end

-- 字面检查（从 bfit/b10、b12 搬）：某个族装的字面 PostScript 名 + 有没有合成斜 / 合成粗。
function cellcheck.face(label, fam, ps, slant, bold)
  local id = type(fam) == "number" and node.family_font(fam, 0) or nil
  local gps, gs, gb = describe(id or -1)
  if not id then gps = nil end
  cellcheck.assert(gps == ps and gs == slant and gb == bold, string.format(
    "%s: fam=%s ps=%s slant=%s bold=%s (expected %s %s %s)", label, tostring(fam), tostring(gps),
    tostring(gs), tostring(gb), ps, tostring(slant), tostring(bold)))
end

local glyph_id, hlist_id, vlist_id = node.id("glyph"), node.id("hlist"), node.id("vlist")
local function walk(head)
  for n in node.traverse(head) do
    if n.id == glyph_id then
      local v = node.has_attribute(n, attr)
      if v then
        local ps, sl, bd, f, slv = describe(n.font)
        local t = got[v] or {}
        got[v] = t
        t[#t + 1] = {cp = n.char, ps = ps, slant = sl, bold = bd, slantval = slv,
                     missing = not (f and f.characters and f.characters[n.char])}
      end
    elseif (n.id == hlist_id or n.id == vlist_id) and n.head then
      walk(n.head)
    end
  end
end
luatexbase.add_to_callback("pre_shipout_filter", function(box)
  walk(box.head or box.list)
  return true
end, "cellcheck")

local function show(g)
  return string.format("U+%04X %s%s%s%s", g.cp, g.ps, g.slant and " +slant" or "", g.bold and " +bold" or "",
    g.missing and " (missing)" or "")
end

luatexbase.add_to_callback("stop_run", function()
  local pass, fail = 0, 0
  -- 设了环境变量 CELLCHECK_OUT 就另把每行写进那个文件（日志会按 79 列折行，回填期望值时不好读）
  local out = os.getenv("CELLCHECK_OUT") and io.open(os.getenv("CELLCHECK_OUT"), "w")
  local function report(ok, msg)
    if ok then pass = pass + 1 else fail = fail + 1 end
    texio.write_nl("term and log", "ANCHOR-CHECK " .. (ok and "PASS " or "FAIL ") .. msg)
    if out then out:write((ok and "PASS " or "FAIL ") .. msg .. "\n") end
  end
  for n = 1, ncells do
    local c = cells[n]
    local gs = got[n] or {}
    local descs = {}
    for _, g in ipairs(gs) do descs[#descs + 1] = show(g) end
    local ok
    if c.abbr == "MISSING" then
      ok = true
      for _, g in ipairs(gs) do ok = ok and g.missing end
    else
      local e = abbrs[c.abbr]
      ok = e ~= nil and #gs > 0
      for _, g in ipairs(gs) do
        ok = ok and not g.missing and g.ps == e.ps and g.slant == e.slant and g.bold == e.bold
             and (c.cp == nil or g.cp == c.cp)
             and (e.slantval == nil or math.abs(g.slantval - e.slantval) < 1e-6)
      end
    end
    report(ok, string.format("cell %d %s: got [%s], expected %s%s", n, c.label,
      #descs > 0 and table.concat(descs, "; ") or "no glyph", c.abbr,
      c.cp and string.format(" U+%04X", c.cp) or ""))
  end
  for _, x in ipairs(extra) do report(x[1], x[2]) end
  if out then out:close() end
  -- 每格字形导出（跟纯 unicode-math 核对用，见上方 cellcheck.novanilla）：编号 \t 标签 \t 不比较=1 \t 字形们
  local dump = os.getenv("CELLCHECK_DUMP") and io.open(os.getenv("CELLCHECK_DUMP"), "w")
  if dump then
    for n = 1, ncells do
      local descs = {}
      for _, g in ipairs(got[n] or {}) do descs[#descs + 1] = show(g) end
      dump:write(string.format("%d\t%s\t%s\t%s\n", n, cells[n].label, cells[n].novanilla and "1" or "0",
        table.concat(descs, "; ")))
    end
    dump:close()
  end
  texio.write_nl("term and log", string.format("ANCHOR-CHECK SUMMARY pass=%d fail=%d", pass, fail))
end, "cellcheck-summary")
