--!strict
-- Hud/GrenadeNotice (grenade limit, user request 2026-10-10: 2 grenades per life, "a notification where the grenade
-- button is ... 'Out of grenades'"): the Grenade key on a detached, script-free copy of the designer's
-- GameplayHUDScreen (GrenadeNotice: grey with none left, "OUT OF GRENADES" above it after a refused throw, scale and
-- colours only), the HUD Store's GrenadesLeft, and the touch BOMB button (TouchView: the disabled look and the same
-- message). Edit mode; the place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local GrenadeNotice = require(MatchHudFolder.Screens.GrenadeNotice)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local TouchLayout = require(Controllers.MobileController.TouchLayout)
local TouchView = require(Controllers.MobileController.TouchView)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

local ATTR = Keys.CombatantAttributes
local T = GrenadeNotice.Timing

local function hudCopy(host: Instance): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if source == nil or not source:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(source, host)
end

-- Every transparency under `root` (screen fades own them: the notice must never write one).
local function transparencies(root: Instance, skip: Instance?): { [string]: number }
	local list: { [string]: number } = {}
	for _, item in root:GetDescendants() do
		if skip ~= nil and (item == skip or item:IsDescendantOf(skip)) then
			continue
		end
		local key = item:GetFullName()
		if item:IsA("GuiObject") then
			list[key .. ".Background"] = item.BackgroundTransparency
		end
		if item:IsA("TextLabel") then
			list[key .. ".Text"] = item.TextTransparency
		elseif item:IsA("UIStroke") then
			list[key .. ".Stroke"] = item.Transparency
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("GrenadeNotice timing", function()
		t.it("pops up, holds, then shrinks away; reduced motion shows it still; the key shakes briefly", function()
			t.expect(GrenadeNotice.popScale(-0.1)).toBeNil()
			t.expect(GrenadeNotice.popScale(T.PopIn) :: number).toBeCloseTo(T.Peak, 1e-6)
			t.expect(GrenadeNotice.popScale(T.PopIn + T.Settle + 0.01)).toBe(1)
			t.expect(GrenadeNotice.popScale(T.Hold - 0.01)).toBe(1)
			local out = GrenadeNotice.popScale(T.Hold + T.PopOut / 2) :: number
			t.expect(out > 0 and out < 1).toBe(true)
			t.expect(GrenadeNotice.popScale(T.Hold + T.PopOut)).toBeNil()
			t.expect(GrenadeNotice.popScale(math.huge)).toBeNil()
			t.expect(GrenadeNotice.popScale(0.01, true)).toBe(1)
			t.expect(GrenadeNotice.popScale(T.Hold, true)).toBeNil()
			t.expect(GrenadeNotice.shakeOffset(0.03) ~= 0).toBe(true)
			t.expect(GrenadeNotice.shakeOffset(T.Shake)).toBe(0)
			t.expect(GrenadeNotice.shakeOffset(0.03, true)).toBe(0)
			t.expect(GrenadeNotice.Text).toBe("OUT OF GRENADES")
		end)
	end)

	t.describe("GrenadeNotice on the Grenade key", function()
		t.it("greys the key with none left and pops OUT OF GRENADES above it after a refused throw", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.skip("no GameplayHUDScreen template in this place", function() end)
				host:Destroy()
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local bar = root:FindFirstChild("KeyBar") :: GuiObject?
			if bar == nil then
				t.skip("the GameplayHUDScreen has no KeyBar", function() end)
				host:Destroy()
				return
			end
			local shortcut = bar:FindFirstChild("GrenadeShortcut") :: GuiObject
			local home = shortcut.Position
			local label = (shortcut :: any).GrenadeKey.Label.Text :: TextLabel
			local keycap = (shortcut :: any).GrenadeKey.Keycap :: Frame
			local baseText, baseKeycap = label.TextColor3, keycap.BackgroundColor3
			local before = transparencies(bar)

			local notice = GrenadeNotice.new(root) :: GrenadeNotice.Notice
			t.expect(notice ~= nil).toBe(true)
			local message = bar:FindFirstChild("GrenadeNotice") :: GuiObject
			t.expect(message ~= nil).toBe(true)
			t.expect(message.Visible).toBe(false)
			-- centred over the Grenade shortcut, its bottom just above the bar, in the HUD's font
			t.expect(message.AnchorPoint).toBe(Vector2.new(0.5, 1))
			t.expect(message.Position.X.Scale).toBeCloseTo(home.X.Scale, 1e-6)
			t.expect(message.Position.Y.Scale < 0).toBe(true)
			local messageText = message:FindFirstChild("Text") :: TextLabel
			t.expect(string.find(messageText.FontFace.Family, "Fredoka") ~= nil).toBe(true)

			notice:Step({ Now = 1, Empty = false })
			t.expect(notice:Inspect().Empty).toBe(false)
			t.expect(notice:Inspect().Shown).toBe(false)
			t.expect(label.TextColor3).toBe(baseText)
			-- none left: the key goes grey (colours only)
			notice:Step({ Now = 1.1, Empty = true })
			t.expect(notice:Inspect().Empty).toBe(true)
			t.expect(label.TextColor3).toBe(GrenadeNotice.EmptyText)
			t.expect(keycap.BackgroundColor3).toBe(GrenadeNotice.EmptyKeycap)
			-- a refused throw: the message pops up, the key shakes, then both settle
			notice:Refused(2)
			notice:Step({ Now = 2.03, Empty = true })
			if not UiFx.IsReducedMotion() then
				t.expect(shortcut.Position.X.Offset ~= home.X.Offset).toBe(true)
			end
			notice:Step({ Now = 2.5, Empty = true })
			local shown = notice:Inspect()
			t.expect(shown.Shown).toBe(true)
			t.expect(shown.Text).toBe("OUT OF GRENADES")
			t.expect(shown.Scale).toBe(1)
			t.expect(message.Visible).toBe(true)
			t.expect(messageText.TextColor3).toBe(GrenadeNotice.Color)
			t.expect(shortcut.Position).toBe(home)
			notice:Step({ Now = 2 + T.Hold + T.PopOut + 0.01, Empty = true })
			t.expect(notice:Inspect().Shown).toBe(false)
			t.expect(message.Visible).toBe(false)
			-- a new life: back to the designer's colours
			notice:Step({ Now = 6, Empty = false })
			t.expect(label.TextColor3).toBe(baseText)
			t.expect(keycap.BackgroundColor3).toBe(baseKeycap)
			-- not one transparency of the bar was written (screen fades restore them)
			local after = transparencies(bar, message)
			for key, value in before do
				t.expect(after[key]).toBe(value)
			end
			notice:Refused(7)
			notice:Step({ Now = 7.05, Empty = true })
			notice:Destroy()
			t.expect(bar:FindFirstChild("GrenadeNotice")).toBeNil()
			t.expect(label.TextColor3).toBe(baseText)
			t.expect(shortcut.Position).toBe(home)
			host:Destroy()
		end)

		t.it("is nil on a screen without the key bar", function()
			local frame = Instance.new("Frame")
			t.expect(GrenadeNotice.new(frame)).toBeNil()
			frame:Destroy()
		end)
	end)

	t.describe("Store", function()
		t.it("keeps the local record's GrenadesLeft (nil = no limit)", function()
			local store = Store.new()
			t.expect((store:Ensure(3) :: Store.Combatant).GrenadesLeft).toBeNil()
			store:ApplyAttribute(3, ATTR.GrenadesLeft, 2)
			t.expect((store:Get(3) :: Store.Combatant).GrenadesLeft).toBe(2)
			store:ApplyAttribute(3, ATTR.GrenadesLeft, 0)
			t.expect((store:Get(3) :: Store.Combatant).GrenadesLeft).toBe(0)
			store:ApplyAttribute(3, ATTR.GrenadesLeft, nil)
			t.expect((store:Get(3) :: Store.Combatant).GrenadesLeft).toBeNil()
		end)
	end)

	t.describe("touch BOMB", function()
		t.it("looks disabled with none left (FIRE unchanged) and shows OUT OF GRENADES above it", function()
			local holder = Instance.new("Frame")
			holder.Size = UDim2.fromOffset(1280, 720)
			local view = TouchView.new(holder, { SubWeapon = "BOMB", Fire = "FIRE" }, "MAP")
			view:SetLayout(TouchLayout.compute(Vector2.new(1280, 720), { HudScale = 0.6 }))
			local function render(empty: boolean, scale: number?)
				view:Render({
					Stick = { Active = false, Base = Vector2.zero, Knob = Vector2.zero },
					Pressed = {},
					Disabled = {},
					SquidOn = false,
					MapOpen = false,
					SpecialCharge = 0,
					SpecialReady = false,
					Accent = Color3.new(1, 1, 1),
					Now = 1,
					SubEmpty = empty,
					SubNotice = scale,
				}, false)
			end
			local bomb = view.Root:FindFirstChild("SubWeapon") :: Frame
			local fire = view.Root:FindFirstChild("Fire") :: Frame
			local notice = bomb:FindFirstChild("GrenadeNotice") :: TextLabel
			t.expect(notice ~= nil).toBe(true)
			render(false, nil)
			local idle, fireIdle = bomb.BackgroundTransparency, fire.BackgroundTransparency
			t.expect(notice.Visible).toBe(false)
			render(true, 1)
			t.expect(bomb.BackgroundTransparency > idle).toBe(true)
			t.expect(fire.BackgroundTransparency).toBe(fireIdle)
			t.expect(notice.Visible).toBe(true)
			t.expect((notice:FindFirstChildOfClass("UIScale") :: UIScale).Scale).toBe(1)
			t.expect(string.find(notice.Text, "GRENADES") ~= nil).toBe(true)
			t.expect(notice.AnchorPoint).toBe(Vector2.new(0.5, 1)) -- above the button
			t.expect(notice.Position.Y.Scale < 0).toBe(true)
			render(false, nil)
			t.expect(bomb.BackgroundTransparency).toBe(idle)
			t.expect(notice.Visible).toBe(false)
			holder:Destroy()
		end)
	end)
end
