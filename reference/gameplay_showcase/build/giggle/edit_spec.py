"""2026-11-10: the giggle's spec cases in Tests.Hud.GameplayShowcase.spec (2 new cases, before the rollback-slash case).
giggle/specs/GameplayShowcase.spec.before.lua (26958 / 886872211) -> giggle/specs/GameplayShowcase.spec.lua + splice.lua"""
import json, pathlib
HERE = pathlib.Path(__file__).resolve().parent
ANCHOR = """		t.it("a template without Look (the rollback FinalV3) still binds the slash", function()
"""
CASES = """		t.it("(2026-11-10) the giggle: a quick wobble that dies away, swelling at each tilt; none before the hit, after it or reduced", function()
			local G = Announce.Splat.Giggle
			for _, t0 in { -1, 0, G.Length, G.Length + 1 } do
				local turn, grow = Announce.giggle(t0)
				t.expect(turn).toBe(0)
				t.expect(grow).toBe(1)
			end
			local turn, grow = Announce.giggle(0.05, true)
			t.expect(turn).toBe(0)
			t.expect(grow).toBe(1)
			local first, firstGrow = Announce.giggle(1 / (4 * G.Hz))
			local second = Announce.giggle(3 / (4 * G.Hz))
			local third = Announce.giggle(5 / (4 * G.Hz))
			t.expect(first > G.Turn * 0.8).toBe(true)
			t.expect(firstGrow > 1 + G.Grow * 0.8).toBe(true)
			t.expect(second < -G.Turn * 0.5 and -second < first).toBe(true)
			t.expect(third > 0 and third < -second).toBe(true)
			local most, low = 0, math.huge
			for i = 0, 200 do
				local a, b = Announce.giggle(G.Length * i / 200)
				most = math.max(most, math.abs(a))
				low = math.min(low, b)
			end
			t.expect(most <= G.Turn).toBe(true)
			t.expect(low >= 1).toBe(true)
			t.expect(math.abs((Announce.giggle(G.Length * 0.8))) < G.Turn * 0.05).toBe(true)
		end)

		t.it("(2026-11-10) a row giggles as it hits and again on a chain take-over; Giggle = false keeps the old landing", function()
			local source = template()
			if source == nil then
				t.expect("no FinalV4 template").toBe("")
				return
			end
			local G = Announce.Splat.Giggle
			local hit = InkSplat.scaled(0.09)
			local r = announceRig(source)
			local still = announceRig(source)
			still.Screen.Announce:SetAttribute("Giggle", false)
			r.Step(0.1)
			still.Step(0.1)
			t.expect(r.A:Inspect().Giggle).toBe(true)
			t.expect(still.A:Inspect().Giggle).toBe(false)
			local unitA = find(r.Screen, "Announce.LaneA.Unit")
			local unitB = find(still.Screen, "Announce.LaneA.Unit")
			r.A:KillLine("Double Splat", "Chain", r.T)
			still.A:KillLine("Double Splat", "Chain", still.T)
			-- the two rigs step together: the same row, one giggling
			local early, most, least, apart, stillMoved = 0, 0, 0, 0, 0
			for i = 1, math.round((hit + G.Length + 0.3) * 60) do
				r.Step(1 / 60)
				still.Step(1 / 60)
				local a, b = r.A:Inspect().Rows[1], still.A:Inspect().Rows[1]
				if i / 60 < hit - 0.03 then
					early = math.max(early, math.abs(a.Giggle))
				end
				most, least = math.max(most, a.Giggle), math.min(least, a.Giggle)
				stillMoved = math.max(stillMoved, math.abs(b.Giggle))
				apart = math.max(apart, math.abs(unitA.Rotation - unitB.Rotation))
			end
			t.expect(early).toBe(0)
			t.expect(most > G.Turn * 0.5).toBe(true)
			t.expect(least < -G.Turn * 0.3).toBe(true)
			t.expect(apart > G.Turn * 0.4).toBe(true)
			t.expect(stillMoved).toBe(0)
			-- after it: both on the same tilt and size
			t.expect(r.A:Inspect().Rows[1].Giggle).toBe(0)
			t.expect(near(unitA.Rotation, unitB.Rotation, 1e-3)).toBe(true)
			t.expect(near(r.A:Inspect().Rows[1].Scale, still.A:Inspect().Rows[1].Scale, 1e-3)).toBe(true)
			-- a chain take-over giggles it again
			r.A:KillLine("Triple Splat", "Chain", r.T)
			local again = 0
			for _ = 1, math.round(G.Length * 60) do
				r.Step(1 / 60)
				again = math.max(again, r.A:Inspect().Rows[1].Giggle)
			end
			t.expect(again > G.Turn * 0.4).toBe(true)
			r.Step(0.3)
			t.expect(r.A:Inspect().Rows[1].Giggle).toBe(0)
		end)

"""
def sumof(b):
    h = 0
    for c in b: h = (h * 31 + c) % 4294967296
    return h
before = (HERE / "specs" / "GameplayShowcase.spec.before.lua").read_text()
assert before.count(ANCHOR) == 1
after = before.replace(ANCHOR, CASES + ANCHOR)
out = HERE / "specs" / "GameplayShowcase.spec.lua"; out.write_text(after)
b = out.read_bytes(); print("GameplayShowcase.spec.lua", len(b), sumof(b))
bb = before.encode()
assert "]==]" not in CASES
lua = f'''local s = game.ServerStorage.Tests.Hud:FindFirstChild("GameplayShowcase.spec")
local function sum(x) local h = 0 for i = 1, #x do h = (h * 31 + string.byte(x, i)) % 4294967296 end return #x .. "/" .. h end
local src = s.Source
if sum(src) ~= "{len(bb)}/{sumof(bb)}" then return "before mismatch " .. sum(src) end
local ANCHOR = [==[{ANCHOR}]==]
local CASES = [==[{CASES}]==]
local a, b = string.find(src, ANCHOR, 1, true)
if a == nil or string.find(src, ANCHOR, b + 1, true) then return "anchor not unique" end
local out = string.sub(src, 1, a - 1) .. CASES .. string.sub(src, a)
game:GetService("ScriptEditorService"):UpdateSourceAsync(s, function() return out end)
return sum(s.Source) .. " (want {len(b)}/{sumof(b)}) compiles=" .. tostring(loadstring(s.Source) ~= nil)
'''
(HERE / "specs" / "splice.lua").write_text(lua)
