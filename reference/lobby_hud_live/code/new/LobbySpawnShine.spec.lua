--!strict
-- Lobby/LobbySpawnShine (2026-10-06): a soft white band sweeps across the lobby's SPAWN plate every couple
-- of seconds (the user's reference video), while SPAWN can be pressed. The template: SPAWN's plate art
-- names its "ShineMask" (a white silhouette of the coloured art). The bound screen (LobbyScreen binder on a
-- script-free clone): the kit's UiFx.Shine on SPAWN only, off while SPAWN is disabled, gone on Destroy,
-- none with reduced motion. Plus UiFx.Shine's Sweep / Easing / Mask options.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local LobbyScreen = require(Controllers.LobbyController.Screens.LobbyScreen)

local SHINE = "UiFxShine"

-- (Lobby HUD, 2026-10-12) the Group 367 lobby's plates: the live lobby while it has them, else its parked copy
-- Drafts.LobbyScreen_Group367 (the rollback path); the LobyHUD lobby's SPAWN is Lobby/LobbyHud.spec's
local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local gui = if folder ~= nil then folder:FindFirstChild("LobbyScreen") else nil
	local screen = if gui ~= nil then gui:FindFirstChild("Screen") else nil
	if gui ~= nil and gui:IsA("ScreenGui") and screen ~= nil and screen:FindFirstChild("BottomPlates") ~= nil then
		return gui
	end
	local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_Group367") else nil
	return if parked ~= nil and parked:IsA("ScreenGui") then parked else nil
end

local function plateArt(gui: Instance, name: string): ImageLabel
	local screen = gui:FindFirstChild("Screen") :: Instance
	local plates = screen:FindFirstChild("BottomPlates") :: Instance
	local plate = plates:FindFirstChild(name) :: Instance
	return plate:FindFirstChild("Plate") :: ImageLabel
end

local function bind(gui: ScreenGui): any
	return LobbyScreen.new(gui, {
		Open = function(_screen: string) end,
		Deploy = function() end,
		Settings = function() end,
		Soon = function(_button: GuiObject, _what: string) end,
	}, nil)
end

-- The band's offset sampled every frame for `seconds`: its lowest and highest values.
local function sweepRange(gradient: UIGradient, seconds: number): (number, number)
	local low, high = math.huge, -math.huge
	local connection = RunService.Heartbeat:Connect(function()
		low = math.min(low, gradient.Offset.X)
		high = math.max(high, gradient.Offset.X)
	end)
	task.wait(seconds)
	connection:Disconnect()
	return low, high
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		UiFx.ResetConfiguration()
		UiFx.Configure({
			PlaySound = function(_cue: string) end,
			ReducedMotion = false,
		})
	end)

	t.afterEach(function()
		UiFx.ResetConfiguration()
	end)

	t.it("SPAWN's plate art names a white silhouette for its shine; the other plates have none (template)", function()
		local gui = template()
		t.expect(gui).never.toBeNil()
		local mask = plateArt(gui :: ScreenGui, "LimePlate"):GetAttribute("ShineMask")
		t.expect(type(mask) == "string" and string.match(mask :: string, "^rbxassetid://%d+$") ~= nil).toBe(true)
		t.expect(plateArt(gui :: ScreenGui, "OrangePlate"):GetAttribute("ShineMask")).toBeNil()
		t.expect(plateArt(gui :: ScreenGui, "PurplePlate"):GetAttribute("ShineMask")).toBeNil()
	end)

	t.it("the bound lobby sweeps a band across SPAWN every couple of seconds while SPAWN can be pressed", function()
		local source = template()
		t.expect(source).never.toBeNil()
		local gui = ScreenCloner.CloneScreen(source :: ScreenGui, nil, 40) :: ScreenGui
		local binder = bind(gui)
		local art = plateArt(gui, "LimePlate")
		local overlay = art:FindFirstChild(SHINE) :: ImageLabel
		t.expect(overlay).never.toBeNil()
		t.expect(overlay.Image).toBe(art:GetAttribute("ShineMask")) -- the silhouette, not the coloured art
		t.expect(overlay.ImageColor3).toBe(Color3.new(1, 1, 1))
		t.expect(binder:Inspect().SpawnShine).toBe(true)
		t.expect(plateArt(gui, "OrangePlate"):FindFirstChild(SHINE)).toBeNil()
		t.expect(plateArt(gui, "PurplePlate"):FindFirstChild(SHINE)).toBeNil()
		-- one full pass within a period (+ margin): from off the left edge to off the right edge
		local gradient = overlay:FindFirstChildOfClass("UIGradient") :: UIGradient
		local low, high = sweepRange(gradient, LobbyScreen.SpawnShine.Period + 0.4)
		t.expect(low).toBeLessThan(-0.9)
		t.expect(high).toBeGreaterThan(0.9)
		-- SPAWN can't be pressed (deploying): no shine; ready again: back
		binder:SetSpawn("Spawning", false, "")
		t.expect(art:FindFirstChild(SHINE)).toBeNil()
		t.expect(binder:Inspect().SpawnShine).toBe(false)
		binder:SetSpawn("Ready", true, "Press F")
		t.expect(art:FindFirstChild(SHINE)).never.toBeNil()
		binder:Destroy()
		t.expect(art:FindFirstChild(SHINE)).toBeNil()
		gui:Destroy()
	end)

	t.it("shows no shine with reduced motion", function()
		UiFx.Configure({ ReducedMotion = true })
		local gui = ScreenCloner.CloneScreen(template() :: ScreenGui, nil, 40) :: ScreenGui
		local binder = bind(gui)
		t.expect(plateArt(gui, "LimePlate"):FindFirstChild(SHINE)).toBeNil()
		t.expect(binder:Inspect().SpawnShine).toBe(false)
		binder:Destroy()
		gui:Destroy()
	end)

	t.it("UiFx.Shine: Mask shapes the band, Sweep / Easing time a pass, and the defaults are unchanged", function()
		local image = Instance.new("ImageLabel")
		image.Image = "rbxassetid://1"
		image.ImageRectOffset = Vector2.new(4, 4)
		image.ImageRectSize = Vector2.new(16, 16)
		local shine = UiFx.Shine(image, { Period = 1, Sweep = 0.4, Easing = Enum.EasingStyle.Linear, Mask = "rbxassetid://2" })
		local overlay = image:FindFirstChild(SHINE) :: ImageLabel
		t.expect(overlay.Image).toBe("rbxassetid://2")
		t.expect(overlay.ImageRectSize).toBe(Vector2.zero) -- a mask is a whole picture
		local gradient = overlay:FindFirstChildOfClass("UIGradient") :: UIGradient
		-- waits out the rest of the period first (0.6 s), then crosses
		local low, high = sweepRange(gradient, 0.45)
		t.expect(high).toBe(-1)
		low, high = sweepRange(gradient, 0.85)
		t.expect(high).toBeGreaterThan(0.9)
		shine:Destroy()
		t.expect(image:FindFirstChild(SHINE)).toBeNil()
		local plain = UiFx.Shine(image) -- no options: the target's own image and rect, as before
		local copy = image:FindFirstChild(SHINE) :: ImageLabel
		t.expect(copy.Image).toBe("rbxassetid://1")
		t.expect(copy.ImageRectSize).toBe(Vector2.new(16, 16))
		plain:Destroy()
		image:Destroy()
	end)
end
