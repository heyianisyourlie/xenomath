-- Self-checking helper for the robustness tests (Phase 5 batch 1, 2026-11-20; the old v1-stress suite judged its
-- results by reading the log or the PDF by hand). Prints the same "ANCHOR-CHECK PASS|FAIL ..." lines and the closing
-- "ANCHOR-CHECK SUMMARY pass=<n> fail=<n>" as comprehensive/_lib/anchorcheck.lua, so selfcheck.py and regress.py
-- read both the same way.
--
--   robust_expect(ok, msg)                  generic check, evaluated when called
--   robust_size{ [cp] = pt, ... }           at the end of the run: every glyph of code point cp is set at that size
--                                           (pt, +-0.01; e.g. a Scale=0.5 text font at 10 pt -> 5)
--   robust_lands{ [cp] = "PSName", ... }    at the end of the run: every glyph of code point cp is set in that font
--                                           (and there is at least one). "PSName/0.2" also requires synthetic slant 0.2
--                                           ("PSName/0" = no synthetic slant)
--   robust_avoids{ "Prefix", ... }          at the end of the run: no glyph is set in a font whose PostScript name
--                                           starts with one of the prefixes (e.g. the registered fallback fonts)
--   robust_sequence{ {cp, "PSName"}, ... }  at the end of the run: the listed glyphs, matched in reading order (the
--                                           first entry against the first glyph of that code point, and so on;
--                                           "PSName/0.2" as above) -- for a character that appears in several roles
--
-- Missing characters are counted by selfcheck.py from the log (a "% selfcheck-missing: <n>" line in the test), since
-- LuaTeX gives no callback for them. If the environment variable ROBUST_DUMP names a file, every shipped glyph is
-- also written there (code point, font, synthetic slant / embolden), for selfcheck.py's with / without the package
-- comparison ("% selfcheck-vanilla-same").
local pass, fail = 0, 0

local function report(ok, msg)
  if ok then pass = pass + 1 else fail = fail + 1 end
  texio.write_nl("term and log", "ANCHOR-CHECK " .. (ok and "PASS " or "FAIL ") .. msg)
end

function robust_expect(ok, msg) report(ok, msg) end

local lands, avoids, sequence, sizes = {}, {}, {}, {}
function robust_size(t) for cp, pt in pairs(t) do sizes[cp] = pt end end
function robust_lands(t) for cp, ps in pairs(t) do lands[cp] = ps end end
function robust_avoids(t) for _, p in ipairs(t) do avoids[#avoids + 1] = p end end
function robust_sequence(t) for _, e in ipairs(t) do sequence[#sequence + 1] = e end end

-- "PSName" or "PSName/<slant>" against one seen glyph
local function matches(want, g)
  local want_ps, want_slant = want:match("^(.-)/([%d.]+)$")
  want_ps = want_ps or want
  return g.ps == want_ps and (not want_slant or tonumber(want_slant) == tonumber(g.slant))
end

-- same font description as .dev/tests/cambria-bold-fix/glyphdump.lua (the regression dump)
local function describe(fid)
  local f = font.getfont(fid)
  if not f then return "?", 0, 0 end
  local name = f.psname or f.fullname or f.name or "?"
  local slant, emb = 0, 0
  local feat = f.specification and f.specification.features and f.specification.features.normal
  if feat then
    slant = feat.slant or 0
    emb = feat.embolden or 0
  end
  return name, slant, emb
end

local glyph_id, hlist_id, vlist_id = node.id("glyph"), node.id("hlist"), node.id("vlist")
local seen = {}
local function walk(head)
  for n in node.traverse(head) do
    if n.id == glyph_id then
      local ps, slant, emb = describe(n.font)
      local f = font.getfont(n.font)
      seen[#seen + 1] = {cp = n.char, ps = ps, slant = slant, emb = emb, size = f and f.size and f.size / 65536 or 0}
    elseif (n.id == hlist_id or n.id == vlist_id) and n.head then
      walk(n.head)
    end
  end
end
luatexbase.add_to_callback("pre_shipout_filter", function(box)
  walk(box.head or box.list)
  return true
end, "robustcheck")

local function sorted_keys(t)
  local ks = {}
  for k in pairs(t) do ks[#ks + 1] = k end
  table.sort(ks)
  return ks
end

luatexbase.add_to_callback("stop_run", function()
  for _, cp in ipairs(sorted_keys(lands)) do
    local want = lands[cp]
    local n, bad = 0, {}
    for _, g in ipairs(seen) do
      if g.cp == cp then
        n = n + 1
        if not matches(want, g) then bad[#bad + 1] = g.ps .. "/" .. tostring(g.slant) end
      end
    end
    report(n > 0 and #bad == 0, string.format("U+%04X -> %s (%d glyph(s)%s)", cp, want, n,
      n == 0 and ", none set" or (#bad > 0 and ", got " .. table.concat(bad, " ") or "")))
  end
  for _, cp in ipairs(sorted_keys(sizes)) do
    local want, n, bad = sizes[cp], 0, {}
    for _, g in ipairs(seen) do
      if g.cp == cp then
        n = n + 1
        if math.abs(g.size - want) > 0.01 then bad[#bad + 1] = string.format("%s %.2fpt", g.ps, g.size) end
      end
    end
    report(n > 0 and #bad == 0, string.format("U+%04X at %.2fpt (%d glyph(s)%s)", cp, want, n,
      n == 0 and ", none set" or (#bad > 0 and ", got " .. table.concat(bad, " ") or "")))
  end
  local next_of = {}  -- cp -> index into seen to resume from
  for i, e in ipairs(sequence) do
    local cp, want = e[1], e[2]
    local found
    for k = next_of[cp] or 1, #seen do
      if seen[k].cp == cp then found = seen[k] next_of[cp] = k + 1 break end
    end
    if not found then next_of[cp] = #seen + 1 end
    report(found and matches(want, found), string.format("#%d U+%04X -> %s (got %s)", i, cp, want,
      found and (found.ps .. "/" .. tostring(found.slant)) or "not found"))
  end
  if #avoids > 0 then
    local hits = {}
    for _, g in ipairs(seen) do
      for _, p in ipairs(avoids) do
        if g.ps:sub(1, #p) == p then hits[#hits + 1] = string.format("U+%04X %s", g.cp, g.ps) break end
      end
    end
    report(#hits == 0, "no glyph in " .. table.concat(avoids, "* / ") .. "*" ..
      (#hits > 0 and (": " .. table.concat(hits, ", ", 1, math.min(#hits, 10))) or ""))
  end
  local dump = os.getenv("ROBUST_DUMP")
  if dump then
    local out = io.open(dump, "w")
    if out then
      for _, g in ipairs(seen) do
        out:write(string.format("U+%04X\t%s\t%s\t%s\n", g.cp, g.ps, tostring(g.slant), tostring(g.emb)))
      end
      out:close()
    end
  end
  texio.write_nl("term and log", string.format("ANCHOR-CHECK SUMMARY pass=%d fail=%d", pass, fail))
end, "robustcheck-summary")
