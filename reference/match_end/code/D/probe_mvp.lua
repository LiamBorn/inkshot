-- Match end build, helper D (2026-10-09): measured layout check of MVPWinnerScreen at 11 screen sizes (Studio Edit
-- mode, no capture): a copy of the draft's Screen in an off-viewport box of a non-Archivable gui under StarterGui
-- (removed at the end). Per size: the banner on screen, the drawn text height (TextBounds) of a typical name, a
-- 20-character name and "Score: 12,450" against their box height (labels over 100 px use UiScale's BigText route,
-- shown as "big"), and the gap between the banner's left edge and the MVP's head (MatchEndConfig.Mvp.Area centre).
local src = game.StarterGui.UI.Drafts.MVPWinnerScreen
local SIZES = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
	{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
	{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
	{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local Config = loader:Require(game.ReplicatedStorage.Shared.Config.MatchEndConfig)
local area = Config.Mvp.Area
local centre = (area.X0 + area.X1) / 2
local gui = Instance.new("ScreenGui")
gui.Name = "ProbeD_Mvp"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.Parent = game.StarterGui
local out = { string.format("Mvp.Area centre %.2f W (head zone %.2f..%.2f W)", centre, centre - 0.06, centre + 0.06) }
local ok, err = pcall(function()
	for _, s in SIZES do
		local name, W, H = s[1], s[2], s[3]
		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(W, H)
		box.Position = UDim2.fromOffset(6000, 0)
		box.BackgroundTransparency = 1
		box.Parent = gui
		local screen = src.Screen:Clone()
		screen.Parent = box
		task.wait()
		local origin = box.AbsolutePosition
		local mvp = screen.MVP
		local art = mvp.Splash.Art
		local p, z = art.AbsolutePosition - origin, art.AbsoluteSize
		local off = p.X < -0.5 or p.Y < -0.5 or p.X + z.X > W + 0.5 or p.Y + z.Y > H + 0.5
		-- the opaque picture starts 5 % in (R1.png bbox 51..975 of 1024)
		local bannerLeft = (p.X + 0.05 * z.X) / W
		local title, score = mvp.Title.Text, mvp.Score.Text
		local function drawn(label: TextLabel, words: string): string
			label.Text = words
			task.wait()
			local h = label.AbsoluteSize.Y
			if h > 100 then
				return string.format("big(%.0f)", h)
			end
			return string.format("%.0f%%", 100 * label.TextBounds.Y / h)
		end
		table.insert(out, string.format("%-15s %4dx%-4d banner %s, left %.3f W (head gap %.3f W) | title %.0f px: NightCode %s, SniperKing26 %s, 20 chars %s | score %.0f px: 12,450 %s",
			name, W, H, off and "OFF-SCREEN" or "on screen", bannerLeft, bannerLeft - (centre + 0.06),
			title.AbsoluteSize.Y, drawn(title, "MVP: NightCode"), drawn(title, "MVP: SniperKing26"), drawn(title, "MVP: ABCDEFGHIJKLMNOPQRST"),
			score.AbsoluteSize.Y, drawn(score, "Score: 12,450")))
		box:Destroy()
	end
end)
gui:Destroy()
return if ok then table.concat(out, "\n") else "probe failed: " .. tostring(err)
