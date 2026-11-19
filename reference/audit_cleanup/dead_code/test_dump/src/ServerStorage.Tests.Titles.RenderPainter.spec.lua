--!strict
-- Titles render core, painter (titles build, helper B1, 2026-10-12; CONTRACT §3 "Painter"): immediate mode over
-- fixed pools — no growth across steps, leftovers hidden, missing textures fall back to a soft dot, Lite = no-op.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local TitlePainter = require(StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitlePainter)

local WHITE = Color3.new(1, 1, 1)
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

local function draw(P: TitlePainter.Painter, images: number)
	for i = 1, images do
		P:Image("SoftDot", i * 3, 0, 8, 8, 0, WHITE, 1, 5)
	end
	for i = 1, 5 do
		P:Circle(i, i, 2, WHITE, 0.5, 6)
	end
	P:Line(0, 0, 10, 4, 2, WHITE, 1, 12, 1, WHITE, 0.4)
	P:Poly({ Vector2.new(0, 0), Vector2.new(5, 5), Vector2.new(10, 0) }, 1.5, WHITE, 1, 12)
	P:Ring(0, 0, 10, 2, WHITE, 1, 3)
	P:Rect(0, 0, 4, 4, 0.3, WHITE, 1, 14, 1)
	P:Label("DEV", 0, 0, 12, FONT, WHITE, 1, 16, { Width = 1, Color = WHITE })
end

local function visibleCount(root: Instance): number
	local n = 0
	for _, child in root:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			n += 1
		end
	end
	return n
end

return function(t: TestKit.Context)
	local root: Frame
	local P: TitlePainter.Painter

	t.beforeEach(function()
		TitlePainter.SetTextures({ SoftDot = "rbxassetid://1", Star4 = "" })
		root = Instance.new("Frame")
		P = TitlePainter.new(root)
	end)

	t.afterEach(function()
		P:Destroy()
		root:Destroy()
		TitlePainter.SetTextures(nil)
	end)

	t.it("reuses its pools: the same draw calls create nothing new", function()
		P:Begin(true)
		draw(P, 10)
		P:End()
		local created = #root:GetDescendants()
		local firstVisible = visibleCount(root)
		t.expect(firstVisible).toBe(10 + 5 + 1 + 2 + 1 + 1 + 1)
		for _ = 1, 5 do
			P:Begin(true)
			draw(P, 10)
			P:End()
		end
		t.expect(#root:GetDescendants()).toBe(created)
		t.expect(visibleCount(root)).toBe(firstVisible)
	end)

	t.it("hides the objects a step didn't use, and shows them again later without growing", function()
		P:Begin(true)
		draw(P, 10)
		P:End()
		local created = #root:GetDescendants()
		P:Begin(true)
		draw(P, 3)
		P:End()
		t.expect(visibleCount(root)).toBe(3 + 5 + 1 + 2 + 1 + 1 + 1)
		t.expect(#root:GetDescendants()).toBe(created)
		P:Begin(true)
		P:End()
		t.expect(visibleCount(root)).toBe(0)
		P:Begin(true)
		draw(P, 10)
		P:End()
		t.expect(#root:GetDescendants()).toBe(created)
		t.expect(P:Stats().Used).toBe(10 + 5 + 1 + 2 + 1 + 1 + 1)
	end)

	t.it("draws nothing when disabled (Lite) and hides what was shown", function()
		P:Begin(true)
		draw(P, 4)
		P:End()
		P:Begin(false)
		draw(P, 4)
		P:End()
		t.expect(visibleCount(root)).toBe(0)
		t.expect(P:Stats().Used).toBe(0)
	end)

	t.it("falls back to a soft dot for a missing or empty texture key", function()
		P:Begin(true)
		P:Image("Star4", 0, 0, 10, 10, 0, WHITE, 1, 5)
		P:Image("NoSuchKey", 0, 0, 10, 10, 0, WHITE, 1, 5)
		P:End()
		local images, soft = 0, 0
		for _, child in root:GetChildren() do
			if child:IsA("ImageLabel") then
				images += 1
			elseif child.Name == "FxSoft" and (child :: GuiObject).Visible then
				soft += 1
			end
		end
		t.expect(images).toBe(0)
		t.expect(soft).toBe(2)
	end)

	t.it("applies the transform stack and maps z to ZIndex", function()
		P:Begin(true)
		P:Push(10, 0, 2, 2, 0, 0.5)
		P:Circle(0, 0, 5, WHITE, 1, 12.5)
		P:Pop()
		P:End()
		local disc: Frame? = nil
		for _, child in root:GetChildren() do
			if child:IsA("Frame") and child.Visible then
				disc = child
			end
		end
		t.expect(disc).never.toBeNil()
		local d = disc :: Frame
		t.expect(d.Size.X.Scale * TitlePainter.UNIT).toBeCloseTo(20, 1e-4)
		t.expect((d.Position.X.Scale - 0.5) * TitlePainter.UNIT).toBeCloseTo(10, 1e-4)
		t.expect(d.BackgroundTransparency).toBeCloseTo(0.5, 1e-4)
		t.expect(d.ZIndex).toBe(125)
	end)

	t.it("caps every pool", function()
		P:Begin(true)
		for i = 1, TitlePainter.MAX_PER_POOL + 5 do
			P:Circle(i, 0, 1, WHITE, 1, 5)
		end
		P:End()
		t.expect(P:Stats().Created).toBe(TitlePainter.MAX_PER_POOL)
		t.expect(P.Dropped).toBe(5)
	end)
end
