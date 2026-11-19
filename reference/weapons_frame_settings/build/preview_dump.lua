-- Weapons Frame & Settings: Edit-mode preview + layout dump (2026-11-07). Studio can't draw while the Mac is locked, so
-- this binds the REAL GameplayHUDNew.Cards and .Trythis (FreshRequire) to an off-screen 1920 x 1080 copy of a template's
-- Screen, steps them like MatchHud (fake store entry, no HudMotion cue: the row at rest), and returns every visible part
-- of GunSlots + KeyBar in draw order as JSON for check/redraw.py. _G.WFS_PREVIEW = { Template, Weapons, Active, Device,
-- Steps, Refuse, ReloadP } picks the state; the probe gui is destroyed before returning.
local HttpService = game:GetService("HttpService")
local opts = _G.WFS_PREVIEW or {}
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fr = F.new()
local Screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local HudNew = fr:Require(Screens.GameplayHUDNew)
local Cards = fr:Require(Screens.GameplayHUDNew.Cards)
local Trythis = fr:Require(Screens.GameplayHUDNew.Trythis)
local KeyHints = fr:Require(Screens.Parent.KeyHints)
local UI = game.StarterGui.UI
local source = if opts.Template == "live" then UI.GameplayHUDScreen else UI.Drafts:FindFirstChild(opts.Template or "GameplayHUDScreen_Frames")
assert(source, "no template " .. tostring(opts.Template))
local probe = Instance.new("ScreenGui")
probe.Name = "WFSPreviewProbe"
probe.Archivable = false
probe.IgnoreGuiInset = true
probe.Parent = game.StarterGui
local box = Instance.new("Frame")
box.Size = UDim2.fromOffset(1920, 1080)
box.Position = UDim2.fromOffset(6000, 0)
box.BackgroundTransparency = 1
box.Parent = probe
local screen = source.Screen:Clone()
screen.Parent = box
for _, c in screen:GetChildren() do
	if c:IsA("GuiObject") and c.Name ~= "GunSlots" and c.Name ~= "KeyBar" then
		c.Visible = false
	end
end
local slots, bar = screen.GunSlots, screen.KeyBar
local device = opts.Device or "KeyboardMouse"
local function keyText(action: string, dev: string): string
	local ok, text = pcall(KeyHints.text, action, dev)
	return if ok and type(text) == "string" then text else ""
end
local names = slots:FindFirstChild("WeaponName")
local cards = Cards.new({
	Root = slots,
	Name = names,
	Lib = {
		TierOf = HudNew.tierOf,
		ItemName = HudNew.itemName,
		KeyText = keyText,
		SlotWeapon = function(entry: any, i: number): string?
			return entry.Weapons[i]
		end,
		ShowName = function(text: string, tier: string, alpha: number)
			for _, state in names:GetChildren() do
				if state:IsA("GuiObject") then
					state.Visible = state.Name == tier and text ~= ""
					if state.Visible then
						for _, l in state.Text:GetChildren() do
							if l:IsA("TextLabel") then
								l.Text = text
							end
						end
					end
				end
			end
		end,
		Sound = function() end,
		Button = function() end,
		Act = function() end,
		TouchSlots = HudNew.TouchSlots,
	},
})
local hints = Trythis.new({
	Gui = probe,
	Root = screen,
	Store = nil,
	Motion = nil,
	Lib = {},
	Act = function() end,
	Button = function() end,
	KeyText = keyText,
	Config = function() return nil end,
	Refuse = function() end,
	Grenade = HudNew.grenadeOf,
})
local entry = { Weapons = opts.Weapons or { "InkSniper", "InkShotgun", "InkRPG" }, Skins = {}, ActiveSlot = opts.Active or 1, Alive = true, Reloading = false, GrenadeLockedUntil = 0 }
local t = 100
local steps = opts.Steps or 90
for i = 1, steps do
	t += 1 / 60
	local frame = { Dt = 1 / 60, Now = t, ServerNow = t, Device = device }
	if opts.ReloadP ~= nil and i == steps - 30 then
		entry.Reloading, entry.ReloadEndsAt = true, t + 30 / 60 / opts.ReloadP * (1 - 0) -- (only for a look at the fill)
	end
	if opts.Refuse ~= nil and i == steps - 6 then
		cards:Refused(opts.Refuse, t)
	end
	cards:Step(frame, t, entry)
	hints:Step(frame, { MapOpen = false, BoardOpen = false }, entry)
	if i % 15 == 0 then
		task.wait()
	end
end
task.wait()
task.wait()
-- the dump: visible parts in draw order (Sibling: a parent, then its children by ZIndex)
local origin = box.AbsolutePosition
local items = {}
local function seq(s: any): { any }
	local o = {}
	for _, k in s.Keypoints do
		table.insert(o, { k.Time, if typeof(k.Value) == "Color3" then { math.round(k.Value.R * 255), math.round(k.Value.G * 255), math.round(k.Value.B * 255) } else k.Value })
	end
	return o
end
local function col(c: Color3): { number }
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end
local function walk(node: Instance)
	if node:IsA("GuiObject") then
		if not node.Visible then
			return
		end
		local p, s = node.AbsolutePosition - origin, node.AbsoluteSize
		local e: any = { n = node:GetFullName():gsub("^.-Screen%.", ""), c = node.ClassName, x = p.X, y = p.Y, w = s.X, h = s.Y, r = node.AbsoluteRotation }
		if node.BackgroundTransparency < 1 then
			e.bg, e.bgT = col(node.BackgroundColor3), node.BackgroundTransparency
		end
		local corner = node:FindFirstChildOfClass("UICorner")
		if corner then
			e.cr = { corner.CornerRadius.Scale, corner.CornerRadius.Offset }
		end
		local g = node:FindFirstChildOfClass("UIGradient")
		if g then
			e.gr = { rot = g.Rotation, off = { g.Offset.X, g.Offset.Y }, c = seq(g.Color), t = seq(g.Transparency) }
		end
		local st = node:FindFirstChildOfClass("UIStroke")
		if st and st.Enabled then
			e.st = { st.Thickness, col(st.Color), st.Transparency, st.ApplyStrokeMode.Name }
		end
		if node:IsA("ImageLabel") or node:IsA("ImageButton") then
			if node.Image ~= "" then
				e.img = node.Image
				e.tint = col(node.ImageColor3)
				e.imgT = node.ImageTransparency
				if node.ImageRectSize.X > 0 then
					e.rect = { node.ImageRectOffset.X, node.ImageRectOffset.Y, node.ImageRectSize.X, node.ImageRectSize.Y }
				end
			end
		elseif node:IsA("TextLabel") then
			e.t = node.Text
			e.tc = col(node.TextColor3)
			e.tT = node.TextTransparency
			e.ax = node.TextXAlignment.Name
			e.ts = node.TextBounds.Y
			e.tw = node.TextBounds.X
		end
		table.insert(items, e)
	end
	local kids = {}
	for i, c in node:GetChildren() do
		if c:IsA("GuiObject") then
			table.insert(kids, { c, i })
		end
	end
	table.sort(kids, function(a, b)
		if a[1].ZIndex ~= b[1].ZIndex then
			return a[1].ZIndex < b[1].ZIndex
		end
		return a[2] < b[2]
	end)
	for _, k in kids do
		walk(k[1])
	end
end
walk(slots)
walk(bar)
local inspect = { Cards = cards:Inspect(), Keys = hints:Inspect() }
pcall(function() cards:Destroy() end)
pcall(function() hints:Destroy() end)
probe:Destroy()
return HttpService:JSONEncode({ size = { 1920, 1080 }, items = items, inspect = inspect })
