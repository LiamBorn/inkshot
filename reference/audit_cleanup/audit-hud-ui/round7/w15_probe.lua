-- audit-hud-ui round 7, window 1 (READ-ONLY): what the phone findings need from Studio.
--   every StarterGui.UI ScreenGui's insets; the death screen's board + card; the live HUD's top row; the splat screen;
--   GuiService.TopbarInset; whether a device emulator service is reachable from here. Writes nothing.
local StarterGui = game:GetService("StarterGui")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local out = {}
local function r(n: number): number
	return math.floor(n * 10000 + 0.5) / 10000
end
local function ud(u: UDim2): string
	return string.format("{%s,%d,%s,%d}", tostring(r(u.X.Scale)), u.X.Offset, tostring(r(u.Y.Scale)), u.Y.Offset)
end
local function attrs(i: Instance): string
	local parts = {}
	for k, v in i:GetAttributes() do
		local s = tostring(v)
		if #s > 60 then
			s = string.sub(s, 1, 60) .. "…"
		end
		table.insert(parts, k .. "=" .. s)
	end
	table.sort(parts)
	return table.concat(parts, "; ")
end
local function gui(i: Instance): string
	if not i:IsA("GuiObject") then
		local extra = ""
		if i:IsA("UIAspectRatioConstraint") then
			extra = string.format(" ratio=%s type=%s axis=%s", tostring(r(i.AspectRatio)), i.AspectType.Name, i.DominantAxis.Name)
		elseif i:IsA("UIScale") then
			extra = " scale=" .. tostring(i.Scale)
		elseif i:IsA("UISizeConstraint") then
			extra = string.format(" min=%s max=%s", tostring(i.MinSize), tostring(i.MaxSize))
		end
		return string.format("%s [%s]%s", i.Name, i.ClassName, extra)
	end
	local g = i :: GuiObject
	return string.format("%s [%s] pos=%s size=%s ap=(%s,%s) vis=%s z=%d%s", g.Name, g.ClassName, ud(g.Position), ud(g.Size),
		tostring(r(g.AnchorPoint.X)), tostring(r(g.AnchorPoint.Y)), tostring(g.Visible), g.ZIndex,
		if g:IsA("GuiButton") or g.Active then " ACTIVE" else "")
end

-- 1. the screens
local ui = StarterGui:FindFirstChild("UI")
table.insert(out, "== StarterGui.UI screens")
if ui ~= nil then
	for _, s in ui:GetChildren() do
		if s:IsA("ScreenGui") then
			table.insert(out, string.format("%s insets=%s ignoreInset=%s order=%d enabled=%s | %s", s.Name, s.ScreenInsets.Name,
				tostring(s.IgnoreGuiInset), s.DisplayOrder, tostring(s.Enabled), attrs(s)))
		end
	end
end
-- 2. the death screen: the board, the card, the buttons (two levels)
local function dump(root: Instance?, depth: number, maxDepth: number, prefix: string)
	if root == nil then
		return
	end
	table.insert(out, prefix .. gui(root))
	if depth >= maxDepth then
		return
	end
	for _, c in root:GetChildren() do
		dump(c, depth + 1, maxDepth, prefix .. "  ")
	end
end
local death = if ui ~= nil then ui:FindFirstChild("SplattedScreen") else nil
table.insert(out, "== SplattedScreen")
if death ~= nil then
	local screen = death:FindFirstChild("Screen")
	if screen ~= nil then
		table.insert(out, gui(screen))
		for _, c in screen:GetChildren() do
			table.insert(out, "  " .. gui(c))
		end
		local board = screen:FindFirstChild("Board")
		if board ~= nil then
			for _, c in board:GetChildren() do
				table.insert(out, "    " .. gui(c))
			end
			local card = board:FindFirstChild("SplatCard")
			if card ~= nil then
				for _, name in { "SpawnButton", "LobbyButton" } do
					local b = card:FindFirstChild(name)
					if b ~= nil then
						dump(b, 0, 1, "      ")
					end
				end
				for _, c in card:GetChildren() do
					if not c:IsA("GuiObject") then
						table.insert(out, "      " .. gui(c))
					end
				end
			end
		end
	end
end
-- 3. the live HUD (every ScreenGui whose name says HUD / Gameplay): Screen's children, two levels
table.insert(out, "== HUD screens")
if ui ~= nil then
	for _, s in ui:GetChildren() do
		if s:IsA("ScreenGui") and (string.find(s.Name, "HUD") or string.find(s.Name, "Gameplay")) then
			table.insert(out, "-- " .. s.Name .. " | " .. attrs(s))
			local screen = s:FindFirstChild("Screen")
			if screen ~= nil then
				table.insert(out, gui(screen))
				for _, c in screen:GetChildren() do
					table.insert(out, "  " .. gui(c) .. " | " .. attrs(c))
					for _, cc in c:GetChildren() do
						if cc:IsA("UIAspectRatioConstraint") or cc:IsA("UIScale") then
							table.insert(out, "    " .. gui(cc))
						end
					end
				end
			end
		end
	end
end
-- 4. the splat screen
table.insert(out, "== InkSplatterScreen")
local splat = if ui ~= nil then ui:FindFirstChild("InkSplatterScreen") else nil
if splat ~= nil then
	local screen = splat:FindFirstChild("Screen")
	dump(screen, 0, 2, "")
end
-- 5. the top bar and emulation
table.insert(out, "== GuiService")
table.insert(out, "TopbarInset=" .. tostring(GuiService.TopbarInset))
local okInset, inset = pcall(function()
	local a, b = GuiService:GetGuiInset()
	return tostring(a) .. " / " .. tostring(b)
end)
table.insert(out, "GetGuiInset=" .. tostring(inset) .. " ok=" .. tostring(okInset))
for _, name in { "StudioDeviceEmulatorService", "ReflectionService" } do
	local ok, svc = pcall(function()
		return game:GetService(name)
	end)
	table.insert(out, string.format("service %s ok=%s %s", name, tostring(ok), if ok then tostring(svc) else string.sub(tostring(svc), 1, 120)))
end
local okRef, members = pcall(function()
	local ref = game:GetService("ReflectionService") :: any
	local props = ref:GetPropertiesOfClass("StudioDeviceEmulatorService")
	local names = {}
	for _, p in props do
		table.insert(names, tostring(p.Name) .. ":" .. tostring(p.Type and p.Type.Name or p.Type) .. (if p.Permits then "" else ""))
	end
	local fns = ref:GetMethodsOfClass("StudioDeviceEmulatorService")
	for _, f in fns do
		table.insert(names, "fn " .. tostring(f.Name))
	end
	return table.concat(names, ", ")
end)
table.insert(out, "emulator members ok=" .. tostring(okRef) .. " " .. string.sub(tostring(members), 1, 900))
local camera = workspace.CurrentCamera
table.insert(out, "viewport=" .. tostring(if camera ~= nil then camera.ViewportSize else nil))
return table.concat(out, "\n")
