-- Self-checking helper for the layer-1 anchoring tests (Phase 4a item 0, 2026-10-05).
-- Layer 1 = the package's own rescue inside "the font set the document chose"; these tests
-- check that it is anchored on the font layer 0 (unicode-math) actually used.
--
--   anchor_expect_role(label, fam, family)   the role family `fam` holds a font of `family`
--                                            (OpenType family name; nil fam -> FAIL)
--   anchor_expect(ok, msg)                    generic check
--   anchor_expect_glyphs{ {cp, psname, label}, ... }
--                                            at shipout, the n-th occurrence (in reading
--                                            order) of each listed code point is set in
--                                            `psname`; entries are matched in list order
-- Every check prints "ANCHOR-CHECK PASS|FAIL <label> ..." to the log; a summary line
-- "ANCHOR-CHECK SUMMARY pass=<n> fail=<n>" is printed at the end of the run.
local pass, fail = 0, 0

local function report(ok, msg)
  if ok then pass = pass + 1 else fail = fail + 1 end
  texio.write_nl("term and log", "ANCHOR-CHECK " .. (ok and "PASS " or "FAIL ") .. msg)
end

local function fam_font(fam)
  if type(fam) ~= "number" then return nil end
  local id = node.family_font(fam, 0)
  return id and font.getfont(id)
end

function anchor_expect(ok, msg) report(ok, msg) end

function anchor_expect_role(label, fam, family)
  local f = fam_font(fam)
  local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata
  local got = md and md.familyname
  report(got == family, string.format("%s: role fam=%s family=%s (expected %s)",
    label, tostring(fam), tostring(got), family))
end

local expected_glyphs = {}
function anchor_expect_glyphs(list)
  for _, e in ipairs(list) do expected_glyphs[#expected_glyphs + 1] = e end
end

local glyph_id, hlist_id, vlist_id = node.id("glyph"), node.id("hlist"), node.id("vlist")
local seen = {}
local function walk(head)
  for n in node.traverse(head) do
    if n.id == glyph_id then
      local f = font.getfont(n.font)
      seen[#seen + 1] = {cp = n.char, ps = f and (f.psname or f.name) or "?"}  -- TFM fonts: no psname
    elseif (n.id == hlist_id or n.id == vlist_id) and n.head then
      walk(n.head)
    end
  end
end
luatexbase.add_to_callback("pre_shipout_filter", function(box)
  walk(box.head or box.list)
  return true
end, "anchorcheck")

luatexbase.add_to_callback("stop_run", function()
  local pos = 1
  for _, e in ipairs(expected_glyphs) do
    local cp, ps, label = e[1], e[2], e[3] or ""
    local found
    while pos <= #seen do
      local g = seen[pos]; pos = pos + 1
      if g.cp == cp then found = g break end
    end
    report(found and found.ps == ps, string.format("%s: U+%04X -> %s (expected %s)",
      label, cp, found and found.ps or "not found", ps))
  end
  texio.write_nl("term and log", string.format("ANCHOR-CHECK SUMMARY pass=%d fail=%d", pass, fail))
end, "anchorcheck-summary")
