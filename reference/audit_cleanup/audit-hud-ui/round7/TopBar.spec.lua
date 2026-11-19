--!strict
-- Audit/Hud/TopBar (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7): GameplayHUDNew.TopBarClear (OFF by
-- default: the look is the user's design) and its maths. The HUD ScreenGui (DeviceSafeInsets, IgnoreGuiInset) shares
-- Roblox's top-bar band. Measured 11-14 03:39Z in Play on PC: GuiService.TopbarInset (208, 0)-(1464, 58), nothing at
-- the right, so Roblox's buttons take only the band's top-left 208 x 58 px. A phone's band is modelled from that: the
-- buttons start at the left safe edge (iPhone 15 landscape: 59 pt) and end 208 px later; the band ends at the right safe
-- edge. On the live template only the full top-10 roster's left end reaches them on a phone; nothing does on PC.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Screens = Controllers.UIController.MatchHud.Screens
local GameplayHUDNew = require(Screens.GameplayHUDNew) :: any
local ServerStatus = require(Screens.GameplayHUDNew.ServerStatus) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local PC_INSET = Rect.new(208, 0, 1464, 58)
local PHONE = { X = 59, Y = 0, W = 734, H = 372 } -- iPhone 15 landscape, the safe area (852 x 393 pt, insets 59 / 59 / 21)
local PHONE_INSET = Rect.new(59 + 208, 0, 852 - 59, 58)

local function hudCopy(host: Instance): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live == nil or not live:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(live, host)
end

local function box(x: number, y: number, w: number, h: number): any
	return { X = x, Y = y, W = w, H = h }
end

return function(t: TestKit.Context)
	t.describe("the HUD's top row against Roblox's top bar (audit client_ui_hud#28)", function()
		t.it("TopBarClear is OFF by default (today's places); 4 px gap; the top row's parts", function()
			t.expect(GameplayHUDNew.TopBarClear).toBe(false)
			t.expect(GameplayHUDNew.TopBarGap).toBe(4)
			t.expect(table.concat(GameplayHUDNew.TopRow, ",")).toBe("Timer,PointsL,PointsR,Top10,ServerStatus,TagCounter,ModeLabel")
		end)

		t.it("topBarPush: only a box that reaches Roblox's buttons moves, to the band's bottom + the gap", function()
			local push = GameplayHUDNew.topBarPush
			t.expect(push(box(300, 5, 200, 45), PC_INSET, 4)).toBe(0) -- the band's free middle
			t.expect(push(box(100, 60, 200, 40), PC_INSET, 4)).toBe(0) -- under the band
			t.expect(push(box(160, 38, 414, 65), PC_INSET, 4)).toBe(24) -- reaches the left corner: 58 + 4 - 38
			t.expect(push(box(1250, 10, 100, 20), Rect.new(208, 0, 1300, 58), 4)).toBe(52) -- something at the right
			t.expect(push(box(0, 0, 100, 20), Rect.new(0, 0, 0, 0), 4)).toBe(0) -- no top bar
		end)

		t.it("layoutBox: scale + offset, AnchorPoint and a FitWithinMaxSize ratio, as the engine lays it out", function()
			local frame = Instance.new("Frame")
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.Position = UDim2.new(0.5, 0, 0.25, 10)
			frame.Size = UDim2.fromScale(0.5, 0.5)
			local ratio = Instance.new("UIAspectRatioConstraint")
			ratio.AspectRatio = 2
			ratio.Parent = frame
			local b = GameplayHUDNew.layoutBox(frame, box(0, 0, 800, 400))
			-- 400 x 200 box, ratio 2: 400 x 200 (fits), centred at (400, 110)
			t.expect(b.W).toBeCloseTo(400, 1e-6)
			t.expect(b.H).toBeCloseTo(200, 1e-6)
			t.expect(b.X).toBeCloseTo(200, 1e-6)
			t.expect(b.Y).toBeCloseTo(10, 1e-6)
			frame:Destroy()
		end)

		t.it("on the live template: on a phone only the full roster (Top10) moves under the band; on PC nothing moves", function()
			local host = Instance.new("Folder")
			local ok, err = pcall(function()
				local gui = hudCopy(host)
				t.expect(gui ~= nil).toBe(true)
				if gui == nil then
					return
				end
				local root = gui:FindFirstChild("Screen") :: GuiObject
				-- PC first (the template untouched)
				local pc = GameplayHUDNew.clearTopBar(root, box(0, 0, 1464, 640), PC_INSET)
				t.expect(next(pc)).toBeNil()
				-- a phone
				local top10 = root:FindFirstChild("Top10") :: GuiObject
				local before = top10.Position
				local topBox = GameplayHUDNew.layoutBox(top10, GameplayHUDNew.layoutBox(root, PHONE))
				t.expect(topBox.Y).toBeLessThan(58)
				t.expect(topBox.X).toBeLessThan(PHONE_INSET.Min.X)
				local pushes = GameplayHUDNew.clearTopBar(root, PHONE, PHONE_INSET)
				local names = {}
				for name in pushes do
					table.insert(names, name)
				end
				table.sort(names)
				t.expect(table.concat(names, ",")).toBe("Top10")
				local expected = math.ceil(58 + 4 - topBox.Y)
				t.expect(pushes.Top10).toBe(expected)
				t.expect(top10.Position.Y.Offset).toBe(before.Y.Offset + expected)
				t.expect(top10.Position.Y.Scale).toBe(before.Y.Scale)
				t.expect(top10:GetAttribute("TopBarPush")).toBe(expected)
				-- the clock, the Points and the status row stay where they are
				for _, name in { "Timer", "PointsL", "PointsR", "ServerStatus", "TagCounter" } do
					local part = root:FindFirstChild(name) :: GuiObject?
					if part ~= nil then
						t.expect(part:GetAttribute("TopBarPush")).toBeNil()
					end
				end
			end)
			host:Destroy()
			if not ok then
				error(err, 0)
			end
		end)

		t.it("ServerStatus keeps a pushed home's offset on a phone (its x1.5 compact row; offsets were dropped before)", function()
			local host = Instance.new("Frame")
			local ok, err = pcall(function()
				local gui = hudCopy(host)
				if gui == nil then
					return
				end
				local status = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("ServerStatus") :: GuiObject
				status.Parent = host
				local p = status.Position
				status.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + 25)
				local row = ServerStatus.new({ Root = status, Live = false })
				row:Step({ Now = 1, Dt = 1 / 60, Device = "Touch" })
				t.expect(status.Position.Y.Offset).toBe(p.Y.Offset + 25)
				t.expect(status.Position.Y.Scale).toBeCloseTo(p.Y.Scale, 1e-6)
				row:Step({ Now = 2, Dt = 1 / 60, Device = "KeyboardMouse" })
				t.expect(status.Position.Y.Offset).toBe(p.Y.Offset + 25)
			end)
			host:Destroy()
			if not ok then
				error(err, 0)
			end
		end)
	end)
end
