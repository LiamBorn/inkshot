-- Round 4 item 3 (execute_luau, CLIENT datamodel, during the measurement playtest): does the bundle's new player-facing
-- name fit where the lobby shows it? For each label: its drawn box (AbsoluteSize), font, and the width each candidate
-- name (or the whole line holding it) needs at the label's text height; scale = how much TextScaled / FitLine would
-- shrink it (1 = fits as is). Read-only: opens screens through LobbyController's DevBridge and goes Back.
local TextService = game:GetService("TextService")
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local gui = lp:WaitForChild("PlayerGui")
local controllers = lp.PlayerScripts.Client.Controllers
local lobby = controllers.LobbyController:FindFirstChild("DevBridge")
local NAMES = { "TEST BUNDLE", "KOI SKIN BUNDLE", "KOI BUNDLE" }
local out = {}

local function textOf(inst: Instance?): TextLabel?
	if inst == nil then
		return nil
	end
	if inst:IsA("TextLabel") then
		return inst
	end
	local t = inst:FindFirstChild("Text")
	return if t ~= nil and t:IsA("TextLabel") then t else nil
end

local function width(text: string, label: TextLabel, size: number): number
	local ok, v = pcall(function()
		local p = Instance.new("GetTextBoundsParams")
		p.Text = text
		p.Font = label.FontFace
		p.Size = size
		p.Width = 100000
		return TextService:GetTextBoundsAsync(p).X
	end)
	return if ok then v else -1
end

local function measure(tag: string, label: TextLabel?, lines: { string })
	if label == nil then
		table.insert(out, tag .. ": label not found")
		return
	end
	local box = label.AbsoluteSize
	local size = if label.TextScaled then math.min(box.Y, 100) else label.TextSize
	local parts = {}
	for _, line in lines do
		local w = width(line, label, size)
		local scale = if w > 0 then math.min(1, box.X / w) else -1
		table.insert(parts, string.format("%q w=%.0f scale=%.2f", line, w, scale))
	end
	table.insert(out, string.format("%s: %s box=%.0fx%.0f scaled=%s size=%.0f | %s", tag, label:GetFullName(), box.X, box.Y,
		tostring(label.TextScaled), size, table.concat(parts, " | ")))
end

local function find(root: Instance?, name: string): Instance?
	return if root ~= nil then root:FindFirstChild(name, true) else nil
end

-- 1. the Weapons screen: a card's LockName line ("KOI CRATE" / the bundle) and the screen's toast ("Comes with the ...")
pcall(function()
	lobby:Invoke("Open", "Weapons")
end)
task.wait(2.5)
local weapons = gui:FindFirstChild("WeaponsScreen")
local lockLines, comesLines = {}, {}
for _, n in NAMES do
	table.insert(lockLines, n)
	table.insert(comesLines, "Comes with the " .. n .. " (Shop)")
end
measure("card LockName", textOf(find(weapons, "LockName")), lockLines)
local toastFrame = find(weapons, "Toast")
measure("weapons toast", textOf(if toastFrame ~= nil then (toastFrame:FindFirstChildWhichIsA("TextLabel", true) or toastFrame) else nil), comesLines)
pcall(function()
	lobby:Invoke("Back")
end)
task.wait(2)

-- 2. the showroom bundle card's title
pcall(function()
	lobby:Invoke("Bundle", { Id = "TestBundle", Wipe = false })
end)
task.wait(2.5)
local card = gui:FindFirstChild("MonetizationPackScreen")
local chest = find(card, "ChestSingle")
measure("bundle card Title", textOf(if chest ~= nil then chest:FindFirstChild("Title") else nil), NAMES)
pcall(function()
	lobby:Invoke("CloseCard")
end)
task.wait(1.5)

-- 3. the gift toast (GiftPicker:ShowReceived): "@<buyer> sent you <NAME>!" with a 20-character buyer name
pcall(function()
	lobby:Invoke("Store", { Kind = "GiftReceived", Data = { BundleId = "TestBundle", FromUserId = 1, FromName = "xX_SplatMaster2000_Xx" } })
end)
task.wait(1.5)
local giftToast = find(gui, "LobbyGiftToast")
local giftLines = {}
for _, n in NAMES do
	table.insert(giftLines, "@xX_SplatMaster2000_Xx sent you " .. n .. "!")
end
measure("gift toast Message", textOf(if giftToast ~= nil then giftToast:FindFirstChild("Message") else nil), giftLines)

return table.concat(out, "\n")
