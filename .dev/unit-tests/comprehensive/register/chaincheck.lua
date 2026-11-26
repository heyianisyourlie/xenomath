-- register/ 自检助手：某个家族名的字体登记进了衬线链 / sans 链的哪一边、最终兜底槽是谁。
-- 依赖 ../_lib/anchorcheck.lua 的 anchor_expect（先 dofile 它）。
local I = xenomath

local function fam_info(fam)
  if type(fam) ~= "number" then return nil end   -- 槽位为空
  local id = node.family_font(fam, 0)
  local f = id and font.getfont(id)
  if not f then return nil end
  local md = f.shared and f.shared.rawdata and f.shared.rawdata.metadata or {}
  return md.familyname, f.psname, f.slant
end

local function in_list(list, family)
  for _, fam in ipairs(list) do
    if fam_info(fam) == family then return true end
  end
  return false
end

-- 正体链（每个注册字体都有一个正体族）里有没有这个家族
function expect_sides(label, family, want_serif, want_sans)
  local got_serif, got_sans = in_list(I.fams_upright, family), in_list(I.sans.upright, family)
  anchor_expect(got_serif == want_serif and got_sans == want_sans, string.format(
    "%s: serif=%s sans=%s (expected serif=%s sans=%s)", label, tostring(got_serif), tostring(got_sans),
    tostring(want_serif), tostring(want_sans)))
end

-- 最终兜底槽：正体族的家族名 + 真斜体族的 psname；family = nil 表示该槽应为空
function expect_final(label, side, family, italic_ps)
  local up = side == "serif" and I.final_upright_fam or I.sans.final.upright
  local it = side == "serif" and I.final_realitalic_fam or I.sans.final.realitalic
  local got_fam = fam_info(up)
  local _, got_it = fam_info(it)
  local ok = got_fam == family and (italic_ps == nil or got_it == italic_ps)
  anchor_expect(ok, string.format("%s: family=%s italic=%s (expected %s / %s)", label, tostring(got_fam),
    tostring(got_it), tostring(family), tostring(italic_ps)))
end

-- 等宽链（2026-11-08，条目 2b）：三条链里各有没有这个家族
function expect_chains(label, family, want_serif, want_sans, want_mono)
  local gs, gn, gm = in_list(I.fams_upright, family), in_list(I.sans.upright, family), in_list(I.mono.upright, family)
  anchor_expect(gs == want_serif and gn == want_sans and gm == want_mono, string.format(
    "%s: serif=%s sans=%s mono=%s (expected %s %s %s)", label, tostring(gs), tostring(gn), tostring(gm),
    tostring(want_serif), tostring(want_sans), tostring(want_mono)))
end
-- 等宽最终兜底槽：家族名 + psname（family = nil 表示应为空）
function expect_final_mono(label, family, ps)
  local got_fam, got_ps = fam_info(I.mono.final.upright)
  anchor_expect(got_fam == family and (ps == nil or got_ps == ps), string.format(
    "%s: family=%s ps=%s (expected %s / %s)", label, tostring(got_fam), tostring(got_ps), tostring(family), tostring(ps)))
end
-- 族号用量：\pn@famnext 从 255 往下分配，返回已经用掉的个数
function famused() return 255 - tex.count["pn@famnext"] end
-- NewCM Math 第二档（衬线兜底附带，\begin{document} 才建）会不会建：看 .sty 的标志宏
function expect_finalmath(label, want)
  local got = token.get_macro("pn@finalmath@want") == "1"
  anchor_expect(got == want, string.format("%s: NewCM Math tier wanted=%s (expected %s)", label, tostring(got),
    tostring(want)))
end

-- 合成斜族的倾斜量（luaotfload 的 slant 字段，FakeSlant=0.3 -> 300）
function expect_slant(label, family, slant)
  local got
  for _, list in ipairs({I.default_fakeslant, I.sans.fakeslant}) do
    for _, fam in ipairs(list) do
      local f, _, s = fam_info(fam)
      if f == family then got = s end
    end
  end
  anchor_expect(got == slant, string.format("%s: slant=%s (expected %s)", label, tostring(got), tostring(slant)))
end
