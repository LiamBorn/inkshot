-- push FinalV5Round.spec.lua (lead fix 2026-11-18): checksum-first, single-match hunks, compile check, UpdateSourceAsync
local SES = game:GetService("ScriptEditorService")
local target = game.ServerStorage.Tests.Hud["FinalV5Round.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = target.Source
if #src ~= 34966 or sum(src) ~= 479828830 then return "before mismatch: " .. #src .. " " .. sum(src) end
local hunks = {
	{ [=[		t.it("shows MATCH POINT at a round start that can decide the duel (ScoreLimit - 1, sudden death), 2.6 s + 0.3 s", function()
]=],
	[=[		t.it("shows MATCH POINT 2.2 s into a round that can decide the duel (ScoreLimit - 1, sudden death), 2.6 s + 0.3 s", function()
]=] },
	{ [=[			roundStart(x, 4)
			t.expect(root:GetAttribute("RoundEndTook")).toBe("ROUND 4") -- its band row would sit under the words
			run(x, DT)
			local v = view(x)
]=],
	[=[			roundStart(x, 4)
			t.expect(root:GetAttribute("RoundEndTook")).toBe("ROUND 4") -- its band row would sit under the words
			-- (lead, 2026-11-18) the words wait PointDelay s for MatchTripController's "ROUND n" stamp and GO!
			t.expect(RoundEnd.PointDelay).toBeCloseTo(2.2, 1e-9)
			run(x, RoundEnd.PointDelay - 0.1)
			t.expect(view(x).Kind).toBeNil()
			t.expect(view(x).PointAt ~= nil).toBe(true)
			t.expect(x.Roster:Inspect().TopFade).toBe(1) -- the row stays until the words come
			run(x, 0.1)
			run(x, DT)
			local v = view(x)
]=] },
	{ [=[			roundStart(x, 5)
			run(x, DT)
]=],
	[=[			roundStart(x, 5)
			run(x, RoundEnd.PointDelay + DT)
]=] },
	{ [=[			roundStart(x, 6)
			run(x, DT)
]=],
	[=[			roundStart(x, 6)
			run(x, RoundEnd.PointDelay + DT)
]=] },
	{ [=[			roundOver(x, 1)
			run(x, 0.2)
			t.expect(view(x).Kind).toBe("Won")
			t.expect(x.Roster:Inspect().TopFade).toBe(0)
			x.Roster:Destroy()
]=],
	[=[			roundOver(x, 1)
			run(x, 0.2)
			t.expect(view(x).Kind).toBe("Won")
			t.expect(x.Roster:Inspect().TopFade).toBe(0)
			-- (lead) a RoundOver while MATCH POINT still waits drops it: the new words stay
			scores(x.Store, 2, 1)
			roundStart(x, 7)
			run(x, 1)
			roundOver(x, 2)
			run(x, RoundEnd.PointDelay)
			t.expect(view(x).Kind).toBe("Lost")
			t.expect(view(x).PointAt).toBeNil()
			x.Roster:Destroy()
]=] },
}
for i, pair in hunks do
	local a = string.find(src, pair[1], 1, true)
	if a == nil then return "hunk " .. i .. " not found" end
	if string.find(src, pair[1], a + 1, true) ~= nil then return "hunk " .. i .. " twice" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, a + #pair[1])
end
if #src ~= 35662 or sum(src) ~= 2622596343 then return "after mismatch: " .. #src .. " " .. sum(src) end
local ok, err = loadstring(src)
if not ok then return "compile: " .. tostring(err) end
SES:UpdateSourceAsync(target, function() return src end)
local now = target.Source
return "FinalV5Round.spec.lua pushed: " .. #now .. " / " .. sum(now) .. (if #now == 35662 and sum(now) == 2622596343 then " (match)" else " (MISMATCH)")
