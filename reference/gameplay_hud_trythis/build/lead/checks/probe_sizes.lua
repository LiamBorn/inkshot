-- probe_sizes.lua (lead, 2026-10-19): the Trythis template's sections at 11 screen sizes (iPhone SE .. 4K), laid out
-- in a host frame of each size (Edit draws it; DeviceSafeInsets ignored). Reports parts off screen and the overlaps
-- that matter (new part vs any other section), with the badges placed as GameplayHUDNew.Trythis places them (their
-- design offset from Top, scaled by Top's height).
local src = game.StarterGui.UI.Drafts.GameplayHUDScreen_Trythis
local SIZES = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 }, { "iPad 4:3", 1024, 768 },
	{ "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 }, { "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 },
	{ "21:9", 2560, 1080 }, { "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
local NEW = { "Top", "Leading", "LeadingR", "Minimap", "KeyBar" }
local OTHERS = { "GunSlots", "Abilities", "Player", "KillFeed", "CoinFeed", "Version", "Countdown", "Callout", "SpecialPrompt", "KillBanner", "Crosshair", "ToastSlot" }
local host = Instance.new("ScreenGui")
host.Name = "TrythisProbe_tmp"
host.Archivable = false
host.Enabled = false
host.Parent = game.StarterGui
local out = {}
local ok, err = pcall(function()
	for _, size in SIZES do
		local name, w, h = size[1], size[2], size[3]
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromOffset(w, h)
		frame.BackgroundTransparency = 1
		frame.Parent = host
		local screen = src.Screen:Clone()
		screen.Parent = frame
		host.Enabled = true
		task.wait()
		local function rect(g)
			return { x = g.AbsolutePosition.X - frame.AbsolutePosition.X, y = g.AbsolutePosition.Y - frame.AbsolutePosition.Y, w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y }
		end
		local rects = {}
		for _, part in screen:GetChildren() do
			if part:IsA("GuiObject") then
				rects[part.Name] = rect(part)
			end
		end
		-- the badges where Trythis puts them
		local top = rects.Top
		local k = top.h / 216.3
		for _, badge in { "Leading", "LeadingR" } do
			local g = screen:FindFirstChild(badge)
			local dx = (g.Position.X.Scale - screen.Top.Position.X.Scale) * 1920
			local dy = (g.Position.Y.Scale - screen.Top.Position.Y.Scale) * 1080
			local r = rects[badge]
			local cx, cy = top.x + top.w / 2 + dx * k, top.y + top.h / 2 + dy * k
			rects[badge] = { x = cx - r.w / 2, y = cy - r.h / 2, w = r.w, h = r.h }
		end
		local issues = {}
		for _, n in NEW do
			local r = rects[n]
			if r.x < -0.5 or r.y < -0.5 or r.x + r.w > w + 0.5 or r.y + r.h > h + 0.5 then
				table.insert(issues, string.format("%s off (%.0f,%.0f %.0fx%.0f)", n, r.x, r.y, r.w, r.h))
			end
		end
		local function overlap(a, b)
			local ox = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
			local oy = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
			if ox > 0.5 and oy > 0.5 then
				return ox, oy
			end
			return nil
		end
		for _, n in NEW do
			for _, o in OTHERS do
				if rects[o] ~= nil and screen[o].Visible ~= false then
					local ox, oy = overlap(rects[n], rects[o])
					if ox then
						table.insert(issues, string.format("%s x %s %.0fx%.0f", n, o, ox, oy))
					end
				end
			end
		end
		for i = 1, #NEW do
			for j = i + 1, #NEW do
				local ox, oy = overlap(rects[NEW[i]], rects[NEW[j]])
				if ox then
					table.insert(issues, string.format("%s x %s %.0fx%.0f", NEW[i], NEW[j], ox, oy))
				end
			end
		end
		table.insert(out, string.format("%-15s %4dx%-4d k=%.2f  %s", name, w, h, k, if #issues == 0 then "ok" else table.concat(issues, "; ")))
		host.Enabled = false
		frame:Destroy()
	end
end)
host:Destroy()
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
return table.concat(out, "\n")
