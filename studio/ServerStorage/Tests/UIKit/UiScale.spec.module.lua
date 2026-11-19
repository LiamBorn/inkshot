--!strict
-- UIKit/UiScale (Chat 30): the Scaler replacement's math at fake viewports (phone, PC, tablet, 4K
-- console), FitLine, text copies, and the real authored screens scaled at three resolutions (detached
-- clones of StarterGui.UI screens; the place is never modified).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UiScale = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiScale)

local ATTR = Keys.UiAttributes

-- Fake viewports (px) and their factors against 1920 x 1080.
local VIEWPORTS = {
	{ Name = "phone landscape", Size = Vector2.new(812, 375), Factor = 375 / 1080 },
	{ Name = "720p PC", Size = Vector2.new(1280, 720), Factor = 720 / 1080 },
	{ Name = "1080p", Size = Vector2.new(1920, 1080), Factor = 1 },
	{ Name = "tablet 4:3", Size = Vector2.new(2732, 2048), Factor = 2732 / 1920 },
	{ Name = "4K console", Size = Vector2.new(3840, 2160), Factor = 2 },
	{ Name = "ultrawide", Size = Vector2.new(3440, 1440), Factor = 1440 / 1080 },
}

local function authoredScreen(name: string): ScreenGui?
	local folder = StarterGui:FindFirstChild(Keys.Instances.StarterUi)
	local screen = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if screen ~= nil and screen:IsA("ScreenGui") then screen else nil
end

