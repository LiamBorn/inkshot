--!strict
-- Loading/LoadingAssets (2026-10-10, reference/loading_screen/PLAN.md §3.1, §6): the template ReplicatedFirst.LoadingGui
-- that LoadingScreen drives by name: the part contract, every picture set (no id 0), the droplets' rects inside the
-- Drops sheet, all anchors 0.5, the ScreenGui's settings (off in the template, above every ScreenPolicy layer, full
-- bleed), and the module's StudioMode attribute.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ScreenPolicy = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenPolicy)

local template = ReplicatedFirst:FindFirstChild("LoadingGui")

local DROP_SHEET = Vector2.new(488, 62) -- (2026-11-06 new logo) reference/logo_v3/art/v3/V1_Drops.png; was 432 x 70
local INKSHOT_SHEET = Vector2.new(1024, 128) -- art/InkShot.png

local PARTS = {
	"Fader",
	"Fader.Backdrop",
	"Fader.Backdrop.InkLeft",
	"Fader.Backdrop.InkRight",
	"Fader.Backdrop.Vignette",
	"Fader.Board",
	"Fader.Board.Logo",
	"Fader.Board.Logo.Zoom",
	"Fader.Board.Logo.Glow",
	"Fader.Board.Logo.Chevrons",
	"Fader.Board.Logo.Ink.Punch",
	"Fader.Board.Logo.Ink.Art",
	"Fader.Board.Logo.Ink.Shine",
	"Fader.Board.Logo.Ink.Flash",
	"Fader.Board.Logo.Shot.Punch",
	"Fader.Board.Logo.Shot.Art",
	"Fader.Board.Logo.Shot.Shine",
	"Fader.Board.Logo.Shot.Flash",
	"Fader.Board.Logo.Reticle",
	"Fader.Board.Logo.OFlash",
	"Fader.Board.Logo.InkShot.Trail",
	"Fader.Board.Logo.InkShot.Head",
	"Fader.Board.Rules",
	"Fader.Board.Tip",
	"Fader.Board.Status",
	"Fader.Board.Bar",
	"Fader.Board.Bar.Fill",
	"Fader.Board.Bar.Fill.Gloss",
	"Fader.Board.Bar.Head",
}

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

return function(t: TestKit.Context)
	if template == nil or not template:IsA("ScreenGui") then
		t.skip("no ReplicatedFirst.LoadingGui in this place", function() end)
		return
	end
	local gui = template :: ScreenGui

	t.describe("the template ReplicatedFirst.LoadingGui", function()
		t.it("has every part LoadingScreen finds by name", function()
			local missing = {}
			for _, path in PARTS do
				if find(gui, path) == nil then
					table.insert(missing, path)
				end
			end
			for i = 1, 9 do
				if find(gui, "Fader.Board.Logo.Drops.Drop" .. i) == nil then
					table.insert(missing, "Drop" .. i)
				end
			end
			for i = 1, 8 do
				if find(gui, "Fader.Board.Logo.InkShot.Drop" .. i) == nil then
					table.insert(missing, "InkShot.Drop" .. i)
				end
			end
			for i = 1, 14 do
				if find(gui, "Fader.Board.Logo.Sparkles.Sparkle" .. i) == nil then
					table.insert(missing, "Sparkle" .. i)
				end
			end
			t.expect(missing).toEqual({})
		end)

		t.it("sets every picture (no empty id, no id 0)", function()
			local bad = {}
			for _, object in gui:GetDescendants() do
				if object:IsA("ImageLabel") then
					local id = object.Image
					if id == "" or string.match(id, "^rbxassetid://0*$") ~= nil or string.match(id, "^rbxassetid://%d+$") == nil then
						table.insert(bad, object:GetFullName())
					end
				end
			end
			t.expect(bad).toEqual({})
		end)

		t.it("keeps each droplet's rect inside the Drops sheet, and the shot's rects inside the InkShot picture", function()
			local drops = find(gui, "Fader.Board.Logo.Drops") :: Instance
			for _, d in drops:GetChildren() do
				if d:IsA("ImageLabel") then
					local o, s = d.ImageRectOffset, d.ImageRectSize
					t.expect(s.X > 0 and s.Y > 0).toBe(true)
					t.expect(o.X + s.X <= DROP_SHEET.X and o.Y + s.Y <= DROP_SHEET.Y and o.X >= 0 and o.Y >= 0).toBe(true)
				end
			end
			for _, name in { "Trail", "Head" } do
				local part = find(gui, "Fader.Board.Logo.InkShot." .. name) :: ImageLabel
				local o, s = part.ImageRectOffset, part.ImageRectSize
				t.expect(o.X + s.X <= INKSHOT_SHEET.X and o.Y + s.Y <= INKSHOT_SHEET.Y).toBe(true)
			end
		end)

		t.it("anchors every GuiObject at 0.5, 0.5", function()
			local off = {}
			for _, object in gui:GetDescendants() do
				if object:IsA("GuiObject") and object.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, object:GetFullName())
				end
			end
			t.expect(off).toEqual({})
		end)

		t.it("is off in the template, survives respawns, draws full bleed above every ScreenPolicy layer", function()
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.None)
			local top = 0
			for _, layer in ScreenPolicy.Layers do
				top = math.max(top, layer.DisplayOrder)
			end
			t.expect(gui.DisplayOrder).toBeGreaterThan(top + 20)
			t.expect((find(gui, "Fader") :: GuiObject).Active).toBe(true) -- clicks never reach the lobby under it
		end)

		t.it("has the logo's pivot and the crosshair O's centre for the zoom and the shot", function()
			local logo = find(gui, "Fader.Board.Logo") :: Instance
			-- (2026-11-06 new logo) reference/logo_v3 tools/make_swap.py: the baseline and the O in the 960 x 384 logo box
			-- (the old logo had 0.82 and 1501 / 1983)
			t.expect(logo:GetAttribute("Pivot")).toBeCloseTo(0.81497, 1e-4)
			local o = logo:GetAttribute("OCentre")
			t.expect(typeof(o)).toBe("Vector2")
			t.expect((o :: Vector2).X).toBeCloseTo(0.75812, 1e-3)
			t.expect((o :: Vector2).Y).toBeCloseTo(0.55335, 1e-3)
		end)

		t.it("ships a LoadingScreen module and a LoadingBoot LocalScript beside it", function()
			local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
			local boot = ReplicatedFirst:FindFirstChild("LoadingBoot")
			t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
			t.expect(boot ~= nil and boot:IsA("LocalScript")).toBe(true)
			local mode = if module ~= nil then module:GetAttribute("StudioMode") else nil
			t.expect(mode == nil or mode == "Short" or mode == "Full" or mode == "Off").toBe(true)
		end)
	end)
end
