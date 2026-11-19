--!strict
-- UIKit/BigText (Chat 30): the client port of the designer's JudgingScreen.BigText module lays out the
-- same glyphs as the original (a detached clone of the authored module, required read-only) for the
-- same containers and texts, and Bind replaces the BigTextBinder LocalScript.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local BigText = require(StarterPlayer.StarterPlayerScripts.Client.UI.BigText)

local ATTR = Keys.UiAttributes

type Layout = { [string]: { Image: string, Position: UDim2, Size: UDim2, Color: Color3, Transparency: number } }

local function container(dw: number, dh: number, align: string?, designSize: number?): Frame
	local frame = Instance.new("Frame")
	frame:SetAttribute(ATTR.BigText, true)
	frame:SetAttribute(ATTR.DW, dw)
	frame:SetAttribute(ATTR.DH, dh)
	if align ~= nil then
		frame:SetAttribute(ATTR.Align, align)
	end
	if designSize ~= nil then
		frame:SetAttribute(ATTR.DesignSize, designSize)
	end
	frame:SetAttribute(ATTR.FillColor, Color3.fromRGB(178, 240, 44))
	frame:SetAttribute(ATTR.LineColor, Color3.fromRGB(20, 10, 30))
	return frame
end

local function layout(frame: Instance): Layout
	local result: Layout = {}
	for _, layerName in { "Outline", "Fill" } do
		local layer = frame:FindFirstChild(layerName)
		if layer ~= nil then
			-- the layer itself (its ZIndex compared through the Transparency slot)
			local z = (layer :: any).ZIndex
			result[layerName] = { Image = "", Position = UDim2.new(), Size = UDim2.new(), Color = Color3.new(), Transparency = z }
			for _, glyph in layer:GetChildren() do
				if glyph:IsA("ImageLabel") then
					result[layerName .. "/" .. glyph.Name] = {
						Image = glyph.Image,
						Position = glyph.Position,
						Size = glyph.Size,
						Color = glyph.ImageColor3,
						Transparency = glyph.ImageTransparency,
					}
				end
			end
		end
	end
	return result
end

local function originalModule(): any?
	local folder = StarterGui:FindFirstChild(Keys.Instances.StarterUi)
	local judging = if folder ~= nil then folder:FindFirstChild(Keys.UiScreens.JudgingScreen) else nil
	local module = if judging ~= nil then judging:FindFirstChild("BigText") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	-- A detached clone: requiring it never touches (or caches) the authored module.
	return (require :: any)(module:Clone())
end

type Case = { Text: string, W: number, H: number, Align: string?, Size: number? }

local CASES: { Case } = {
	{ Text = "71.4%", W = 520, H = 190, Align = nil, Size = nil },
	{ Text = "??.?%", W = 520, H = 190, Align = "Left", Size = nil },
	{ Text = "100%", W = 300, H = 120, Align = "Right", Size = 120 },
	{ Text = "0", W = 90, H = 140, Align = nil, Size = 200 }, -- shrinks to fit
	{ Text = "12.345", W = 640, H = 200, Align = "Center", Size = 150 },
	{ Text = "a1b2", W = 400, H = 182, Align = nil, Size = nil }, -- unsupported characters are skipped
	{ Text = "", W = 400, H = 182, Align = nil, Size = nil },
}

