-- LoadoutSelect v2 device check (Edit): the RUNTIME screen (EquipViewV4 on Drafts.EquipScreen_V4, after a death with
-- the Primary list: 4 cards, one locked, the toast up) laid out at 11 screen sizes in an off-viewport box (the box
-- stands in for the ScreenGui: the binder reads its AbsoluteSize, so phones get the x1.25 layout). Per size: the board
-- scale, the phone scale, card / slot / title px, and every visible part outside the screen. Leaves nothing.
local DevTools = game:GetService("ServerStorage").DevTools
local F = loadstring(DevTools.FreshRequire.Source)().new()
local EC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EquipModel = F:Require(EC.EquipModel)
local V4 = F:Require(EC.EquipViewV4)
local SIZES = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
	{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
	{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
	{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
local OWNED = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } }
local ALL = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } }
local PRICES = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 }
local function loadouts()
	local list = {}
	for i = 1, 4 do
		list[i] = { Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest", Skins = {} }
	end
	return list
end

local probe = Instance.new("ScreenGui")
probe.Name = "LS2DeviceProbe"
probe.Archivable = false
probe.IgnoreGuiInset = true
probe.Parent = game.StarterGui
local out = {}
local ok, err = pcall(function()
	for _, size in SIZES do
		local name, W, H = size[1], size[2], size[3]
		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(W, H)
		box.Position = UDim2.fromOffset(8000, 0)
		box.BackgroundTransparency = 1
		box.Parent = probe
		local screen = game.StarterGui.UI.Drafts.EquipScreen_V4.Screen:Clone()
		screen.Parent = box
		task.wait()
		local view = V4.new(box :: any, {})
		local state = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = ALL, Prices = PRICES, NoRandom = true } :: any)
		view:Open(state, { Mode = "Respawn", Header = "Map: Tidewater Plaza" }, 10)
		view:Step(10.5, 0.5)
		view:Incomplete(state, 1, 10.5) -- the toast up too
		view:Step(10.6, 0.1)
		task.wait()
		view:Step(10.7, 0.1)
		task.wait()
		local origin = box.AbsolutePosition
		local off = {}
		local content = screen.Board.Content
		for _, d in content:GetDescendants() do
			if d:IsA("GuiObject") and d.Visible then
				local hidden = false
				local p = d.Parent
				while p ~= nil and p ~= content do
					if p:IsA("GuiObject") and not p.Visible then
						hidden = true
						break
					end
					p = p.Parent
				end
				if not hidden then
					local a = d.AbsolutePosition - origin
					local s = d.AbsoluteSize
					if a.X < -0.5 or a.Y < -0.5 or a.X + s.X > W + 0.5 or a.Y + s.Y > H + 0.5 then
						table.insert(off, d.Name)
					end
				end
			end
		end
		local card = content.List:FindFirstChildWhichIsA("ImageButton")
		local slot = content.Slots.Slot1
		local title = if card ~= nil then card.Title:FindFirstChild("Text") else nil
		local header = content.Header.Label
		local i = view:Inspect()
		table.insert(out, string.format("%-15s %4dx%-4d board k=%.2f phone=%s x%.2f | card %dpx slot %dpx title %.1fpx header %.1fpx | cards %d toast=%s | off-screen: %s",
			name, W, H, screen.Board.AbsoluteSize.Y / 1080, tostring(i.Phone), i.PhoneScale,
			if card then math.floor(card.AbsoluteSize.X + 0.5) else -1, math.floor(slot.AbsoluteSize.X + 0.5),
			if title then title.AbsoluteSize.Y else -1, header.AbsoluteSize.Y, #i.Cards, tostring(i.Toast ~= nil),
			if #off == 0 then "none" else table.concat(off, ",")))
		view:Destroy()
		box:Destroy()
	end
end)
probe:Destroy()
if not ok then
	table.insert(out, "ERROR: " .. tostring(err))
end
return table.concat(out, "\n")
