--!strict
-- Lobby/LobbyDrips (2026-10-05): the lobby's GAMEMODES / SPAWN / PASS plates drip from the droplets right
-- under them while hovered (the user's reference: a drop that runs down, hangs, is pulled back up, rests).
-- The authored template: each plate has DripStyle = "Ooze" and its two bottom droplets as pictures, Drip1
-- (left) and Drip2 (right), behind its Plate art and hanging from its lower edge. The bound screen (the
-- LobbyScreen binder on a script-free clone): the droplets show at rest, and only the hovered plate oozes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local LobbyScreen = require(Controllers.LobbyController.Screens.LobbyScreen)

local PLATES = { "OrangePlate", "LimePlate", "PurplePlate" }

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

-- Waits (up to `timeout` s) until `done()` holds: tweens run slower when Studio draws slowly.
local function waitFor(done: () -> boolean, timeout: number)
	local deadline = os.clock() + timeout
	while not done() and os.clock() < deadline do
		task.wait()
	end
end

local function plateOf(gui: Instance, name: string): ImageButton
	local screen = gui:FindFirstChild("Screen") :: Instance
	local plates = screen:FindFirstChild("BottomPlates") :: Instance
	return plates:FindFirstChild(name) :: ImageButton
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

	t.it("each plate has two droplet pictures behind its art, hanging from its lower edge (template)", function()
		local gui = template()
		t.expect(gui).never.toBeNil()
		for _, name in PLATES do
			local plate = plateOf(gui :: ScreenGui, name)
			t.expect(plate:GetAttribute("DripStyle")).toBe("Ooze")
			local art = plate:FindFirstChild("Plate") :: ImageLabel
			local lefts: { number } = {}
			for _, dripName in { "Drip1", "Drip2" } do
				local drip = plate:FindFirstChild(dripName) :: ImageLabel
				t.expect(drip).never.toBeNil()
				t.expect(drip:IsA("ImageLabel")).toBe(true)
				t.expect(drip.Image).never.toBe("")
				t.expect(drip.ZIndex < art.ZIndex).toBe(true) -- behind the art: its top tucks under the body
				t.expect(drip.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				local top = drip.Position.Y.Scale - drip.Size.Y.Scale / 2
				local bottom = drip.Position.Y.Scale + drip.Size.Y.Scale / 2
				local left = drip.Position.X.Scale - drip.Size.X.Scale / 2
				local right = drip.Position.X.Scale + drip.Size.X.Scale / 2
				t.expect(top > 0.6 and top < 1).toBe(true) -- starts under the body's lower part
				t.expect(bottom <= 1.01).toBe(true) -- hangs within the plate's rect at rest
				t.expect(left > 0 and right < 1).toBe(true)
				table.insert(lefts, left)
			end
			t.expect(lefts[1] < 0.5 and lefts[2] > 0.5).toBe(true) -- Drip1 left, Drip2 right
		end
	end)

	t.it("the bound lobby shows the droplets at rest and drips only the hovered plate", function()
		local source = template()
		t.expect(source).never.toBeNil()
		local gui = ScreenCloner.CloneScreen(source :: ScreenGui, nil, 40) :: ScreenGui
		local binder = LobbyScreen.new(gui, {
			Open = function(_screen: string) end,
			Deploy = function() end,
			Settings = function() end,
			Soon = function(_button: GuiObject, _what: string) end,
		}, nil)
		for _, name in PLATES do
			local drips = UiFx.Drips(plateOf(gui, name)) :: UiFx.DripSet
			t.expect(drips).never.toBeNil()
			t.expect(drips.Style).toBe("Ooze")
			t.expect(drips:IsHidden()).toBe(false)
			t.expect(drips:IsOozing()).toBe(false)
			t.expect(drips:GetState().Visible).toEqual({ true, true })
		end
		local spawn = plateOf(gui, "LimePlate")
		local drip = spawn:FindFirstChild("Drip1") :: ImageLabel
		local rest = drip.Size.Y.Scale
		local handle = UiFx.Get(spawn)
		t.expect(handle).never.toBeNil()
		local spawnHandle = handle :: UiFx.ButtonHandle
		spawnHandle:Feed("PointerEnter")
		t.expect((UiFx.Drips(spawn) :: UiFx.DripSet):IsOozing()).toBe(true)
		t.expect((UiFx.Drips(plateOf(gui, "OrangePlate")) :: UiFx.DripSet):IsOozing()).toBe(false)
		t.expect((UiFx.Drips(plateOf(gui, "PurplePlate")) :: UiFx.DripSet):IsOozing()).toBe(false)
		task.wait(0.6)
		t.expect(drip.Size.Y.Scale / rest).toBeGreaterThan(1.15) -- running down
		spawnHandle:Feed("PointerLeave")
		waitFor(function(): boolean
			return math.abs(drip.Size.Y.Scale / rest - 1) < 1e-4
		end, 2)
		t.expect(drip.Size.Y.Scale / rest).toBeCloseTo(1, 1e-4)
		binder:Destroy()
		gui:Destroy()
	end)
end
