-- Edit-mode smoke test of the InkShot Loadout (dispatcher -> WeaponsScreenV2) on a throwaway clone of
-- Drafts.WeaponsScreen_V2. Fake actions record every call; the clone is destroyed at the end.
local RS = game:GetService("ReplicatedStorage")
local SP = game:GetService("StarterPlayer")
local UI = game:GetService("StarterGui").UI
local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = FreshRequire.new()
local Lobby = SP.StarterPlayerScripts.Client.Controllers.LobbyController
local WS = loader:Require(Lobby.Screens.WeaponsScreen)
local WeaponStats = loader:Require(Lobby.WeaponStats)
local Config = RS.Shared.Config
local ItemCatalog = require(Config.ItemCatalog)
local WeaponConfig = require(Config.WeaponConfig)
local SubWeaponConfig = require(Config.SubWeaponConfig)
local PlayerConfig = require(Config.PlayerConfig)

local function head(): number
	local f = (WeaponConfig :: any).Framework
	local z = type(f) == "table" and f.HitZones or nil
	local m = type(z) == "table" and z.Multipliers or nil
	return type(m) == "table" and type(m.Head) == "number" and m.Head or 1.75
end
local ctx = {
	Catalog = ItemCatalog.Items,
	Skins = (ItemCatalog :: any).Skins,
	Weapons = WeaponConfig.Weapons,
	Stats = { Weapons = WeaponConfig.Weapons, Subs = (SubWeaponConfig :: any).Subs, HeadMultiplier = head(),
		MaxInk = type((PlayerConfig :: any).Ink) == "table" and (PlayerConfig :: any).Ink.Max or nil },
	WeaponStats = WeaponStats,
	Passives = require(Config.PassiveConfig),
	Rarity = require(Config.Rarity),
	Crates = require(Config.CrateConfig).ById,
	Bundles = require(Config.BundleCatalog).Bundles,
	SpecialConfig = require(Config.SpecialConfig),
}
local owned = {}
for _, id in (ItemCatalog :: any).StarterItems do
	owned[id] = { Default = true }
end
local lo = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
local data = { Coins = 2500, Owned = owned, WeaponKills = { InkAK = 12 }, Passives = {}, Seen = {}, Loadouts = { lo, lo, lo, lo }, Selected = 1 }
local view = { Data = data, Loadout = lo, Purchase = { Phase = "Idle" } }

local calls = {}
local function rec(name: string)
	return function(...)
		local parts = { name }
		for i = 1, select("#", ...) do
			local v = select(i, ...)
			table.insert(parts, if type(v) == "table" then ("{" .. tostring(v.ItemId or "") .. "}") else tostring(v))
		end
		table.insert(calls, table.concat(parts, " "))
	end
end
local actions = { Equip = rec("Equip"), Buy = rec("Buy"), Preview = rec("Preview"), Soon = rec("Soon"), Back = rec("Back"),
	Bundle = rec("Bundle"), SetPassives = rec("SetPassives"), MarkSeen = rec("MarkSeen"), SelectLoadout = rec("SelectLoadout") }

local old = UI.Drafts:FindFirstChild("WeaponsScreen_Smoke")
if old then old:Destroy() end
local gui = UI.Drafts.WeaponsScreen_V2:Clone()
gui.Name = "WeaponsScreen_Smoke"
gui.Archivable = false
gui.Enabled = true
gui.Parent = UI.Drafts

local out = {}
local function say(s: string) table.insert(out, s) end
local ok, err
local b
ok, err = pcall(function()
	b = WS.new(gui, ctx, actions)
end)
if not ok then
	gui:Destroy()
	return "new failed: " .. tostring(err)
end
local function step(n: number) for _ = 1, n do b:Step(1 / 60) end end
local function brief(tag: string)
	local i = b:Inspect()
	local btn = {}
	for _, x in i.Buttons do table.insert(btn, string.format("%s/%s/%s/%s%s", x.Role, x.Face, x.Text, tostring(x.Kind), x.Enabled == false and "(off)" or "")) end
	local rows = {}
	for _, r in i.Rows do table.insert(rows, r.Label .. "=" .. r.Value) end
	say(string.format("[%s] page=%s slot=%s item=%s skin=%s mode=%s q='%s' title=%s kills=%s coins=%s tiles=%d (%s) toasts=%s\n   buttons: %s\n   rows: %s\n   version=%s stage=%s",
		tag, i.Page, i.Slot, tostring(i.Item), tostring(i.Skin), i.ListMode, i.Search, i.Title, tostring(i.Kills), i.Coins,
		#i.Tiles, table.concat(i.Tiles, ","), table.concat(i.Toasts, " | "), table.concat(btn, "  "), table.concat(rows, "; "),
		i.Version, if type(i.Stage) == "table" then (tostring(i.Stage.ItemId) .. "/" .. tostring(i.Stage.Visual) .. "/locked=" .. tostring(i.Stage.Locked) .. "/pad=" .. tostring(i.Stage.Padlock and i.Stage.Padlock.Visible)) else tostring(i.Stage)))
end
ok, err = pcall(function()
	b:Refresh(view)
	b:SetCurrency(data.Coins, nil)
	b:PlayIntro()
	step(90)
	brief("home")
	b:_press("Primary"); step(40)
	local input = gui.Screen.Board.Select.SearchBar.Input
	input.Text = "rpg"; task.wait(); step(30); brief("search rpg")
	b:_pick("InkRPG"); step(30); brief("rpg picked (other slot)")
	b:_press("Preview"); step(2)
	say("HandleBack (query) -> " .. tostring(b:HandleBack())); task.wait(); step(30); brief("query cleared")
	input.Text = "zzz"; task.wait(); step(20); brief("no match")
	input.Text = "tempest"; task.wait(); step(20); brief("ability search")
	input.Text = ""; task.wait(); step(20)
	owned.InkBurstRifle = { Default = true }
	b:Refresh(view); step(10)
	say("pick hidden tile -> " .. tostring(b:_pick("InkBurstRifle")) .. " item=" .. tostring((b:GetSelection())))
	b:_press("Back"); step(40)
	b:_press("Primary"); step(40)
	b:_pick("InkBurstRifle"); step(30); brief("burst owned, not equipped")
	b:_press("Equip"); step(5)
	b:Select("InkAK", "InkAK_Koi"); step(30); brief("locked skin")
	b:_press("Buy"); b:_press("Grey"); b:_press("Equip"); step(5); brief("locked skin presses")
	b:_press("Secondary"); step(40); brief("secondary")
	b:_press("Back"); step(40)
	b:_press("Utility"); step(40); brief("utility")
	b:_press("Back"); step(40)
	b:_press("Back"); step(5)
	say("calls: " .. table.concat(calls, " ; "))
	say("default: " .. tostring(b:GetDefault()))
end)
if not ok then say("ERROR: " .. tostring(err)) end
local runtime = 0
pcall(function() b:Destroy() end)
for _, d in gui:GetDescendants() do
	if d:GetAttribute("LoadoutRuntime") == true then runtime += 1 end
end
say("runtime instances left after Destroy: " .. runtime)
gui:Destroy()
return table.concat(out, "\n")
