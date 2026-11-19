--!nocheck
-- preview_states.lua (mm-banner): an Edit-mode sheet of the banner's states for screen_capture. Seven non-Archivable
-- clones of StarterGui.UI.MatchmakingScreen directly in StarterGui (MMBannerPreview1..7), each bound by the real Banner
-- binder (FreshRequire) and stepped to one moment; their Screen frames are moved down so the banners stack. Remove them
-- with preview_close (below) right after the capture: for _, g in StarterGui:GetChildren() do if g.Name:match("^MMBannerPreview") then g:Destroy() end end
local StarterGui = game:GetService("StarterGui")
local DevTools = game:GetService("ServerStorage").DevTools
local F = loadstring(DevTools.FreshRequire.Source)().new()
local Banner = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.Banner)
for _, g in StarterGui:GetChildren() do
	if string.match(g.Name, "^MMBannerPreview") then
		g:Destroy()
	end
end
local GREY = Color3.fromRGB(140, 143, 156)
local LIME = Color3.fromRGB(178, 240, 44)
local RED = Color3.fromRGB(255, 80, 64)
local function step(b, seconds)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		b:Step(1 / 60)
	end
end
local STATES = {
	{ "B2 searching + ✖ hover (B3)", function(b)
		b:Land("2V2", "MATCHMAKING...", GREY, 12)
		step(b, 1.2)
		b:SetTimer(12, false)
		b:Hover(true)
		step(b, 0.4)
	end },
	{ "B6 adding bots", function(b)
		b:Land("1V1", "MATCHMAKING...", GREY, 19)
		step(b, 1.2)
		b:SetStatus("ADDING BOTS...", GREY)
		b:SetTimer(20, false)
		step(b, 0.7)
	end },
	{ "B7 MATCH FOUND! (+0.18 s)", function(b)
		b:Land("3V3", "MATCHMAKING...", GREY, 31)
		step(b, 1.2)
		b:SetStatus("MATCH FOUND!", LIME)
		b:SetTimer(31, true)
		b:Found()
		step(b, 0.18)
	end },
	{ "B8 TELEPORTING...", function(b)
		b:Land("4V4", "MATCHMAKING...", GREY, 44)
		step(b, 1.2)
		b:SetStatus("MATCH FOUND!", LIME)
		b:SetTimer(44, true)
		b:Found()
		step(b, 1.2)
		b:SetStatus("TELEPORTING...", LIME)
		b:HideCancel()
		step(b, 0.5)
	end },
	{ "B4 CANCELLED (+0.12 s)", function(b)
		b:Land("TDM", "MATCHMAKING...", GREY, 8)
		step(b, 1.2)
		b:SetStatus("CANCELLED", RED)
		b:SetTimer(8, true)
		b:Cancel()
		step(b, 0.12)
	end },
	{ "B9 SOLO · STARTING...", function(b)
		b:Land("SOLO", "STARTING...", GREY, 0)
		step(b, 1.4)
	end },
	{ "refused: LEAVE THE ROUND", function(b)
		b:Land("CTF", "LEAVE THE ROUND", RED, 0)
		b:HideCancel()
		step(b, 1.2)
	end },
}
if _G.MMBannerSheet == "Land" then
	STATES = {}
	for _, at in { 0.04, 0.12, 0.2, 0.36, 0.6, 0.92 } do
		table.insert(STATES, { string.format("B1 land +%.2f s", at), function(b)
			b:Land("2V2", "MATCHMAKING...", GREY, 0)
			step(b, at)
		end })
	end
end
local made = {}
for index, state in STATES do
	local gui = game.StarterGui.UI.MatchmakingScreen:Clone()
	gui.Name = "MMBannerPreview" .. index
	gui.Archivable = false
	gui.Enabled = true
	gui.DisplayOrder = 1000 + index
	local scaler = gui:FindFirstChild("Scaler")
	if scaler then
		scaler:Destroy()
	end
	gui.Parent = StarterGui
	task.wait()
	-- stack the banners (each 128 design px lower) BEFORE binding, so the ink rings / drops follow their own banner
	local screen = gui:FindFirstChild("Screen")
	local k = math.min(gui.AbsoluteSize.X / 1920, gui.AbsoluteSize.Y / 1080)
	screen.Position = UDim2.new(0.5, 0, 0.5, math.floor((index - 1) * 128 * k + 0.5))
	local b = Banner.bind(gui, {})
	state[2](b)
	local label = Instance.new("TextLabel")
	label.Name = "Caption"
	label.Archivable = false
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 8, 0, 0)
	label.Size = UDim2.fromOffset(300, 18)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = state[1]
	label.Parent = screen
	local section = screen:FindFirstChild("Banner")
	label.Position = UDim2.new(0, 8, section.Position.Y.Scale, section.Position.Y.Offset)
	table.insert(made, gui.Name)
end
local images = {}
for _, g in StarterGui:GetChildren() do
	if string.match(g.Name, "^MMBannerPreview") then
		for _, d in g:GetDescendants() do
			if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
				table.insert(images, d)
			end
		end
	end
end
game:GetService("ContentProvider"):PreloadAsync(images)
local first = StarterGui:FindFirstChild("MMBannerPreview1")
return "preview: " .. table.concat(made, ", ") .. " | viewport " .. tostring(first and first.AbsoluteSize) .. " | images " .. #images
