-- wf-layout probe (Edit mode, paste into execute_luau): WeaponsFinalLayout.apply on a NON-ARCHIVABLE copy of the real
-- template (Drafts.WeaponsScreen_Import.Final) at the importer's 11 sizes + the plan's devices, each in its mode(s).
-- Per case: leaves (as the importer's probe) off the screen, NEW overlaps between Board sections vs the 1080p design,
-- and on touch the smallest drawn text (TextBounds.Y = pt there). Then: Desktop puts every part back (on-screen boxes
-- equal the untouched copy's at 1920 x 1080). The copy is destroyed at the end.
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local L = F.new():Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalLayout)
local src = game.StarterGui.UI.Drafts.WeaponsScreen_Import.Final
local old = game.StarterGui:FindFirstChild("WFL_Probe")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name = "WFL_Probe"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.Parent = game.StarterGui
local box = Instance.new("Frame")
box.BackgroundTransparency = 1
box.Position = UDim2.fromOffset(6000, 0)
box.Parent = gui
local final = src:Clone()
final.Parent = box
local board = final.Board

local CASES = {
	{ "iPhone SE", 667, 375, { "Phone", "Desktop" } }, { "iPhone 15 safe", 734, 372, { "Phone", "Desktop" } },
	{ "Android 20:9 (plan phone)", 844, 390, { "Phone", "Desktop", "Console" } }, { "iPad 4:3 (plan tablet)", 1024, 768, { "Tablet", "Desktop" } },
	{ "iPad Air", 1180, 820, { "Tablet", "Desktop" } }, { "Console 720p", 1280, 720, { "Console", "Desktop" } },
	{ "Steam Deck", 1280, 800, { "Console", "Desktop", "Tablet" } }, { "PC 1080p (plan PC / TV)", 1920, 1080, { "Desktop", "Console", "Tablet" } },
	{ "21:9", 2560, 1080, { "Wide", "Console" } }, { "Ultrawide 1440", 3440, 1440, { "Wide", "Console" } },
	{ "4K", 3840, 2160, { "Desktop", "Console" } }, { "plan ultrawide", 2520, 1080, { "Wide" } },
}

local function shown(d)
	local n = d
	while n and n ~= final do
		if n:IsA("GuiObject") and not n.Visible then return false end
		n = n.Parent
	end
	return true
end
local function isLeaf(d)
	if not d:IsA("GuiObject") or not shown(d) then return false end
	if d:IsA("TextLabel") then return d.Text ~= "" end
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then return true end
	for _, c in d:GetChildren() do if c:IsA("GuiObject") then return false end end
	return d.BackgroundTransparency < 1
end
local function sections()
	local secs = {}
	for _, s in board:GetChildren() do
		if s:IsA("GuiObject") and s.Visible then
			local list = {}
			if isLeaf(s) then table.insert(list, s) end
			for _, d in s:GetDescendants() do
				if isLeaf(d) then table.insert(list, d) end
			end
			secs[s.Name] = list
		end
	end
	return secs
end
local function rect(d)
	return d.AbsolutePosition - box.AbsolutePosition, d.AbsoluteSize
end
local function overlaps(secs)
	local found, names = {}, {}
	for n in secs do table.insert(names, n) end
	table.sort(names)
	for a = 1, #names do
		for b = a + 1, #names do
			for _, la in secs[names[a]] do
				local pa, za = rect(la)
				for _, lb in secs[names[b]] do
					local pb, zb = rect(lb)
					if pa.X < pb.X + zb.X - 0.5 and pb.X < pa.X + za.X - 0.5 and pa.Y < pb.Y + zb.Y - 0.5 and pb.Y < pa.Y + za.Y - 0.5 then
						found[names[a] .. "/" .. la.Name .. " x " .. names[b] .. "/" .. lb.Name] = true
					end
				end
			end
		end
	end
	return found
end
local out = {}
local ok, err = pcall(function()
	-- the design's own overlaps at 1080p, untouched copy
	box.Size = UDim2.fromOffset(1920, 1080)
	task.wait()
	task.wait()
	local base = overlaps(sections())
	local baseList = {}
	for k in base do table.insert(baseList, k) end
	table.sort(baseList)
	table.insert(out, "design overlaps at 1080p (untouched): " .. (#baseList > 0 and table.concat(baseList, "; ") or "none"))
	local before = {}
	for _, d in final:GetDescendants() do
		if d:IsA("GuiObject") then before[d] = { d.AbsolutePosition - box.AbsolutePosition, d.AbsoluteSize, d.Visible } end
	end
	for _, c in CASES do
		for _, mode in c[4] do
			box.Size = UDim2.fromOffset(c[2], c[3])
			task.wait()
			local plan = L.apply(final, mode, { Viewport = Vector2.new(c[2], c[3]) })
			-- what the binder shows: the short stat labels on touch (the 8-letter ones are the widest), the long ones on the board
			local labels = if plan.ShortLabels then { "DPS", "DAMAGE", "HEADSHOT", "COOLDOWN", "RANGE", "MODE" }
				else { "DAMAGE PER SECOND", "DAMAGE", "HEADSHOT DAMAGE", "FIRE RATE · RPM", "RANGE · STUDS", "FIRE MODE" }
			for i = 1, 6 do
				local lab = board.Stats:FindFirstChild("Stat" .. i) and board.Stats["Stat" .. i]:FindFirstChild("Label")
				if lab then lab.Text = labels[i] end
			end
			task.wait()
			task.wait()
			local secs = sections()
			local off = {}
			for n, list in secs do
				for _, d in list do
					local p, z = rect(d)
					if p.X < -0.5 or p.Y < -0.5 or p.X + z.X > c[2] + 0.5 or p.Y + z.Y > c[3] + 0.5 then
						-- your PRIMARY splat starts 4.4 board px left of the board in the frame itself (Figma clips it there)
						local design = not plan.Touch and d.Name == "Splat" and d.Parent.Name == "PrimaryTab"
						table.insert(off, string.format("%s%s/%s(%.0f,%.0f %.0fx%.0f)", design and "[design] " or "", n, d.Name, p.X, p.Y, z.X, z.Y))
					end
				end
			end
			local fresh = {}
			for k in overlaps(secs) do if not base[k] then table.insert(fresh, k) end end
			table.sort(fresh)
			local textNote = ""
			if plan.Touch then
				local small, minY = {}, math.huge
				for _, list in secs do
					for _, d in list do
						if d:IsA("TextLabel") then
							local y = d.TextBounds.Y
							minY = math.min(minY, y)
							if y < 14 then table.insert(small, string.format("%s %q %.1f", d.Parent.Name .. "." .. d.Name, d.Text, y)) end
						end
					end
				end
				textNote = string.format(" | min text %.1f pt%s", minY, #small > 0 and (" UNDER 14: " .. table.concat(small, "; ")) or "")
			end
			table.insert(out, string.format("%-26s %4dx%-4d %-7s skipped=%s off=%s new overlaps=%s%s", c[1], c[2], c[3], mode,
				tostring(plan.Skipped == true), #off > 0 and table.concat(off, ",") or "-", #fresh > 0 and table.concat(fresh, "; ") or "-", textNote))
		end
	end
	-- back to the board at 1080p: every on-screen box as before
	box.Size = UDim2.fromOffset(1920, 1080)
	task.wait()
	L.apply(final, "Desktop", { Viewport = Vector2.new(1920, 1080) })
	task.wait()
	task.wait()
	local diffs = {}
	for d, v in before do
		if d.Parent then
			local p, z = d.AbsolutePosition - box.AbsolutePosition, d.AbsoluteSize
			if (p - v[1]).Magnitude > 0.6 or (z - v[2]).Magnitude > 0.6 or d.Visible ~= v[3] then
				table.insert(diffs, (d:GetFullName():match("Board%.(.*)") or d.Name) .. string.format(" (%.1f,%.1f)", (p - v[1]).X, (p - v[1]).Y))
			end
		end
	end
	local extra = 0
	for _, d in final:GetDescendants() do if d.Name == "WFL_Max" then extra += 1 end end
	table.insert(out, "Desktop after every mode: " .. #diffs .. " boxes differ" .. (#diffs > 0 and (": " .. table.concat(diffs, ", ", 1, math.min(#diffs, 12))) or "") .. "; WFL_Max left " .. extra)
	local tplAttrs = 0
	for _, d in src:GetDescendants() do for k in d:GetAttributes() do if string.sub(k, 1, 4) == "WFL_" then tplAttrs += 1 end end end
	table.insert(out, "template untouched: WFL attributes on it = " .. tplAttrs)
end)
gui:Destroy()
if not ok then return "FAILED: " .. tostring(err) .. "\n" .. table.concat(out, "\n") end
return table.concat(out, "\n")
