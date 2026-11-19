--!nocheck
--[[
	preview.lua — a temporary Edit-mode look at the HUD redesign draft (or the live screen) for screen_capture.
	Makes StarterGui.HudRedesignPreview: a non-Archivable, script-free copy of the screen, Enabled, DisplayOrder 100,
	with the parts the PC runtime hides hidden (Loadout, Controls.EmoteKey / SlideKey, Crosshair.Points / InkTank)
	and, on the draft, LimePlayer4's YouRing + YouRingEdge and Overlays.LowHealthEdge shown. Images are preloaded.
	Destroy it right after the capture: other sessions share this viewport.

		local preview = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/preview.lua"))()
		preview({ Source = "draft" })   -- or "live"
		-- screen_capture ...
		preview({ Destroy = true })
]]

local ContentProvider = game:GetService("ContentProvider")
local StarterGui = game:GetService("StarterGui")

local NAME = "HudRedesignPreview"
local PC_HIDDEN = {
	"Screen.Loadout",
	"Screen.Controls.EmoteKey",
	"Screen.Controls.SlideKey",
	"Screen.Crosshair.Points",
	"Screen.Crosshair.InkTank",
}

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

return function(options: { Source: string?, Destroy: boolean?, LowHealth: boolean? }?)
	local opts = options or {}
	local old = StarterGui:FindFirstChild(NAME)
	if old ~= nil then
		old:Destroy()
	end
	if opts.Destroy then
		return "preview destroyed"
	end
	local ui = StarterGui:FindFirstChild("UI") :: Instance
	local source = if opts.Source == "live"
		then ui:FindFirstChild("GameplayHUDScreen")
		else (ui:FindFirstChild("Drafts") :: Instance):FindFirstChild("GameplayHUDScreen_Redesign")
	assert(source ~= nil, "no source screen")
	local gui = source:Clone() :: ScreenGui
	gui.Name = NAME
	gui.Archivable = false
	gui.Enabled = true
	gui.DisplayOrder = 100
	for _, d in gui:GetDescendants() do
		if d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	for _, path in PC_HIDDEN do
		local part = find(gui, path)
		if part ~= nil and part:IsA("GuiObject") then
			part.Visible = false
		end
	end
	if opts.Source ~= "live" then
		for _, path in { "Screen.Top.Roster.LimePlayer4.YouRing", "Screen.Top.Roster.LimePlayer4.YouRingEdge" } do
			local part = find(gui, path)
			if part ~= nil then
				(part :: GuiObject).Visible = true
			end
		end
		local edge = find(gui, "Overlays.LowHealthEdge")
		if edge ~= nil and opts.LowHealth ~= false then
			(edge :: GuiObject).Visible = true
		end
	end
	gui.Parent = StarterGui
	local started = os.clock()
	ContentProvider:PreloadAsync({ gui })
	return string.format("preview of %s shown (preload %.2f s)", opts.Source or "draft", os.clock() - started)
end
