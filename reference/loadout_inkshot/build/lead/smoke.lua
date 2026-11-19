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
		i.Version, if type(i.Stage) == "table" then (tostring(i.Stage.Item) .. "/" .. tostring(i.Stage.State or i.Stage.Locked)) else tostring(i.Stage)))
end
ok, err = pcall(function()
	b:Refresh(view)
	b:SetCurrency(data.Coins, nil)
	b:PlayIntro()
	step(90)
	brief("home")
	b:_press("Primary"); step(40); brief("primary list")
	b:_pick("InkSniper"); step(30); brief("sniper (3000 > 2500 coins)")
	b:_press("Buy"); step(5); brief("sniper buy press")
	b:_pick("InkBurstRifle"); step(30); brief("burst (1500)")
	b:_press("Buy"); step(5)
	b:_press("Preview"); step(5)
	b:_pick("InkAK"); step(30); brief("ak owned")
	b:_press("Equip"); step(5)
	b:_press("Skins"); step(30); brief("ak skins")
	say("HandleBack (skins) -> " .. tostring(b:HandleBack())); step(20)
	local input = gui.Screen.Board.Select.SearchBar.Input
	input.Text = "rpg"; step(30); brief("search rpg")
	b:_pick("InkRPG"); step(30); brief("rpg picked")
	say("HandleBack (query) -> " .. tostring(b:HandleBack())); step(20)
	say("HandleBack (list) -> " .. tostring(b:HandleBack())); step(40)
	say("HandleBack (home) -> " .. tostring(b:HandleBack()))
	brief("home again")
	b:_press("Ability2"); step(10)
	b:_press("Ability1"); step(40); brief("abilities list")
	b:_press("CoinAdd"); b:_press("GemAdd"); b:_press("Back"); step(10)
	b:CycleTab(1); step(30); brief("cycle")
	b:Select("InkShotgun"); step(30); brief("select shotgun")
	b:Notice("Ink Shotgun unlocked! Get 10 kills with it for its first passive", "Good"); step(10); brief("notice")
	-- purchase lands: owned now
	owned.InkBurstRifle = { Default = true }
	data.Coins = 1000
	b:Refresh(view); b:SetCurrency(1000, nil); step(40); brief("after buy refresh")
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
