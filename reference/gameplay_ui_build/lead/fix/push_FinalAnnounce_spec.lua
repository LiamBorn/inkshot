-- push FinalAnnounce.spec (lead fix 2026-11-18): one new case after "shares the spot (D23)"; checksum-first.
-- As run: before 81407 / 3057624805 -> after 82800 / 1778486704 ("as built").
local SES = game:GetService("ScriptEditorService")
local target = game.ServerStorage.Tests.Hud["FinalAnnounce.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = target.Source
if #src ~= 81407 or sum(src) ~= 3057624805 then return "before mismatch: " .. #src .. " " .. sum(src) end
local anchor = [=[			t.expect((announce:Inspect().Line :: any).Text).toBe("PINK DROPPED THE FLAG!")
			t.expect(rowNamed(announce:Inspect(), eva)).toBeNil()
			announce:Destroy()
			host:Destroy()
		end)
]=]
local add = [=[

		t.it("(2026-11-18, FinalV5 lead) gives the spot to the round-end words at once: a row they cut goes without its dry-away", function()
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			announce:Step(frame(1), VISIBLE)
			splats(feats, 3, 5, 1.1)
			announce:Step(frame(1.2), VISIBLE)
			local eva = "EVA_COOKIE24 IS ON A 5 SPLAT STREAK"
			t.expect(rowNamed(announce:Inspect(), eva) ~= nil).toBe(true)
			-- ROUND WON takes the spot: GameplayHUDNew.RoundEnd's RoundEndSpot, which HudCallouts adds to SpotCallout
			screen:SetAttribute("RoundEndSpot", true)
			screen:SetAttribute("SpotCallout", true)
			announce:Step(frame(1.3), VISIBLE)
			local inspect = announce:Inspect()
			t.expect(rowNamed(inspect, eva)).toBeNil() -- gone at once (no 0.64 s dry-away under the words)
			t.expect(#inspect.Queue).toBe(0) -- and it doesn't come back after them
			t.expect(screen:GetAttribute("SpotPlate")).toBe(false)
			-- the words go: nothing comes back
			screen:SetAttribute("RoundEndSpot", nil)
			screen:SetAttribute("SpotCallout", false)
			announce:Step(frame(5), VISIBLE)
			t.expect(rowNamed(announce:Inspect(), eva)).toBeNil()
			t.expect(#announce:Inspect().Rows).toBe(0)
			announce:Destroy()
			host:Destroy()
		end)
]=]
local a = string.find(src, anchor, 1, true)
if a == nil then return "anchor not found" end
if string.find(src, anchor, a + 1, true) ~= nil then return "anchor twice" end
local at = a + #anchor - 1
src = string.sub(src, 1, at) .. string.sub(add, 2) .. string.sub(src, at + 1)
local ok, err = loadstring(src)
if not ok then return "compile: " .. tostring(err) end
SES:UpdateSourceAsync(target, function() return src end)
local now = target.Source
return "FinalAnnounce.spec pushed: " .. #now .. " / " .. sum(now) .. (if now == src then " (as built)" else " (DIFFERS)")