return function(t: TestKit.Context)
	t.it("has the 13 glyphs (0-9 . % ?) with fill and line images", function()
		local count = 0
		for ch, glyph in BigText.Glyphs do
			count += 1
			t.expect(#ch).toBe(1)
			t.expect(string.match(glyph.fill, "^rbxassetid://%d+$")).never.toBeNil()
			t.expect(string.match(glyph.line, "^rbxassetid://%d+$")).never.toBeNil()
		end
		t.expect(count).toBe(13)
	end)

	t.it("reuses glyph images and drops the extra ones when the text shrinks", function()
		local frame = container(520, 190)
		BigText.Set(frame, "88.8%")
		local fill = frame:FindFirstChild("Fill") :: Instance
		local first = fill:FindFirstChild("Glyph1")
		t.expect(#fill:GetChildren()).toBe(5)
		BigText.Set(frame, "7")
		t.expect(#fill:GetChildren()).toBe(1)
		t.expect(fill:FindFirstChild("Glyph1")).toBe(first)
		t.expect(frame:GetAttribute(ATTR.Text)).toBe("7")
		frame:Destroy()
	end)

	t.it("recolours and fades without rebuilding, and tolerates a container that was never set", function()
		local frame = container(520, 190)
		BigText.SetColors(frame, Color3.new(1, 0, 0), nil) -- no layers yet: no error
		BigText.SetTransparency(frame, 0.5)
		BigText.Set(frame, "42")
		BigText.SetColors(frame, Color3.new(0, 0, 1), Color3.new(1, 1, 0))
		BigText.SetTransparency(frame, 0.25)
		local data = layout(frame)
		t.expect(data["Fill/Glyph1"].Color).toBe(Color3.new(0, 0, 1))
		t.expect(data["Outline/Glyph2"].Color).toBe(Color3.new(1, 1, 0))
		t.expect(data["Fill/Glyph2"].Transparency).toBe(0.25)
		frame:Destroy()
	end)

	t.it("Bind re-lays out a container when its Text attribute changes (replaces BigTextBinder)", function()
		local root = Instance.new("Folder")
		local frame = container(520, 190)
		frame.Parent = root
		local unbind = BigText.Bind(root)
		frame:SetAttribute(ATTR.Text, "55%")
		task.wait() -- attribute signals may be deferred
		local fill = frame:FindFirstChild("Fill")
		t.expect(fill).never.toBeNil()
		t.expect(#(fill :: Instance):GetChildren()).toBe(3)
		local late = container(300, 120)
		late.Parent = root
		late:SetAttribute(ATTR.Text, "9")
		task.wait()
		t.expect(late:FindFirstChild("Fill")).never.toBeNil()
		unbind()
		frame:SetAttribute(ATTR.Text, "1")
		task.wait()
		t.expect(#(fill :: Instance):GetChildren()).toBe(3) -- unbound: unchanged
		root:Destroy()
	end)

	local Original = originalModule()
	if Original == nil then
		t.skip("parity with the authored module (needs StarterGui.UI.JudgingScreen.BigText in Edit mode)", function() end)
		return
	end

	t.it("lays out exactly like the designer's module for every case", function()
		for _, case in CASES do
			local mine = container(case.W, case.H, case.Align, case.Size)
			local theirs = container(case.W, case.H, case.Align, case.Size)
			BigText.Set(mine, case.Text)
			Original.Set(theirs, case.Text)
			local a, b = layout(mine), layout(theirs)
			for key, value in b do
				local other = a[key]
				if other == nil then
					t.fail(string.format("%q: missing %s", case.Text, key))
					continue
				end
				t.expect(other.Image).toBe(value.Image)
				t.expect(other.Color).toBe(value.Color)
				t.expect(other.Transparency).toBe(value.Transparency)
				t.expect(other.Position.X.Scale).toBeCloseTo(value.Position.X.Scale, 1e-9)
				t.expect(other.Position.Y.Scale).toBeCloseTo(value.Position.Y.Scale, 1e-9)
				t.expect(other.Size.X.Scale).toBeCloseTo(value.Size.X.Scale, 1e-9)
				t.expect(other.Size.Y.Scale).toBeCloseTo(value.Size.Y.Scale, 1e-9)
			end
			for key in a do
				if b[key] == nil then
					t.fail(string.format("%q: extra %s", case.Text, key))
				end
			end
			t.expect(mine:GetAttribute(ATTR.Text)).toBe(theirs:GetAttribute(ATTR.Text))
			mine:Destroy()
			theirs:Destroy()
		end
	end)

	t.it("has the designer's glyph metrics and images", function()
		local glyphs = Original.Glyphs :: { [string]: any }
		for ch, glyph in glyphs do
			local mine = BigText.Glyphs[ch]
			t.expect(mine).never.toBeNil()
			if mine ~= nil then
				for _, key in { "adv", "ox", "oy", "w", "h", "fill", "line" } do
					t.expect((mine :: any)[key]).toBe(glyph[key])
				end
			end
		end
	end)

	t.it("recolours and fades like the designer's module", function()
		local mine = container(520, 190)
		local theirs = container(520, 190)
		BigText.Set(mine, "3.5%")
		Original.Set(theirs, "3.5%")
		BigText.SetColors(mine, Color3.new(0.2, 0.4, 0.6), Color3.new(0.9, 0.1, 0.1))
		Original.SetColors(theirs, Color3.new(0.2, 0.4, 0.6), Color3.new(0.9, 0.1, 0.1))
		BigText.SetTransparency(mine, 0.3)
		Original.SetTransparency(theirs, 0.3)
		local a, b = layout(mine), layout(theirs)
		for key, value in b do
			t.expect(a[key].Color).toBe(value.Color)
			t.expect(a[key].Transparency).toBe(value.Transparency)
		end
		t.expect(mine:GetAttribute(ATTR.FillColor)).toBe(theirs:GetAttribute(ATTR.FillColor))
		t.expect(mine:GetAttribute(ATTR.LineColor)).toBe(theirs:GetAttribute(ATTR.LineColor))
		mine:Destroy()
		theirs:Destroy()
	end)
end
