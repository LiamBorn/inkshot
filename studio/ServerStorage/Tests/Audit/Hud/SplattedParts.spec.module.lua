--!strict
-- Audit/Hud/SplattedParts (2026-11-13, audit client_ui_hud#61): the death screen's drawing helpers are ONE copy,
-- MatchHud/Screens/SplattedScreenParts, required by both binders: SplattedScreenV2 (live) and SplattedScreenV1 (the
-- parked rollback binder). Pinned:
--   * V1's public dropFall is the shared one; setFlood gives the goo feather only to the layouts the binder names (V1:
--     Deathscreen; V2: Deathscreen + InkShot) and the solid FEATHER to the rest;
--   * the drawing did not change: each binder on its templates (V1: Group 310, Deathscreen, Deathscreen in the Goo
--     style; V2: the live Final card, the jelly rollback) is shown a death and stepped at 30 Hz with a fixed clock to
--     7 s; every drip with its parts and let-go drop, the flood scale and the four flood panels with their feathers
--     are fingerprinted at 10 frames, twice (it must be deterministic). EXPECTED holds the fingerprints taken on the
--     code before the move (2026-11-13); an entry still missing fails with the number to fill in.
--   * (2026-11-13, audit client_ui_hud#39) V1 forgets the weapon disc's parts it rebuilds (a new pictogram, the model
--     view dropped for a special): none of the destroyed parts stays in UI.Fade's table.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Screens = Controllers.UIController.MatchHud.Screens
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local V1 = require(Screens.SplattedScreenV1)
local V2 = require(Screens.SplattedScreenV2)
local Parts = require(Screens.SplattedScreenParts)
local Fade = require(Controllers.UIController.UI.Fade)

local MAGENTA = Color3.fromRGB(214, 38, 206) -- the killer's ink
local LIME = Color3.fromRGB(178, 240, 44) -- the local player's ink
local DIED = 1000 -- ServerTime of the splat
local FRAMES = 210 -- 7 s at 30 Hz
local SAMPLES = { [2] = true, [8] = true, [15] = true, [24] = true, [36] = true, [54] = true, [78] = true, [108] = true, [150] = true, [210] = true }

