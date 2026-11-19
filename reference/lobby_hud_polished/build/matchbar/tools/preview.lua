-- preview.lua (lhp-matchbar, 2026-11-02): Edit-mode preview of the Matching Bar. A non-Archivable clone of
-- Drafts.MatchmakingScreen_V2 in StarterGui (DisplayOrder 1000, drawn at the viewport size), bound through the real
-- MatchmakingController.Banner (FreshRequire), frozen at a state (nothing steps it between calls). Returns a function:
--   preview(state, opts) -> string     state: "search" | "hover" | "cancel" | "found" | "teleport" | "dock" | "land" |
--                                      "close"; opts { At = seconds into the state, Device = "Phone"|"TV"|..., Mode }
local StarterGui = game:GetService("StarterGui")
local ServerStorage = game:GetService("ServerStorage")
local NAME = "_lhp_mb_preview"
local GREY = Color3.fromRGB(140, 143, 156)
local LIME = Color3.fromRGB(178, 240, 44)
local RED = Color3.fromRGB(255, 80, 64)

return function(state: string, opts: { [string]: any }?): string
	local o = opts or {}
	local old = StarterGui:FindFirstChild(NAME)
	if old then
		old:Destroy()
	end
	if state == "close" then
		return "preview closed"
	end
	local Fresh = loadstring(ServerStorage.DevTools.FreshRequire.Source)().new()
	local Banner = Fresh:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.Banner)
	local gui = StarterGui.UI.Drafts.MatchmakingScreen_V2:Clone()
	gui.Name = NAME
	gui.Archivable = false
	gui.DisplayOrder = 1000
	gui.Enabled = true
	local scaler = gui:FindFirstChild("Scaler")
	if scaler then
		scaler:Destroy()
	end
	gui:SetAttribute("AvatarUserId", o.Avatar or 156)
	if o.Device then
		gui:SetAttribute("ForceDevice", o.Device)
	end
	gui.Parent = StarterGui
	task.wait()
	local b = Banner.bind(gui, {})
	local function step(seconds: number)
		for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
			b:Step(1 / 60)
		end
	end
	local mode = o.Mode or "1V1"
	b:Land(mode, "MATCHMAKING...", GREY, 45)
	if state == "land" then
		step(o.At or 0.3)
	else
		step(1.4)
		b:SetTimer(46, false)
		step(0.6)
	end
	if state == "hover" then
		b:Hover(true)
		step(o.At or 0.3)
	elseif state == "cancel" then
		b:SetStatus("CANCELLED", RED)
		b:Cancel()
		step(o.At or 0.12)
	elseif state == "found" or state == "teleport" then
		b:SetStatus("MATCH FOUND!", LIME)
		b:SetTimer(46, true)
		b:Found()
		step(o.At or 0.4)
		if state == "teleport" then
			step(0.8)
			b:SetStatus("TELEPORTING...", LIME)
			b:HideCancel()
			step(0.5)
		end
	elseif state == "dock" then
		b:SetDock(true)
		step(o.At or 0.5)
	end
	-- preload the pictures (avatar included)
	local images = {}
	for _, d in gui:GetDescendants() do
		if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
			table.insert(images, d)
		end
	end
	local done = false
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(images)
		end)
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < 8 do
		task.wait(0.1)
	end
	local s = b:Inspect()
	return string.format("%s: gui %s device %s top %.1f scale %.3f | %s · %s · %s | cancel %s check %s rings %d drops %d", state, tostring(gui.AbsoluteSize), tostring(s.Device), s.Top or -1, s.Scale, tostring(s.ModeText), tostring(s.StatusText), tostring(s.Timer), tostring(s.CancelShown), tostring(s.Check), s.Rings, s.Drops)
end