return function(t: TestKit.Context)
	t.describe("factor", function()
		t.it("is min(width / 1920, height / 1080) at every fake viewport", function()
			for _, viewport in VIEWPORTS do
				t.expect(UiScale.factor(viewport.Size)).toBeCloseTo(viewport.Factor, 1e-9)
			end
		end)

		t.it("honours a screen's DesignWidth / DesignHeight and is 1 while the size is unknown", function()
			t.expect(UiScale.factor(Vector2.new(1600, 900), 1600, 900)).toBeCloseTo(1, 1e-9)
			t.expect(UiScale.factor(Vector2.new(800, 900), 1600, 900)).toBeCloseTo(0.5, 1e-9)
			t.expect(UiScale.factor(Vector2.zero)).toBe(1)
			t.expect(UiScale.factor(Vector2.new(0 / 0, 100))).toBe(1)
			t.expect(UiScale.factor(Vector2.new(1920, 1080), 0, -5)).toBe(1) -- bad design size -> defaults
		end)
	end)

	t.describe("pixel values", function()
		t.it("scales stroke thickness with a 0.75 px floor, divided by a FitLine BigText scale", function()
			t.expect(UiScale.strokeThickness(4, 0.5)).toBeCloseTo(2, 1e-9)
			t.expect(UiScale.strokeThickness(4, 2)).toBeCloseTo(8, 1e-9)
			t.expect(UiScale.strokeThickness(1, 0.3)).toBeCloseTo(0.75, 1e-9)
			t.expect(UiScale.strokeThickness(0, 0.3)).toBe(0)
			t.expect(UiScale.strokeThickness(6, 2, 1.5)).toBeCloseTo(8, 1e-9)
			t.expect(UiScale.strokeThickness(6, 2, 0)).toBeCloseTo(12, 1e-9) -- a bad scale is ignored
		end)

		t.it("rounds shadow pixels and keeps a non-zero value at least 1 px", function()
			t.expect(UiScale.pixels(4, 0.35)).toBe(1)
			t.expect(UiScale.pixels(1, 0.35)).toBe(1)
			t.expect(UiScale.pixels(0, 2)).toBe(0)
			t.expect(UiScale.pixels(5, 1.5)).toBe(8) -- 7.5 rounds up
			t.expect(UiScale.pixels(-3, 0.5)).toBe(-2)
			t.expect(UiScale.pixels(-1, 0.1)).toBe(-1)
			t.expect(UiScale.pixels(10, 2)).toBe(20)
			t.expect(UiScale.pixels(10, 0 / 0)).toBe(0)
		end)

		t.it("clamps scaled text-size constraints to Roblox's 1..100", function()
			t.expect(UiScale.textSize(40, 0.5)).toBe(20)
			t.expect(UiScale.textSize(80, 2)).toBe(100)
			t.expect(UiScale.textSize(2, 0.1)).toBe(1)
		end)
	end)

	t.describe("FitLine", function()
		t.it("keeps a label that fits Roblox's 100 px text and enlarges a taller one", function()
			-- UDim2 scales are float32: 0.125 / 0.75 are exact, 0.1 is not (0.1 * 1000 > 100)
			local base = UDim2.new(0.75, 0, 0.125, 0)
			local k, size = UiScale.fitLine(base, 720)
			t.expect(k).toBeNil()
			t.expect(size).toBe(base)
			k, size = UiScale.fitLine(base, 800) -- exactly 100 px: still fits
			t.expect(k).toBeNil()
			k, size = UiScale.fitLine(base, 1440)
			t.expect(k).toBeCloseTo(1.8, 1e-9)
			t.expect(size.X.Scale).toBeCloseTo(0.75 / 1.8, 1e-6)
			t.expect(size.Y.Scale).toBeCloseTo(0.125 / 1.8, 1e-6)
			local offsetK, offsetSize = UiScale.fitLine(UDim2.new(0, 400, 0, 150), 500)
			t.expect(offsetK).toBeCloseTo(1.5, 1e-9)
			t.expect(offsetSize.Y.Offset).toBeCloseTo(100, 1e-9)
		end)

		t.it("enlarges a label above 100 px with a BigText UIScale and restores it when it fits again", function()
			local parent = Instance.new("Frame")
			parent.Size = UDim2.fromOffset(500, 1440)
			local label = Instance.new("TextLabel")
			local base = UDim2.new(0.75, 0, 0.125, 0)
			label.Size = base
			label:SetAttribute(ATTR.FitLine, true)
			local stroke = Instance.new("UIStroke")
			stroke:SetAttribute(ATTR.BaseThickness, 4)
			stroke.Parent = label
			label.Parent = parent
			UiScale.FitLine(label, 1)
			t.expect(label:GetAttribute(ATTR.BaseSize)).toBe(base)
			local k = UiScale.fitLine(base, parent.AbsoluteSize.Y)
			local big = label:FindFirstChild("BigText")
			if k == nil then
				-- this Studio does not size detached frames: the label fits and keeps its authored size
				t.expect(big).toBeNil()
				t.expect(label.TextScaled).toBe(true)
				t.expect(stroke.Thickness).toBeCloseTo(4, 1e-6)
			else
				t.expect(big ~= nil and big:IsA("UIScale")).toBe(true)
				t.expect((big :: UIScale).Scale).toBeCloseTo(k, 1e-6)
				t.expect(label.TextScaled).toBe(false)
				t.expect(label.TextSize).toBe(100)
				t.expect(label.Size.Y.Scale).toBeCloseTo(base.Y.Scale / k, 1e-6)
				t.expect(stroke.Thickness).toBeCloseTo(4 / k, 1e-5) -- the BigText scale enlarges the outline too
			end
			parent.Size = UDim2.fromOffset(500, 400)
			UiScale.FitLine(label, 1)
			if UiScale.fitLine(base, parent.AbsoluteSize.Y) == nil then
				t.expect(label:FindFirstChild("BigText")).toBeNil()
				t.expect(label.Size).toBe(base)
				t.expect(label.TextScaled).toBe(true)
				t.expect(stroke.Thickness).toBeCloseTo(4, 1e-6)
			end
			parent:Destroy()
		end)
	end)

	t.describe("instances", function()
		t.it("applies strokes, shadows and authored text constraints on detached instances", function()
			local root = Instance.new("Frame")
			local stroke = Instance.new("UIStroke")
			stroke:SetAttribute(ATTR.BaseThickness, 3)
			stroke.Parent = root
			local plain = Instance.new("UIStroke") -- no BaseThickness: untouched
			plain.Thickness = 7
			plain.Parent = root
			local constraint = Instance.new("UITextSizeConstraint")
			constraint:SetAttribute(ATTR.BaseMaxTextSize, 60)
			constraint:SetAttribute(ATTR.BaseMinTextSize, 10)
			constraint.Parent = root
			local ok, shadow = pcall(function(): Instance
				return Instance.new("UIShadow" :: any)
			end)
			if ok then
				shadow:SetAttribute(ATTR.BaseBlur, 6)
				shadow:SetAttribute(ATTR.BaseOffset, Vector2.new(0, 4))
				shadow:SetAttribute(ATTR.BaseSpread, 5)
				shadow.Parent = root
			end
			UiScale.ApplyAll(root, 0.5)
			t.expect(stroke.Thickness).toBeCloseTo(1.5, 1e-9)
			t.expect(plain.Thickness).toBe(7)
			t.expect(constraint.MaxTextSize).toBe(30)
			t.expect(constraint.MinTextSize).toBe(5)
			if ok then
				local s = shadow :: any
				t.expect(s.BlurRadius).toBe(UDim.new(0, 3))
				t.expect(s.Offset).toBe(UDim2.fromOffset(0, 2))
				t.expect(s.Spread).toBe(UDim2.fromOffset(3, 3)) -- 2.5 rounds up
			end
			root:Destroy()
		end)

		t.it("keeps a Shadow text copy equal to its Text label once attached", function()
			local gui = Instance.new("ScreenGui")
			local block = Instance.new("Frame")
			block.Parent = gui
			local text = Instance.new("TextLabel")
			text.Name = "Text"
			text.Text = "Owned"
			text.Parent = block
			local copy = Instance.new("TextLabel")
			copy.Name = "Shadow"
			copy.Text = "stale"
			copy.Parent = block
			local attachment = UiScale.Attach(gui)
			t.expect(copy.Text).toBe("Owned")
			text.Text = "For sale"
			task.wait() -- property signals may be deferred (Workspace.SignalBehavior)
			t.expect(copy.Text).toBe("For sale")
			attachment:Destroy()
			text.Text = "Premium"
			task.wait()
			t.expect(copy.Text).toBe("For sale") -- detached on Destroy
			gui:Destroy()
		end)

		t.it("refuses a non-ScreenGui", function()
			t.expect(function()
				UiScale.Attach(Instance.new("Frame") :: any)
			end).toThrow("must be a LayerCollector")
		end)
	end)

	local lobby = authoredScreen(Keys.UiScreens.LobbyScreen)
	local shop = authoredScreen(Keys.UiScreens.WeaponShopScreen)
	if lobby == nil or shop == nil then
		t.skip("authored screens (needs StarterGui.UI in Edit mode)", function() end)
		return
	end

	t.describe("authored screens at three resolutions (detached clones)", function()
		for _, template in { lobby :: ScreenGui, shop :: ScreenGui } do
			for _, viewport in { VIEWPORTS[2], VIEWPORTS[3], VIEWPORTS[5] } do
				t.it(string.format("%s at %s", template.Name, viewport.Name), function()
					local clone = template:Clone()
					local w = clone:GetAttribute(ATTR.DesignWidth)
					local h = clone:GetAttribute(ATTR.DesignHeight)
					local designWidth: number? = if type(w) == "number" then w else nil
					local designHeight: number? = if type(h) == "number" then h else nil
					local factor = UiScale.factor(viewport.Size, designWidth, designHeight)
					t.expect(factor).toBeCloseTo(viewport.Factor, 1e-9)
					UiScale.ApplyAll(clone, factor)
					local strokes, shadows = 0, 0
					for _, item in clone:GetDescendants() do
						if item:IsA("UIStroke") then
							local base = item:GetAttribute(ATTR.BaseThickness)
							if type(base) == "number" then
								strokes += 1
								t.expect(item.Thickness).toBeCloseTo(UiScale.strokeThickness(base, factor), 1e-6)
							end
						elseif item.ClassName == "UIShadow" then
							local blur = item:GetAttribute(ATTR.BaseBlur)
							if type(blur) == "number" then
								shadows += 1
								t.expect((item :: any).BlurRadius.Offset).toBe(UiScale.pixels(blur, factor))
							end
						end
					end
					t.expect(strokes).toBeGreaterThan(0)
					-- (2026-11-05, Shop build) the Final shop (Version "ShopFinal") bakes its shadows into its pictures: no UIShadow
					if template == shop and shop:GetAttribute("Version") ~= "ShopFinal" then
						t.expect(shadows).toBeGreaterThan(0)
					end
					clone:Destroy()
				end)
			end
		end
	end)
end
