-- Edit-mode visual preview of the InkShot Loadout (WeaponsScreenV2 bound to an unsaved copy of Drafts.WeaponsScreen_V2
-- in StarterGui). Returns a function(state): "home" builds it, then "primary" / "locked" / "skins" / "search" /
-- "abilities" drive it, "destroy" removes it. Each call steps the binder ~1 s so the motion settles.
return function(state: string)
	local G = _G :: any
	local function step(n: number)
		for _ = 1, n do
			G.LoadoutPreview.B:Step(1 / 60)
		end
	end
	if state == "destroy" or state == "home" then
		if G.LoadoutPreview then
			pcall(function()
				G.LoadoutPreview.B:Destroy()
			end)
			G.LoadoutPreview = nil
		end
		local old = game.StarterGui:FindFirstChild("WeaponsScreen_V2Preview")
		if old then
			old:Destroy()
		end
		if state == "destroy" then
			return "preview destroyed"
		end
	end
	if state == "home" then
		local RS = game:GetService("ReplicatedStorage")
		local Lobby = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.LobbyController
		local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
		local loader = FreshRequire.new()
		local WS = loader:Require(Lobby.Screens.WeaponsScreen)
		local Config = RS.Shared.Config
		local ItemCatalog = require(Config.ItemCatalog)
		local WeaponConfig = require(Config.WeaponConfig)
		local PlayerConfig = require(Config.PlayerConfig)
		local ctx = {
			Catalog = ItemCatalog.Items, Skins = (ItemCatalog :: any).Skins, Weapons = WeaponConfig.Weapons,
			Stats = { Weapons = WeaponConfig.Weapons, Subs = (require(Config.SubWeaponConfig) :: any).Subs, HeadMultiplier = 1.75,
				MaxInk = type((PlayerConfig :: any).Ink) == "table" and (PlayerConfig :: any).Ink.Max or nil },
			WeaponStats = loader:Require(Lobby.WeaponStats), Passives = require(Config.PassiveConfig), Rarity = require(Config.Rarity),
			Crates = require(Config.CrateConfig).ById, Bundles = require(Config.BundleCatalog).Bundles, SpecialConfig = require(Config.SpecialConfig),
		}
		local owned = {}
		for _, id in (ItemCatalog :: any).StarterItems do
			owned[id] = { Default = true }
		end
		local lo = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
		local data = { Coins = 2500, Owned = owned, WeaponKills = { InkAK = 12 }, Passives = {}, Seen = {}, Loadouts = { lo, lo, lo, lo }, Selected = 1 }
		local gui = game.StarterGui.UI.WeaponsScreen:Clone()
		gui.Name = "WeaponsScreen_V2Preview"
		gui.Archivable = false
		gui.DisplayOrder = 1000
		gui.Enabled = true
		local scaler = gui:FindFirstChild("Scaler")
		if scaler then
			scaler:Destroy()
		end
		gui.Parent = game.StarterGui
		task.wait()
		local s = gui.AbsoluteSize
		local f = math.min(s.X / 1920, s.Y / 1080)
		for _, d in gui:GetDescendants() do
			if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") then
				d.Thickness = math.max(d:GetAttribute("BaseThickness") * f, 0.75)
			end
		end
		local noop = function() end
		local b = WS.new(gui, ctx, { Equip = noop, Buy = noop, Preview = noop, Soon = noop, Back = noop, Bundle = noop, SetPassives = noop, MarkSeen = noop })
		G.LoadoutPreview = { B = b, Gui = gui }
		b:Refresh({ Data = data, Loadout = lo, Purchase = { Phase = "Idle" } })
		b:SetCurrency(2500, nil)
		b:PlayIntro()
		step(120)
		local images = {}
		for _, d in gui:GetDescendants() do
			if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
				table.insert(images, d)
			end
		end
		game:GetService("ContentProvider"):PreloadAsync(images)
		return string.format("preview %dx%d factor %.3f, %d images", s.X, s.Y, f, #images)
	end
	local P = G.LoadoutPreview
	assert(P, "no preview: run home first")
	local b = P.B
	if state == "primary" then
		b:_press("Primary")
	elseif state == "locked" then
		b:_pick("InkSniper")
	elseif state == "skins" then
		b:_pick("InkAK")
		step(10)
		b:_press("Skins")
	elseif state == "search" then
		b:HandleBack()
		step(30)
		P.Gui.Screen.Board.Select.SearchBar.Input.Text = "rpg"
		task.wait()
	elseif state == "abilities" then
		b:HandleBack()
		task.wait()
		step(30)
		b:HandleBack()
		step(40)
		b:_press("Ability1")
	elseif state == "frame" then
		step(1)
	end
	step(70)
	local i = b:Inspect()
	return string.format("%s: page=%s slot=%s item=%s skin=%s mode=%s q=%s tiles=%d", state, i.Page, i.Slot, tostring(i.Item), tostring(i.Skin), i.ListMode, i.Search, #i.Tiles)
end
