local m = game.ServerStorage.Tests.Lobby["LobbyHudPolished.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return #s .. " " .. h end
local old = m.Source
assert(sum(old) == "62604 4202771887", "spec changed: " .. sum(old))
local OLD1 = [==[	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == HudPolished.Design then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_Polished") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end
]==]
local NEW1 = [==[	-- (2026-11-06, build/play) once the PLAY button is live, the jelly SPAWN cases below test the parked jelly lobby
	local parked = folder:FindFirstChild("Drafts")
	local jelly = if parked ~= nil then parked:FindFirstChild("LobbyScreen_PolishedJelly") else nil
	if jelly ~= nil and jelly:IsA("ScreenGui") then
		return jelly
	end
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == HudPolished.Design then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_Polished") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- (2026-11-06, build/play) the PLAY button lobby: the live one once swapped, else the draft
local function playTemplate(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("SpawnDesign") == "Play" then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_PolishedPlay") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end
]==]
local TAIL = [==[	end)
end
]==]
local BLOCK = [==[
	t.describe("the PLAY button (2026-11-06, build/play)", function()
		local function playSample(): ScreenGui?
			local real = playTemplate()
			return if real ~= nil then ScreenCloner.CloneScreen(real, nil, 40) else nil
		end
		-- the drawn button (Figma 863-1057 x 858-932) inside the SpawnBtn box (858.16-1062.16 x 856.04-940.04), px
		local function drawn(i: any): (Vector2, Vector2)
			local sp = i.Sections.Spawn
			local k = i.Info.Unit * sp.Factor
			local c: Vector2 = sp.Centre + Vector2.new(960 - 960.16, 895 - 898.04) * k
			return c, Vector2.new(194, 74) * k
		end

		t.it("the words and pivot default to SPAWN's: SPAWN / SPAWNING, the jelly's pivot", function()
			local word, stem = HudPolished.spawnWords(nil)
			t.expect(word).toBe("SPAWN")
			t.expect(stem).toBe("SPAWNING")
			t.expect(HudPolished.spawnPivot(nil)).toBe(HudPolished.SpawnPivot)
		end)

		t.it("the template: no jelly; Body { Border (a white picture), Fill #141418 }, Title PLAY; pivot = its bottom centre; SpawnSize 1.55", function()
			local real = playTemplate()
			if real == nil then
				return
			end
			t.expect(at(real, "SpawnBtn.Blob") == nil).toBe(true)
			local border = at(real, "SpawnBtn.Body.Border")
			t.expect(border ~= nil and border:IsA("ImageLabel")).toBe(true)
			t.expect(string.find((border :: ImageLabel).Image, "%d+") ~= nil).toBe(true)
			local fill = at(real, "SpawnBtn.Body.Fill")
			t.expect(fill ~= nil and fill:IsA("Frame")).toBe(true)
			t.expect(sameColor((fill :: Frame).BackgroundColor3, Color3.fromRGB(20, 20, 24))).toBe(true)
			t.expect(Common.labelText(at(real, "SpawnBtn.Title"))).toBe("PLAY")
			t.expect(at(real, "SpawnBtn"):GetAttribute("Pivot")).toBe(Vector2.new(960, 932))
			t.expect(real:GetAttribute("SpawnTitle")).toBe("PLAY")
			t.expect(real:GetAttribute("SpawningStem")).toBe("JOINING")
			t.expect(real:GetAttribute("SpawnSize")).toBeCloseTo(1.55, 1e-6)
			for _, d in (at(real, "SpawnBtn") :: Instance):GetDescendants() do
				if d:IsA("GuiObject") then
					t.expect(d.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				end
			end
		end)

		t.it("the same size as the jelly SPAWN it replaces (its body x its SpawnSize), standing above the bar with the party beside it on every device", function()
			local copy = playSample()
			local jellyReal = template()
			if copy == nil or jellyReal == nil or at(jellyReal, "SpawnBtn.Blob.Body") == nil then
				if copy ~= nil then
					copy:Destroy()
				end
				return
			end
			-- the jelly's body on screen (1920 x 1080, its own template switches)
			local jellyCopy = ScreenCloner.CloneScreen(jellyReal, nil, 40)
			local jg, jb, _jc, _je, jclock = bind(nil, nil, jellyCopy)
			jb:Refit(Vector2.new(1920, 1080))
			run(jb, jclock, 0.1)
			local ji = jb:Inspect()
			local bodyArea = 219 * 100 * (ji.Info.Unit * ji.Sections.Spawn.Factor) ^ 2
			done(jg, jb)
			local gui, binder, _c, _e, clock = bind(nil, nil, copy)
			local cases = {
				{ View = Vector2.new(1920, 1080), Force = nil },
				{ View = Vector2.new(2520, 1080), Force = nil },
				{ View = Vector2.new(1024, 768), Force = "Touch" },
				{ View = Vector2.new(844, 390), Force = "Touch" },
				{ View = Vector2.new(667, 375), Force = "Touch" },
				{ View = Vector2.new(1920, 1080), Force = "TV" },
			}
			for n, case in cases do
				gui:SetAttribute("ForceDevice", case.Force)
				binder:Refit(case.View)
				run(binder, clock, 0.1)
				local i = binder:Inspect()
				local c, s = drawn(i)
				if n == 1 then
					local ratio = (s.X * s.Y) / bodyArea
					t.expect(ratio > 0.85 and ratio < 1.25).toBe(true) -- the jelly's footprint (PLAY 301 x 115 vs 274 x 125 at 1080p)
				end
				local u, bar = i.Info.Unit, i.Sections.Hotbar
				local barTop = bar.Centre.Y + (954 - 989) * u * bar.Factor
				t.expect(c.Y + s.Y / 2 < barTop).toBe(true) -- above the bar's strip
				t.expect(c.X - s.X / 2 >= 0 and c.X + s.X / 2 <= case.View.X and c.Y - s.Y / 2 >= 0).toBe(true)
				local party = i.Sections.Party
				t.expect(party.Centre.X - party.Size.X / 2 > c.X + s.X / 2).toBe(true) -- the party beside it, never over it
				if case.Force == "Touch" then
					t.expect(i.Targets.SpawnBtn.Y >= 44 - 1e-6).toBe(true)
				end
			end
			done(gui, binder)
		end)

		t.it("motion: the opening stamps PLAY; hover turns the border lime and lifts the fill; a press pops 0.93 -> 1.06 -> 1 and opens Gamemodes; the shine passes; JOINING... while joining", function()
			local copy = playSample()
			if copy == nil then
				return
			end
			local gui, binder, calls, env, clock = bind(nil, nil, copy)
			env.SpawnAction = "Matchmaking"
			run(binder, clock, 0.1)
			binder:PlayIntro(clock.T)
			run(binder, clock, 2.5)
			local i = binder:Inspect()
			t.expect(i.SpawnTitle).toBe("PLAY")
			t.expect(i.Play ~= nil).toBe(true)
			t.expect(i.Play.Lime).toBeCloseTo(0, 1e-3)
			-- hover
			local handle = UiFx.Get(at(gui, "SpawnBtn")) :: any
			handle.StateChanged:Fire("Hot")
			run(binder, clock, 0.4)
			i = binder:Inspect()
			t.expect(i.Play.Lime).toBeCloseTo(1, 1e-3)
			t.expect(sameColor(i.Play.Border, Motion.Play.Border)).toBe(true)
			t.expect(sameColor(i.Play.Fill, Motion.Play.Fill)).toBe(true)
			handle.StateChanged:Fire("Idle")
			run(binder, clock, 0.4)
			i = binder:Inspect()
			t.expect(i.Play.Lime).toBeCloseTo(0, 1e-3)
			t.expect(sameColor(i.Play.Border, Color3.new(1, 1, 1))).toBe(true)
			-- the shine passes (0.8 s every 2 s)
			local on = 0
			for _ = 1, 40 do
				run(binder, clock, 0.05)
				if binder:Inspect().Play.Shine then
					on += 1
				end
			end
			t.expect(on > 5 and on < 35).toBe(true)
			-- a press: the pop, and the SPAWN test opens Gamemodes
			UiFx.Activate(at(gui, "SpawnBtn"))
			local lo, hi = 9, 0
			for _ = 1, 20 do
				run(binder, clock, 0.02)
				local k = binder:Inspect().Play.Scale
				lo, hi = math.min(lo, k), math.max(hi, k)
			end
			t.expect(lo < 0.96).toBe(true)
			t.expect(hi > 1.04).toBe(true)
			t.expect(table.find(calls.Open, "Gamemodes") ~= nil).toBe(true)
			-- joining: JOINING with its dots, back to PLAY
			binder:SetSpawn("Spawning", true, "Press F")
			local seen: { [string]: boolean } = {}
			for _ = 1, 12 do
				run(binder, clock, 0.1)
				seen[binder:Inspect().SpawnTitle] = true
			end
			t.expect(seen["JOINING."] and seen["JOINING.."] and seen["JOINING..."]).toBe(true)
			binder:SetSpawn("Ready", true, "Press F")
			run(binder, clock, 0.5)
			t.expect(binder:Inspect().SpawnTitle).toBe("PLAY")
			done(gui, binder)
		end)
	end)
]==]
local i = string.find(old, OLD1, 1, true)
assert(i ~= nil and string.find(old, OLD1, i + 1, true) == nil, "template() not unique")
local new = string.sub(old, 1, i - 1) .. NEW1 .. string.sub(old, i + #OLD1)
assert(string.sub(new, -#TAIL) == TAIL, "tail")
new = string.sub(new, 1, #new - #TAIL) .. "\tend)\n" .. BLOCK .. "end\n"
if sum(new) ~= "69998 2101357803" then return "MISMATCH " .. sum(new) end
_G.PlaySpecOld = old
m.Source = new
return "pushed " .. sum(m.Source)
