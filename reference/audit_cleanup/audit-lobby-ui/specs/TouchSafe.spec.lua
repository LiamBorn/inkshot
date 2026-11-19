--!strict
--[[
	Audit/Lobby/TouchSafe (audit 2026-11-14, round 7; reference/audit_cleanup/ROUND7.md "audit-lobby-ui"): the phone /
	touch switches ship OFF (attributes on their ModuleScripts, unset), and their layout maths:
	  * client_ui_lobby #42: PartyToast SafeTouch (DeviceSafeInsets + 44 pt ACCEPT / DECLINE areas: PartyToast.hitBoxes),
	    WalkTouch SafeInsets (DeviceSafeInsets);
	  * client_ui_meta #24: EmoteWheel TouchTargets (44 px option areas: EmoteWheel.hitExtra);
	  * client_ui_meta #36: EquipController TouchBack (no spec here: it needs a live Join frame), EquipViewV5
	    PhoneTouchOnly (EquipViewV5.touchScreen);
	  * client_ui_meta #8: Missions SafeInsets (the bound PassScreen gets DeviceSafeInsets).
	Every attribute a case sets is put back (pcall + restore). Edit mode; guis go under a non-Archivable spec folder.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Fake = require(script.Parent.Parent.Parent.Lobby.MissionsFake) :: any

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local ToastModule = Controllers.PartyController.PartyToast
local WalkModule = Controllers.LobbyController.LobbyWalk.WalkTouch
local WheelModule = Controllers.EmoteController.EmoteWheel
local EquipModule = Controllers.EquipController
local ViewModule = Controllers.EquipController.EquipViewV5
local MissionsModule = Controllers.PassController.Missions

local PartyToast = require(ToastModule) :: any
local WalkTouch = require(WalkModule) :: any
local EmoteWheel = require(WheelModule) :: any
local EquipViewV5 = require(ViewModule) :: any
local Missions = require(MissionsModule) :: any

local SWITCHES = {
	{ ToastModule, "SafeTouch" },
	{ WalkModule, "SafeInsets" },
	{ WheelModule, "TouchTargets" },
	{ EquipModule, "TouchBack" },
	{ ViewModule, "PhoneTouchOnly" },
	{ MissionsModule, "SafeInsets" },
}

local function holder(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "TouchSafeSpec"
	folder.Archivable = false
	folder.Parent = ServerStorage
	return folder
end

-- runs `fn` with `module`'s attribute `name` set to `value`, then puts the old value back (also when fn errors)
local function withAttribute(module: Instance, name: string, value: any, fn: () -> ())
	local old = module:GetAttribute(name)
	module:SetAttribute(name, value)
	local ok, problem = pcall(fn)
	module:SetAttribute(name, old)
	if not ok then
		error(problem, 0)
	end
end

local function toastEnv(parent: Instance, device: string): any
	return {
		Lobby = function(): any
			return nil
		end,
		Device = function(): string
			return device
		end,
		Now = function(): number
			return 100
		end,
		KeyHints = function(): boolean
			return true
		end,
		OnAccept = function(_from: number) end,
		OnDecline = function(_from: number) end,
		Parent = parent,
	}
end

return function(t: TestKit.Context)
	t.describe("Audit/Lobby: phone / touch switches (round 7)", function()
		t.it("ships off: every round-7 switch attribute is unset", function()
			for _, s in SWITCHES do
				t.expect((s[1] :: Instance):GetAttribute(s[2])).toBeNil()
			end
		end)

		t.it("lobby#42: the invite's touch areas are 44 screen px, never past the gap's middle, below the body bar", function()
			for _, k in { 1, 0.6, 0.473, 0.36, 0.25 } do
				local boxes = PartyToast.hitBoxes(k)
				local a, d = boxes.Accept, boxes.Decline
				t.expect(a[3] * k >= 44 - 1e-6).toBe(true)
				t.expect(a[4] * k >= 44 - 1e-6).toBe(true)
				t.expect(d[3] * k >= 44 - 1e-6).toBe(true)
				t.expect(d[4] * k >= 44 - 1e-6).toBe(true)
				t.expect(a[1] + a[3]).toBeCloseTo(167, 1e-6) -- ACCEPT ends at the gap's middle
				t.expect(d[1]).toBeCloseTo(167, 1e-6) -- DECLINE starts there
				t.expect(a[1] <= 33 + 1e-6).toBe(true) -- covers the whole ACCEPT bar (33 .. 163)
				t.expect(d[1] + d[3] >= 289 - 1e-6).toBe(true) -- and DECLINE (171 .. 289)
				t.expect(a[2]).toBe(82) -- 4 px above the bars, under the body bar (it ends at 78)
				t.expect(a[2] + a[4] >= 120 - 1e-6).toBe(true) -- down past the bars' bottom
				t.expect(a[3] % 1 == 0 and a[4] % 1 == 0 and d[3] % 1 == 0).toBe(true) -- whole design px (offsets are integers)
			end
			local pc = PartyToast.hitBoxes(1)
			t.expect(pc.Accept[3]).toBe(134)
			t.expect(pc.Accept[4]).toBe(44)
		end)

		t.it("lobby#42: with SafeTouch the toast is notch-safe and shows its touch areas on touch only", function()
			local parent = holder()
			local ok, problem = pcall(function()
				-- off: no areas (the gui is notch-safe already: IgnoreGuiInset = true gives DeviceSafeInsets)
				local plain = PartyToast.new(toastEnv(parent, "Touch"))
				t.expect(plain.Gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
				t.expect(plain.Gui:FindFirstChild("AcceptHit", true)).toBeNil()
				plain:Destroy()
				withAttribute(ToastModule, "SafeTouch", true, function()
					local toast = PartyToast.new(toastEnv(parent, "Touch"))
					t.expect(toast.Gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
					local accept = toast.Gui:FindFirstChild("AcceptHit", true) :: TextButton
					local decline = toast.Gui:FindFirstChild("DeclineHit", true) :: TextButton
					t.expect(accept ~= nil and decline ~= nil).toBe(true)
					t.expect(accept.Visible).toBe(false)
					toast:Show({ FromUserId = 1, Name = "Spec", ExpiresAt = 160 })
					t.expect(accept.Visible).toBe(true)
					t.expect(decline.Visible).toBe(true)
					local k = toast:Inspect().Scale
					local want = PartyToast.hitBoxes(k).Accept
					t.expect(accept.Size.X.Offset).toBeCloseTo(want[3], 1e-3)
					t.expect(accept.Size.Y.Offset).toBeCloseTo(want[4], 1e-3)
					toast:Destroy()
					local pc = PartyToast.new(toastEnv(parent, "PC"))
					pc:Show({ FromUserId = 1, Name = "Spec", ExpiresAt = 160 })
					t.expect((pc.Gui:FindFirstChild("AcceptHit", true) :: TextButton).Visible).toBe(false)
					pc:Destroy()
				end)
			end)
			parent:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("lobby#42: with SafeInsets the lobby's touch stick gui is notch-safe", function()
			local parent = holder()
			local ok, problem = pcall(function()
				local plain = WalkTouch.new(parent)
				local gui = parent:FindFirstChild(WalkTouch.Tuning.GuiName) :: ScreenGui
				t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets) -- already (IgnoreGuiInset = true)
				plain:Destroy()
				withAttribute(WalkModule, "SafeInsets", true, function()
					local touch = WalkTouch.new(parent)
					local safeGui = parent:FindFirstChild(WalkTouch.Tuning.GuiName) :: ScreenGui
					t.expect(safeGui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
					local jump = safeGui:FindFirstChild("Jump") :: TextButton
					t.expect(jump.Size.X.Offset >= 44).toBe(true) -- JUMP is over 44 pt already
					touch:Destroy()
				end)
			end)
			parent:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("meta#24: the emote options' touch areas reach 44 px on a phone and add nothing on PC", function()
			local phone = EmoteWheel.hitExtra(393 / 1080) -- iPhone 15 landscape: the board's px per design px
			t.expect(phone.X).toBe(0) -- 150 x 0.364 = 55 px wide already
			t.expect(phone.Y).toBe(math.ceil(44 - 64 * 393 / 1080)) -- whole px: GUI offsets are integers
			t.expect(64 * 393 / 1080 + phone.Y >= 44).toBe(true)
			local pc = EmoteWheel.hitExtra(1)
			t.expect(pc.X).toBe(0)
			t.expect(pc.Y).toBe(0)
			local tiny = EmoteWheel.hitExtra(0.25)
			t.expect(150 * 0.25 + tiny.X >= 44 and 150 * 0.25 + tiny.X < 45).toBe(true)
			t.expect(64 * 0.25 + tiny.Y >= 44 and 64 * 0.25 + tiny.Y < 45).toBe(true)
		end)

		t.it("meta#24: with TouchTargets each option gets an invisible Hit area, sized and armed with the wheel", function()
			local parent = holder()
			local ok, problem = pcall(function()
				local plain = EmoteWheel.build(parent)
				t.expect(plain.Options[1].Hit).toBeNil()
				plain:Destroy()
				EmoteWheel.ForceTouch = true
				withAttribute(WheelModule, "TouchTargets", true, function()
					local wheel = EmoteWheel.build(parent)
					local f = 393 / 1080
					wheel:Resize(f)
					for _, option in wheel.Options do
						local hit = option.Hit :: TextButton
						t.expect(hit ~= nil).toBe(true)
						t.expect(hit.BackgroundTransparency).toBe(1)
						t.expect(hit.Text).toBe("")
						t.expect(hit.Size.Y.Offset).toBe(math.ceil(44 - 64 * f))
						t.expect(64 * f + hit.Size.Y.Offset >= 44).toBe(true)
					end
					wheel:Render(1, 1, nil, nil)
					t.expect(wheel.Options[1].Hit.Active).toBe(true)
					wheel:Render(0.7, 0, nil, nil)
					t.expect(wheel.Options[1].Hit.Active).toBe(false)
					wheel:Destroy()
				end)
			end)
			EmoteWheel.ForceTouch = nil
			parent:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("meta#36: the loadout's touch test answers a boolean (PhoneTouchOnly asks it)", function()
			t.expect(type(EquipViewV5.touchScreen())).toBe("boolean")
		end)

		t.it("meta#8: with SafeInsets the bound PassScreen is notch-safe; without, the template's None stays", function()
			local ui = StarterGui:FindFirstChild("UI")
			local template = ui and ui:FindFirstChild("PassScreen")
			t.expect(template ~= nil).toBe(true)
			local actions = {
				Back = function() end,
				Claim = function(): (boolean, string?)
					return false, "Refused"
				end,
				Reset = function(): (boolean, string?)
					return false, "Refused"
				end,
				Plus = function(): boolean
					return false
				end,
				Sound = function() end,
				Revealed = function(): boolean
					return true
				end,
				ServerNow = function(): number
					return 1762231560
				end,
				Input = function(): any
					return { Touch = true, TenFoot = false, Gamepad = false }
				end,
			}
			local made: { Instance } = {}
			local ok, problem = pcall(function()
				local plainGui = Fake.template()
				table.insert(made, plainGui)
				local before = plainGui.ScreenInsets
				local plain = Missions.bind(plainGui, actions)
				t.expect(plainGui.ScreenInsets).toBe(before) -- off: bind leaves the screen's insets alone
				plain:Destroy()
				withAttribute(MissionsModule, "SafeInsets", true, function()
					local gui = Fake.template()
					table.insert(made, gui)
					local binder = Missions.bind(gui, actions)
					t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
					binder:Destroy()
				end)
				t.expect((template :: ScreenGui).ScreenInsets).toBe(Enum.ScreenInsets.None) -- the template untouched
			end)
			for _, gui in made do
				gui:Destroy()
			end
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
