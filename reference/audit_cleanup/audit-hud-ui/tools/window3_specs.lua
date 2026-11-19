-- audit-hud-ui Modular window: writes the two new specs (needs _G.HudAudit). SplattedParts starts with an empty
-- EXPECTED (capture run on the old code first, then editSpec fills it).
local H = _G.HudAudit
local out = {}
table.insert(out, H.writeSpec("SplattedParts.spec", [==[--!strict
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

local MAGENTA = Color3.fromRGB(214, 38, 206) -- the killer's ink
local LIME = Color3.fromRGB(178, 240, 44) -- the local player's ink
local DIED = 1000 -- ServerTime of the splat
local FRAMES = 210 -- 7 s at 30 Hz
local SAMPLES = { [2] = true, [8] = true, [15] = true, [24] = true, [36] = true, [54] = true, [78] = true, [108] = true, [150] = true, [210] = true }

-- the fingerprints of the code before the move (2026-11-13: V1 1200720383, V2 3726308401)
local EXPECTED: { [string]: number } = {}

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
			t.expect(deathscreen.Panels[1].Size.Y.Scale).toBeCloseTo(0.25 + 0.015 * 0.5, 1e-9) -- the goo feather
			t.expect(group310.Panels[1].Size.Y.Scale).toBeCloseTo(0.25 + 0.035, 1e-9) -- the solid FEATHER
			t.expect(inkshot.Panels[1].Size.Y.Scale).toBeCloseTo(0.25 + 0.035, 1e-9) -- V1's set: no InkShot
			Parts.setFlood(inkshot, 0.5, { Deathscreen = true, InkShot = true })
			t.expect(inkshot.Panels[1].Size.Y.Scale).toBeCloseTo(0.25 + 0.015 * 0.5, 1e-9) -- V2's set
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
	end)
end
]==]))
table.insert(out, H.writeSpec("LeaveBudget.spec", [==[--!strict
-- Audit/Hud/LeaveBudget (2026-11-13, audit client_ui_hud#36): the client's copy of the server's RequestLeaveMatch rate
-- budget has ONE owner, Menus/Model/QuitModel (its numbers read from the Remotes declaration; its rules budgetAt /
-- trySpend / refund), used by both LOBBY buttons: the Settings screen's (QuitModel's leave) and the match HUD's / death
-- screen's row (MatchHud/Models/LobbyLeave). Each button keeps its own Tokens, as before (no behaviour change).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local QuitModel = require(UIController.Menus.Model.QuitModel)
local LobbyLeave = require(UIController.MatchHud.Models.LobbyLeave)

return function(t: TestKit.Context)
	t.describe("one RequestLeaveMatch budget (audit client_ui_hud#36)", function()
		t.it("LobbyLeave's numbers are QuitModel's, read from the Remotes declaration", function()
			local limit = (Remotes :: any).RequestLeaveMatch.RateLimit
			t.expect(QuitModel.Burst).toBe(limit.Burst)
			t.expect(QuitModel.PerSecond).toBe(limit.PerSecond)
			t.expect(LobbyLeave.Burst).toBe(QuitModel.Burst)
			t.expect(LobbyLeave.PerSecond).toBe(QuitModel.PerSecond)
			t.expect(LobbyLeave.Margin).toBe(QuitModel.RateMargin)
		end)

		t.it("budgetAt / trySpend / refund are the bucket's rules", function()
			local q: any = QuitModel
			local budget: any = { Tokens = QuitModel.Burst, TokensAt = nil }
			t.expect(q.budgetAt(budget, 0)).toBe(QuitModel.Burst)
			t.expect(q.trySpend(budget, 0)).toBe(true) -- a full bucket takes one at once
			t.expect(budget.Tokens).toBe(QuitModel.Burst - 1)
			t.expect(budget.TokensAt).toBe(0)
			-- the next one only once the tokens cover a request plus the margin's refill
			local need = 1 + QuitModel.RateMargin * QuitModel.PerSecond
			local ready = math.max(0, need - budget.Tokens) / QuitModel.PerSecond
			if ready > 0.05 then
				t.expect(q.trySpend(budget, ready - 0.05)).toBe(false)
				t.expect(budget.TokensAt).toBe(0) -- a refused spend leaves the bucket alone
			end
			t.expect(q.trySpend(budget, ready + 0.01)).toBe(true)
			local left = budget.Tokens
			q.refund(budget) -- a request that never left: its place comes back
			t.expect(budget.Tokens).toBeCloseTo(left + 1, 1e-9)
			t.expect(q.budgetAt(budget, 1e6)).toBe(QuitModel.Burst) -- never above Burst
		end)

		t.it("both LOBBY buttons answer a player who keeps pressing the same way (each its own bucket)", function()
			local row = LobbyLeave.new()
			local button = QuitModel.newLeave()
			local sends = 0
			for _, now in { 0, 0.3, 0.6, 0.9, 1.4, 2, 3.5, 5.2, 5.6, 9 } do
				local sent = row:Press(now, "M1", "Playing") ~= nil
				local pressed = QuitModel.pressLeave(button, now) == "Send"
				t.expect(tostring(now) .. " " .. tostring(sent)).toBe(tostring(now) .. " " .. tostring(pressed))
				t.expect(row.Tokens).toBeCloseTo(button.Tokens, 1e-9)
				if sent then
					sends += 1
					row:Reply({ MatchId = "M1", Ok = false, Reason = "InCombat" }, now + 0.05)
				end
				if pressed then
					QuitModel.replyLeave(button, false, "InCombat", now + 0.05)
				end
			end
			t.expect(sends).toBe(row.Sent)
			t.expect(button.Sent).toBe(row.Sent)
			t.expect(sends < 10).toBe(true) -- the budget refused some presses on both
		end)
	end)
end
]==]))
return table.concat(out, "\n")