-- the fingerprints of the code before the move (2026-11-13: V1 1200720383, V2 3726308401)
local EXPECTED: { [string]: number } = {
	["V1 Group310"] = 1256264144,
	["V1 Deathscreen"] = 216809444,
	["V1 DeathscreenGoo"] = 571742546,
	["V2 Final"] = 3576260334,
	["V2 Jelly"] = 216809444, -- (the jelly card kept V1's Deathscreen border and drips: the same drawing)
}

local function draft(name: string): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local box = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local found = if box ~= nil then box:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function final(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local current = if ui ~= nil then ui:FindFirstChild("SplattedScreen") else nil
	if current ~= nil and current:IsA("ScreenGui") and current:GetAttribute("Layout") == "InkShot" and current:GetAttribute("Spawn") == "Final" then
		return current
	end
	return draft("SplattedScreen_Final")
end

local function gooCopy(): ScreenGui?
	local source = draft("SplattedScreen_Deathscreen")
	if source == nil then
		return nil
	end
	local copy = source:Clone()
	copy:SetAttribute("MotionStyle", "Goo")
	return copy
end

type Case = { Name: string, Binder: any, Template: () -> ScreenGui? }
local CASES: { Case } = {
	{ Name = "V1 Group310", Binder = V1, Template = function(): ScreenGui?
		return draft("SplattedScreen_Group310")
	end },
	{ Name = "V1 Deathscreen", Binder = V1, Template = function(): ScreenGui?
		return draft("SplattedScreen_Deathscreen")
	end },
	{ Name = "V1 DeathscreenGoo", Binder = V1, Template = gooCopy },
	{ Name = "V2 Final", Binder = V2, Template = final },
	{ Name = "V2 Jelly", Binder = V2, Template = function(): ScreenGui?
		return draft("SplattedScreen_InkShotJelly")
	end },
}

local function num(x: number): string
	return string.format("%.4f", x)
end

local function udim2(u: UDim2): string
	return num(u.X.Scale) .. "," .. num(u.X.Offset) .. "," .. num(u.Y.Scale) .. "," .. num(u.Y.Offset)
end

local function rgb(c: Color3): string
	return num(c.R) .. "," .. num(c.G) .. "," .. num(c.B)
end

-- What the shared helpers draw: the border's drips (with their parts and let-go drops), the flood scale and panels.
local function fingerprint(gui: ScreenGui): string
	local out: { string } = {}
	local screen = gui:FindFirstChild("Screen")
	local frame = if screen ~= nil then (screen:FindFirstChild("InkBorder") or screen:FindFirstChild("Border")) else nil
	if screen == nil or frame == nil then
		return "no frame"
	end
	local drips = frame:FindFirstChild("Drips")
	if drips ~= nil then
		for _, d in drips:GetDescendants() do
			if d:IsA("ImageLabel") then
				table.insert(
					out,
					d.Name .. " " .. udim2(d.Size) .. " " .. udim2(d.Position) .. " " .. num(d.AnchorPoint.X) .. "," .. num(d.AnchorPoint.Y)
						.. " " .. tostring(d.Visible) .. " " .. num(d.ImageTransparency) .. " " .. rgb(d.ImageColor3)
				)
			elseif d:IsA("UIAspectRatioConstraint") then
				table.insert(out, "ratio " .. num(d.AspectRatio))
			end
		end
	end
	local scale = frame:FindFirstChild("FloodScale")
	if scale ~= nil and scale:IsA("UIScale") then
		table.insert(out, "flood " .. num(scale.Scale))
	end
	for _, name in { "FloodTop", "FloodBottom", "FloodLeft", "FloodRight" } do
		local panel = screen:FindFirstChild(name)
		if panel ~= nil and panel:IsA("Frame") then
			local line = name .. " " .. udim2(panel.Size) .. " " .. tostring(panel.Visible) .. " " .. rgb(panel.BackgroundColor3)
			local gradient = panel:FindFirstChildOfClass("UIGradient")
			if gradient ~= nil then
				for _, key in gradient.Transparency.Keypoints do
					line ..= " " .. num(key.Time) .. "/" .. num(key.Value)
				end
			end
			table.insert(out, line)
		end
	end
	return table.concat(out, "\n")
end

local function hash(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

-- One death on a detached, script-free copy of `authored` (as the binders' own specs drive them), stepped at 30 Hz.
local function drawn(binder: any, authored: ScreenGui): number
	local host = Instance.new("Folder")
	host.Name = "SplattedPartsSpec"
	local gui = ScreenCloner.CloneScreen(authored, host, 22) :: ScreenGui
	gui.Name = "SplattedScreen"
	local api = {
		LocalColor = function(): Color3
			return LIME
		end,
		RequestRespawnNow = function() end,
		SetShown = function(shown: boolean, _instant: boolean?)
			gui.Enabled = shown
		end,
		CanRespawn = function(): boolean
			return true
		end,
		KillerHealth = function(_id: number): any
			return { HP = 120, MaxHP = 200, Alive = true, Present = true }
		end,
		RequestLeave = function(): boolean
			return true
		end,
	}
	local screen = binder.new(api, function(): ScreenGui?
		return gui
	end)
	screen:Show({
		KillerName = "Juno",
		WeaponId = "InkSniper",
		SourceKind = "Weapon",
		Color = MAGENTA,
		RespawnAt = DIED + 10,
		ReadyAt = DIED + 5,
		DiedAt = DIED,
		KillerId = 4,
	}, 0)
	local seen: { string } = {}
	for frame = 1, FRAMES do
		local now = frame / 30
		screen:Step({ Dt = 1 / 30, Now = now, ServerNow = DIED + now, Canvas = Vector2.new(1920, 1080), Scale = 1, Camera = nil })
		if SAMPLES[frame] then
			table.insert(seen, fingerprint(gui))
		end
	end
	screen:Destroy()
	host:Destroy()
	return hash(table.concat(seen, "\n#\n"))
end

return function(t: TestKit.Context)
	t.describe("SplattedScreenParts: one copy for both binders (audit client_ui_hud#61)", function()
		t.it("V1's public dropFall is the shared one", function()
			t.expect(V1.dropFall).toBe(Parts.dropFall)
			local fallen, speed = Parts.dropFall(0.5)
			t.expect(fallen).toBeCloseTo(0.05 * 0.5 + 0.5 * 1.3 * 0.25, 1e-9)
			t.expect(speed).toBeCloseTo(0.05 + 1.3 * 0.5, 1e-9)
		end)

		t.it("setFlood: the goo feather only for the layouts the binder names", function()
			local function view(layout: string): any
				local panels: { Frame } = {}
				local feathers: { UIGradient } = {}
				for _ = 1, 4 do
					table.insert(panels, Instance.new("Frame"))
					table.insert(feathers, Instance.new("UIGradient"))
				end
				return { Layout = layout, FloodScale = Instance.new("UIScale"), Panels = panels, Feathers = feathers }
			end
			-- scale 0.5: a band of 0.25 outside the frame; the panels reach in by the feather
			local deathscreen, group310, inkshot = view("Deathscreen"), view("Group310"), view("InkShot")
			Parts.setFlood(deathscreen, 0.5, { Deathscreen = true })
			Parts.setFlood(group310, 0.5, { Deathscreen = true })
			Parts.setFlood(inkshot, 0.5, { Deathscreen = true })
			t.expect(deathscreen.Panels[1].Size.Y.Scale).toBeCloseTo(0.25 + 0.015 * 0.5, 1e-5) -- the goo feather (UDim2 holds float32)
			t.expect(group310.Panels[1].Size.Y.Scale).toBeCloseTo(0.25 + 0.035, 1e-5) -- the solid FEATHER
			t.expect(inkshot.Panels[1].Size.Y.Scale).toBeCloseTo(0.25 + 0.035, 1e-5) -- V1's set: no InkShot
			Parts.setFlood(inkshot, 0.5, { Deathscreen = true, InkShot = true })
			t.expect(inkshot.Panels[1].Size.Y.Scale).toBeCloseTo(0.25 + 0.015 * 0.5, 1e-5) -- V2's set
			t.expect(inkshot.FloodScale.Scale).toBe(0.5)
		end)

		for _, case in CASES do
			t.it("draws as before: " .. case.Name, function()
				local authored = case.Template()
				if authored == nil then
					return -- (that parked template is not in this place: nothing to compare)
				end
				UiFx.Configure({ ReducedMotion = false })
				local first = drawn(case.Binder, authored)
				local second = drawn(case.Binder, authored)
				UiFx.ResetConfiguration()
				t.expect(second).toBe(first) -- deterministic
				t.expect(first).toBe(EXPECTED[case.Name] or -1)
			end)
		end

		t.it("V1 forgets the weapon disc's rebuilt parts (audit client_ui_hud#39)", function()
			local authored = draft("SplattedScreen_Group310")
			if authored == nil then
				return -- (that parked template is not in this place: nothing to check)
			end
			local host = Instance.new("Folder")
			host.Name = "SplattedPartsSpec"
			local gui = ScreenCloner.CloneScreen(authored, host, 22) :: ScreenGui
			gui.Name = "SplattedScreen"
			local api = {
				LocalColor = function(): Color3
					return LIME
				end,
				RequestRespawnNow = function() end,
				SetShown = function(shown: boolean, _instant: boolean?)
					gui.Enabled = shown
				end,
				CanRespawn = function(): boolean
					return true
				end,
				KillerHealth = function(_id: number): any
					return { HP = 120, MaxHP = 200, Alive = true, Present = true }
				end,
				RequestLeave = function(): boolean
					return true
				end,
			}
			local screen = V1.new(api, function(): ScreenGui?
				return gui
			end)
			local function death(weapon: string?, special: string?): any
				return {
					KillerName = "Juno",
					WeaponId = weapon,
					SpecialId = special,
					SourceKind = if special ~= nil then "Special" else "Weapon",
					Color = MAGENTA,
					RespawnAt = DIED + 10,
					ReadyAt = DIED + 5,
					DiedAt = DIED,
					KillerId = 4,
				}
			end
			screen:Show(death("InkSniper", nil), 0)
			local banner = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("SplatBanner")
			local disc = if banner ~= nil then banner:FindFirstChild("WeaponIcon") else nil
			t.expect(disc ~= nil).toBe(true)
			local parts: { GuiObject } = {}
			for _, d in (disc :: Instance):GetDescendants() do
				if d:IsA("GuiObject") then
					table.insert(parts, d)
				end
			end
			-- another pictogram (Charger -> Shooter: Icons.set rebuilds it), then a special (no model: WeaponIcon.Clear)
			screen:Show(death("InkAK", nil), 0)
			screen:Show(death(nil, "TidalSlam"), 0)
			local dropped = 0
			for _, part in parts do
				if not part:IsDescendantOf(disc :: Instance) then
					dropped += 1
					part.BackgroundTransparency = 0.25
					Fade.apply(part, 1) -- a part Fade still holds is written (to 1); a forgotten one is left alone
					t.expect(part.Name .. " " .. tostring(part.BackgroundTransparency)).toBe(part.Name .. " 0.25")
				end
			end
			t.expect(dropped > 0).toBe(true) -- the rebuilds really destroyed parts
			screen:Destroy()
			host:Destroy()
		end)
	end)
end
