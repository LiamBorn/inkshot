-- Lobby UI scale pass (2026-11-20): how each lobby screen is bound on a stage, one spec per screen. Paste into
-- execute_luau (Edit) after load_lsp.lua; LSP.defineSpecs() re-requires FRESH copies of every binder (call it again after
-- any push), then e.g. LSP.run(LSP.Specs.Tasks, LSP.M.SIZES, keep).
local LSP = _G.LSP
local M = LSP.M
local SS, SP, RS = game:GetService("ServerStorage"), game:GetService("StarterPlayer"), game:GetService("ReplicatedStorage")
local C = SP.StarterPlayerScripts.Client
local UI = game.StarterGui.UI

function LSP.defineSpecs()
	local fresh = loadstring(SS.DevTools.FreshRequire.Source)().new()
	local function R(m) return fresh:Require(m) end
	local UiScale = R(C.UI.UiScale)
	local Signal = R(RS.Shared.Utilities.Signal)
	local MissionsView = R(RS.Shared.Missions.MissionsView)
	local NOW = os.time()
	local S = {}
	local function attach(sg) return UiScale.Attach(sg) end
	local function noScaler(sg) local s = sg:FindFirstChild("Scaler") if s then s:Destroy() end end

	-- 7. TASKS (PassScreen, Version Tasks): Input drives the device; SafeInsets makes the live copy DeviceSafeInsets
	do
		local Tasks = R(C.Controllers.PassController.Tasks)
		local function data()
			local view = MissionsView.sample(NOW)
			local words = { "Splat 20 enemies", "Ink 1,000p of turf", "Get 5 head-hit splats", "Bounce off a jump pad 10 times", "Play 2 rounds", "Use your special 5 times" }
			local prog = { { 12, 20 }, { 450, 1000 }, { 4, 5 }, { 10, 10 }, { 2, 2 }, { 2, 5 } }
			for i, d in view.Daily do
				d.Text = words[i]; d.Progress, d.Target = prog[i][1], prog[i][2]; d.Done = d.Progress >= d.Target; d.Claimed = i == 5
			end
			view.ResetsAt = NOW + 8 * 3600; view.ResetUsed = false
			local quests = { Enabled = true, Week = 1, ResetsAt = NOW + 5 * 86400, Slots = {
				{ Tier = "Easy", Text = "Win 15 rounds", Target = 15, Progress = 6, Reward = { Kind = "Coins", Amount = 250 }, Done = false },
				{ Tier = "Medium", Text = "Get 20 assists", Target = 20, Progress = 3, Reward = { Kind = "Coins", Amount = 500 }, Done = false },
				{ Tier = "Hard", Text = "Ink 6,000p of turf in Turf War rounds this week", Target = 6000, Progress = 3100, Reward = { Kind = "Coins", Amount = 1000 }, Done = false },
			} }
			return view, quests
		end
		S.Tasks = {
			src = UI.PassScreen, safeMode = "safe", tag = "Tasks",
			bind = function(sg, sz)
				if sg:FindFirstChild("Minimal") then sg.Minimal.Visible = false end
				local view, quests = data()
				local input = { Touch = sz.dev == "Phone" or sz.dev == "Tablet", TenFoot = sz.dev == "Console", Gamepad = sz.dev == "Console" }
				local actions = { Back = function() end, Claim = function() return true, "Sent" end, Reset = function() return true, "Sent" end,
					Sound = function() end, Revealed = function() return true end, ServerNow = function() return NOW end, Quests = function() return quests end,
					Skip = function() return true, "Sent" end, SkipState = function() return nil, nil end, Rerolls = function() return 2 end, Input = function() return input end }
				local b = Tasks.bind(sg, actions)
				b:SetData(view, 0, 0, NOW)
				b:Shown()
				b:SetDevice(nil)
				for _ = 1, 90 do b:Step(1 / 60) end
				local att = attach(sg)
				for _ = 1, 3 do b:Step(1 / 60) end
				return { b = b, att = att }
			end,
			root = function(sg) return sg.Missions end,
			groups = function(sg) local bd = sg.Missions.Board return { List = bd.List, Detail = bd.Detail, Close = bd.Close } end,
			info = function(h, sg)
				local bd = sg.Missions.Board
				local c = M.centre(bd, sg.AbsolutePosition, sg.AbsoluteSize.X, sg.AbsoluteSize.Y)
				return string.format("dev %s fit %.3f board dx %.0f dy %.0f list %s", tostring(h.b:Inspect().Device), bd.Fit.Scale, c.dx, c.dy, M.rect(bd.List.Panel, sg.AbsolutePosition))
			end,
			destroy = function(h) h.att:Destroy() h.b:Destroy() end,
			offOk = function(e) return e.path:find("Scrim") ~= nil or e.path:find("Overlay") ~= nil end,
		}
	end

	-- 1 + 8. Lobby HUD (+ the players list = HudCorner): ForceDevice PC / TV / Tablet / Phone
	do
		local LS = C.Controllers.LobbyController.Screens.LobbyScreen
		local HudPolished, HudCorner, HudQuests = R(LS.HudPolished), R(LS.HudCorner), R(LS.HudQuests)
		local function md()
			local view = MissionsView.sample(NOW)
			local words = { "Splat 20 enemies", "Ink 1,000p of turf", "Get 5 head-hit splats", "Bounce off a jump pad 10 times", "Play 2 rounds", "Use your special 5 times" }
			for i, d in view.Daily do d.Text = words[i]; d.Progress, d.Target = i, 5; d.Done = false; d.Claimed = false end
			local quests = { Enabled = true, Week = 1, ResetsAt = NOW + 5 * 86400, Slots = {
				{ Tier = "Easy", Text = "Win 3 Team Deathmatch rounds", Target = 3, Progress = 1, Reward = { Kind = "Coins", Amount = 250 }, Done = false },
				{ Tier = "Medium", Text = "Get 20 assists", Target = 20, Progress = 3, Reward = { Kind = "Coins", Amount = 500 }, Done = false },
				{ Tier = "Hard", Text = "Ink 6,000p of turf", Target = 6000, Progress = 3100, Reward = { Kind = "Coins", Amount = 1000 }, Done = false },
			} }
			return view, quests
		end
		local FD = { Phone = "Phone", Tablet = "Tablet", Console = "TV", PC = "PC" }
		S.Lobby = {
			src = UI.LobbyScreen, safeMode = "safe", tag = "Lobby",
			bind = function(sg, sz)
				noScaler(sg)
				sg:SetAttribute("ForceDevice", FD[sz.dev])
				local now = 1000
				local actions = { Open = function() end, Deploy = function() end, Settings = function() end, Soon = function() end, Vote = function() end,
					Has = function() return true end, Focus = function() return false end, SpawnAction = function() return "Matchmaking" end }
				local view, quests = md()
				local b = HudPolished.new(sg, actions, nil, { Clock = function() return now end, Players = false, CornerModule = HudCorner, MissionsModule = HudQuests,
					MissionsData = function() return view, quests end })
				local function run(s) local n = math.ceil(s * 60) for _ = 1, n do now += s / n b:Step(now) end end
				b:SetSpawn("Ready", true, "Press F")
				b:SetCurrency(143879, 5170)
				b:SetRoster({ { Key = "1", Name = "InkDasher", Wins = 50 }, { Key = "2", Name = "SquidKid_7", Wins = 31 }, { Key = "3", Name = "LiamBorn", Wins = 20, You = true },
					{ Key = "4", Name = "TurfLord", Wins = 9 }, { Key = "5", Name = "Flyguyayden0608", Wins = 3 } })
				b:Refit(nil)
				run(0.1)
				b:PlayIntro()
				run(3)
				if sz.dev == "Phone" then -- phones start with the list tucked (D8): open it, as the players panel check
					b:GetCorner():_toggle()
					run(1.3)
				end
				local att = attach(sg)
				run(0.1)
				return { b = b, att = att }
			end,
			root = function(sg) return sg.Screen end,
			groups = function(sg)
				local s = sg.Screen
				return { Hotbar = s.Hotbar, Play = s.SpawnBtn, Party = s.Party, Currency = s.Currency, Quests = s.Quests, Players = s.Players, TopBar = s.TopBar, Status = s.Status }
			end,
			info = function(h, sg)
				local s, o = sg.Screen, sg.AbsolutePosition
				local W, H = sg.AbsoluteSize.X, sg.AbsoluteSize.Y
				return string.format("bar dx %.1f | PLAY dx %.1f | quests %s | players %s", M.centre(s.Hotbar, o, W, H).dx, M.centre(s.SpawnBtn, o, W, H).dx,
					M.rect(s.Quests.Panel, o), M.rect(s.Players, o))
			end,
			destroy = function(h) h.att:Destroy() h.b:Destroy() end,
			offOk = function(e) return e.path:find("Scrim") ~= nil end,
		}
	end

	-- 2. Settings (Design Tabs): app.GetDevice Touch / Gamepad / KeyboardMouse + TabsBridge TenFoot
	do
		local Menus = C.Controllers.UIController.Menus
		local KeyBinds = R(RS.Shared.Input.KeyBinds)
		local SettingsBinding = R(Menus.Model.SettingsBinding)
		local SettingsSchema = R(C.Controllers.SettingsController.SettingsSchema)
		local TabsLayout = R(Menus.Model.TabsLayout)
		local SettingsTabs = R(Menus.Screens.SettingsTabs)
		local function fakeKeys()
			local keys = { Changed = Signal.new(), Overrides = {} }
			function keys:IsEnabled() return true end
			function keys:Get(id) return KeyBinds.Resolve(self.Overrides)[id] or {} end
			function keys:Default(id) local row = KeyBinds.ById[id] return if row ~= nil then table.clone(row.Default) else {} end
			function keys:DisplayName(name) return KeyBinds.DisplayName(name) end
			function keys:IsReserved(name) return KeyBinds.IsReserved(name) end
			function keys:Set() return {} end
			function keys:Clear() return {} end
			function keys:Reset() return {} end
			function keys:Capture() return function() end end
			function keys:IsCapturing() return false end
			function keys:Flush() return true end
			return keys
		end
		local DEV = { Phone = "Touch", Tablet = "Touch", Console = "Gamepad", PC = "KeyboardMouse" }
		S.Settings = {
			src = UI.SettingsScreen, safeMode = "safe", tag = "Settings",
			bind = function(sg, sz)
				local values = SettingsSchema.defaults()
				for _, row in TabsLayout.bindingRows() do if values[row.Key] == nil then values[row.Key] = row.Default end end
				local source = { Changed = Signal.new() }
				function source.GetValue(_, key) return values[key] end
				function source.Set(_, key, v) values[key] = v source.Changed:Fire(key, v) end
				function source.Flush() return true end
				local app = { Settings = SettingsBinding.new(source), DeviceChanged = Signal.new(), MatchChanged = Signal.new(), QuitChanged = Signal.new(),
					GetDevice = function() return DEV[sz.dev] end, GetPadStyle = function() return "Xbox" end, Back = function() end, Toast = function() end, Cue = function() end,
					Studio = true, CanQuitMatch = function() return false end, QuitMatch = function() return true end, KeyBindsController = fakeKeys(), Quits = { 0 } }
				local canvas = Instance.new("Frame")
				local screen = SettingsTabs.new(app, canvas, sg, nil)
				local br = sg:FindFirstChild("TabsBridge")
				br:Invoke("TenFoot", sz.dev == "Console")
				br:Invoke("Freeze", 1000)
				screen:Show()
				br:Invoke("At", 3)
				local att = attach(sg)
				br:Invoke("At", 3.1)
				return { s = screen, app = app, canvas = canvas, br = br, att = att }
			end,
			root = function(sg) return sg.Screen end,
			groups = function(sg) local w = sg.Screen.Window return { Tabs = w.Tabs, Close = w.Close, List = w.List, Info = w.Info } end,
			info = function(h, sg)
				local st = h.br:Invoke("Inspect")
				local s, o = sg.Screen, sg.AbsolutePosition
				local W = sg.AbsoluteSize.X
				-- the drawn content's margins (tabs, X, list, info)
				local x0, x1 = math.huge, -math.huge
				for _, part in { s.Window.Tabs, s.Window.Close, s.Window.List, s.Window.Info } do
					x0 = math.min(x0, part.AbsolutePosition.X - o.X)
					x1 = math.max(x1, part.AbsolutePosition.X - o.X + part.AbsoluteSize.X)
				end
				return string.format("mode %s scale %.3f content L %.0f R %.0f | tabs y %.0f | status %s", tostring(st.Mode), tonumber(st.Scale) or -1, x0, W - x1,
					s.Window.Tabs.AbsolutePosition.Y - o.Y, s.Board.ServerStatus.Visible and M.rect(s.Board.ServerStatus, o) or "hidden")
			end,
			destroy = function(h) h.att:Destroy() h.s:Destroy() h.app.Settings:Destroy() h.canvas:Destroy() end,
			offOk = function(e) return e.path:find("Squares") ~= nil end,
		}
	end

	-- 3. WEAPONS / Loadout: the binder's own _mode (Phone / Tablet / Console; PC = auto Desktop / Wide)
	do
		local LC = C.Controllers.LobbyController
		local Dispatcher = R(LC.Screens.WeaponsScreen)
		local Config = RS.Shared.Config
		local weapons = R(Config.WeaponConfig).Weapons
		local ctx = { Catalog = R(Config.ItemCatalog).Items, Skins = R(Config.ItemCatalog).Skins, Weapons = weapons,
			Stats = { Weapons = weapons, Subs = R(Config.SubWeaponConfig).Subs, HeadMultiplier = 1.75, MaxInk = 100 },
			WeaponStats = R(LC.WeaponStats), Passives = R(Config.PassiveConfig), Rarity = R(Config.Rarity), Crates = R(Config.CrateConfig).ById,
			Bundles = R(Config.BundleCatalog).Bundles, SpecialConfig = R(Config.SpecialConfig) }
		S.Loadout = {
			src = UI.WeaponsScreen, safeMode = "safe", tag = "Loadout",
			bind = function(sg, sz)
				noScaler(sg)
				local loadouts = {}
				for i = 1, 4 do loadouts[i] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} } end
				local data = { Coins = 2600, Owned = { InkAK = { Default = true }, InkShotgun = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } },
					Loadouts = loadouts, Selected = 1, WeaponKills = { InkAK = 38 }, Passives = {}, Seen = {}, SkinByGun = {}, Favorites = {} }
				local view = { Data = data, Loadout = loadouts[1], Purchase = { Phase = "Idle" } }
				local actions = {}
				for _, n in { "MarkSeen", "Bundle", "Soon", "Preview", "Back", "SetPassives", "Equip", "SelectLoadout", "WearSkin", "Favorite", "Buy" } do actions[n] = function() end end
				local b = Dispatcher.new(sg, ctx, actions)
				b:_mode(({ Phone = "Phone", Tablet = "Tablet", Console = "Console" })[sz.dev])
				b:Refresh(view)
				b:SetCurrency(2600, 0)
				b:PlayIntro()
				for _ = 1, 50 do b:Step(0.05) end
				local att = attach(sg)
				b:Step(0.05)
				return { b = b, att = att }
			end,
			root = function(sg) return sg.Screen end,
			groups = function(sg)
				local bd = sg.Screen.Board
				return { Close = bd.CloseBtn, Tabs = bd.Tabs, Slots = bd.Slots, List = bd.List, Info = bd.Info, Status = bd.Status, Heading = bd.Heading, Bar = bd.Bar, Preview = bd.PreviewBtn }
			end,
			info = function(h, sg)
				local bd = sg.Screen.Board
				local c = M.centre(bd, sg.AbsolutePosition, sg.AbsoluteSize.X, sg.AbsoluteSize.Y)
				return string.format("mode %s board %s dx %.0f dy %.0f", tostring(h.b:Inspect().Mode), M.rect(bd, sg.AbsolutePosition), c.dx, c.dy)
			end,
			destroy = function(h) h.att:Destroy() pcall(function() h.b:Destroy() end) end,
			offOk = function(e) return e.path:find("Scrim") ~= nil end,
			overOk = function(a, b) return (a == "Slots" and b == "Tabs") or (a == "Tabs" and b == "Slots") end, -- the selected slot's outline touches tab 1 (design, every size)
		}
	end

	-- 4. INVENTORY (Look Tabs): SetDevice Touch / Gamepad / Mouse
	do
		local Binder = R(C.Controllers.InventoryController.InventoryScreenTabs)
		local function fakeState()
			return { Crates = { KoiCrate = 7, CosmicVault = 12, NeonArcade = 3, StreetPaint = 1 }, Consumables = { XpBoost = 2 }, Boosts = {}, Now = 1800000000,
				Coins = 143879, Gems = 25, OwnedSkins = {}, New = {}, Busy = false, Skins = {}, SkinByGun = {}, Titles = { FreshInk = true, FrostGlint = true, ToxicOoze = true },
				EquippedTitle = "FreshInk", Seen = {} }
		end
		local DEV = { Phone = "Touch", Tablet = "Touch", Console = "Gamepad", PC = "Mouse" }
		S.Inventory = {
			src = UI.InventoryScreen, safeMode = "safe", tag = "Inventory",
			bind = function(sg, sz)
				for _, c in sg:GetChildren() do if c.Name ~= "Tabs" and c:IsA("GuiObject") then c:Destroy() end end
				noScaler(sg)
				sg.Tabs.Visible = false
				local actions = {}
				for _, n in { "Back", "Open", "Use", "Seen", "Equip", "Unequip", "Inspect", "Shop", "MarkNew" } do actions[n] = function() end end
				local b = Binder.bind(sg, actions)
				b:SetDevice(DEV[sz.dev])
				b:SetState(fakeState())
				b:PlayEntrance()
				for _ = 1, 70 do b:Step(1 / 60) end
				local att = attach(sg)
				b:Step(1 / 60)
				return { b = b, att = att }
			end,
			root = function(sg) return sg.Tabs end,
			groups = function(sg)
				local bd = sg.Tabs.Board
				local g = {}
				for _, n in { "Stage", "Header", "Close", "TabBar", "Grid", "Info", "Action", "Amounts", "Wallet" } do g[n] = bd[n] end
				return g
			end,
			info = function(h, sg)
				local i = h.b:Inspect()
				local c = M.centre(sg.Tabs.Board, sg.AbsolutePosition, sg.AbsoluteSize.X, sg.AbsoluteSize.Y)
				return string.format("mode %s fit %.3f board dx %.0f dy %.0f", tostring(i.Mode), tonumber(i.Fit) or -1, c.dx, c.dy)
			end,
			destroy = function(h) h.att:Destroy() pcall(function() h.b:Reset() h.b:Destroy() end) end,
			offOk = function(e) return e.path:find("Scrim") ~= nil or e.path:find("Stage") ~= nil end,
			overOk = function(a, b) return a == "Stage" or b == "Stage" end,
		}
	end

	-- 5. Shop (ShopNew + the Pack View): ctx Device Phone / Tablet / Gamepad / MouseKeyboard
	do
		local ShopNew = R(C.Controllers.LobbyController.Screens.ShopNew)
		local SKINS = { { "InkAK", "InkAK_Wildstyle", "Legendary", "Wildstyle", 2267 }, { "InkRPG", "InkRPG_InkWash", "Common", "Ink Wash", 752 },
			{ "InkSniper", "InkSniper_CheckerTag", "Uncommon", "Checker Tag", 1005 }, { "InkRPG", "InkRPG_HazardTape", "Rare", "Hazard Tape", 1409 },
			{ "InkSniper", "InkSniper_GoldenCarp", "Epic", "Golden Carp", 1762 }, { "InkAK", "InkAK_KoiPond", "Legendary", "Koi Pond", 2267 } }
		local function view()
			local deals = { { Key = "Featured", Kind = "Bundle", Id = "TestBundle", Name = "Koi Bundle", Title = "KOI BUNDLE", Rarity = "Legendary", Wide = true,
				Items = { { ItemId = "InkAK", SkinId = "InkAK_Koi", Name = "KOI AK" }, { ItemId = "InkPistol", SkinId = "InkPistol_Koi", Name = "KOI PISTOL" } },
				Stock = { Total = 1000, Left = 327 }, Price = { Text = "799", State = "Buy", Currency = "Robux" } } }
			for i, s in SKINS do
				table.insert(deals, { Key = "Skin" .. i, Kind = "Skin", Id = "Skin:" .. s[2], Name = s[4], Rarity = s[3], Wide = false,
					Item = { WeaponId = s[1], SkinId = s[2] }, Price = { Text = tostring(s[5]), State = "Buy", Currency = "Gems", Gems = s[5] } })
			end
			local function packs(prefix, kind)
				local list = {}
				for i = 1, 5 do table.insert(list, { Key = prefix .. i, Kind = kind, Id = prefix .. i, Name = "Pack " .. i, Rarity = "Rare", Wide = false,
					Item = { Pile = (if kind == "CoinPack" then "Coin" else "Gem") .. i }, Price = { Text = "99", State = "Buy", Currency = "Robux" } }) end
				return list
			end
			return { Version = 3, Day = 1, Gems = 5170, Coins = 0, Badge = 0, Sections = {
				{ Id = "Deals", Title = "Daily Deals", Cards = deals },
				{ Id = "Offers", Title = "Crates & Boosts", Cards = { { Key = "Offer1", Kind = "Offer", Id = "NeonArcade", Name = "Neon Arcade", Rarity = "Rare", Wide = false, Item = { Template = "NeonArcade" }, Price = { Text = "300", State = "Buy", Currency = "Gems" } } } },
				{ Id = "GemPacks", Title = "Gem Packs", Cards = packs("GemPack", "GemPack") },
				{ Id = "CoinPacks", Title = "Coin Packs", Cards = packs("CoinPack", "CoinPack") } } }
		end
		local DEV = { Phone = "Phone", Tablet = "Tablet", Console = "Gamepad", PC = "MouseKeyboard" }
		local function mk(pack)
			return {
				src = UI.WeaponShopScreen, safeMode = "safe", tag = pack and "ShopPack" or "Shop",
				bind = function(sg, sz)
					noScaler(sg)
					local b = ShopNew.new(sg, { ShopController = false, Device = DEV[sz.dev] }, { Back = function() end })
					local function rec() return function() return nil end end
					b:SetActions({ OnBuy = rec(), OnInspect = rec(), OnPlus = rec(), OnBack = function() return false end, OnConfirm = rec(), OnToastAction = rec() })
					b:SetShop(view())
					b:Open({})
					b:PlayIntro()
					for _ = 1, 120 do b:Step(1 / 60) end
					if pack then
						local card
						for _, v in b do
							if type(v) == "table" then
								for _, c in v do if type(c) == "table" and type(c.Data) == "table" and c.Data.Kind == "Bundle" then card = c break end end
							end
							if card then break end
						end
						if card then pcall(function() b:_openView(card, "Pack") end) end
						for _ = 1, 90 do b:Step(1 / 60) end
					end
					local att = attach(sg)
					b:Step(1 / 60)
					return { b = b, att = att }
				end,
				root = function(sg) return sg.Screen end,
				groups = function(sg)
					local bd = sg.Screen.Board
					local g = {}
					for _, c in bd.Fixed:GetChildren() do if c:IsA("GuiObject") and c.Name ~= "Glyphs" then g["Fixed." .. c.Name] = c end end
					if pack then g.Detail = bd.Detail else g.Page = bd.Page end
					return g
				end,
				info = function(h, sg)
					local i = h.b:Inspect()
					local bd = sg.Screen.Board
					local c = M.centre(bd, sg.AbsolutePosition, sg.AbsoluteSize.X, sg.AbsoluteSize.Y)
					local t = bd.Page:FindFirstChild("PhoneTitle")
					return string.format("mode %s fit %.3f dx %.0f dy %.0f title %s", tostring(i.Mode), bd.Fit.Scale, c.dx, c.dy, t and t.Visible and M.rect(t, sg.AbsolutePosition) or "-")
				end,
				destroy = function(h) h.att:Destroy() pcall(function() h.b:Destroy() end) end,
				-- the phone's one sideways card row runs past the right edge (it scrolls: D15); the tablet page scrolls down
				offOk = function(e) return e.path:find("Page.Content.Card_") ~= nil or e.path:find("Section_Offers") ~= nil end,
			}
		end
		S.Shop, S.ShopPack = mk(false), mk(true)
	end

	-- 6. SELECT A MODE (Version SelectAMode): SetDevice Phone / Tablet / Console / PC, a party of 3
	do
		local Bind = R(C.Controllers.GamemodesController.SelectAMode)
		S.Modes = {
			src = UI.GamemodesScreen, safeMode = "safe", tag = "Modes",
			bind = function(sg, sz)
				noScaler(sg)
				local actions = { Queue = function() end, Cancel = function() end, Join = function() end, Soon = function() end, Back = function() end }
				local env = { Party = function() return { Members = { { UserId = 1, Leader = true } }, InParty = false, IsLeader = true } end, UserId = function() return 1 end,
					Soon = function() return { show = function() end } end, OpenParty = function() return true end }
				local b = Bind.bind(sg, actions, env)
				b:SetDevice(({ Phone = "Phone", Tablet = "Tablet", Console = "Console", PC = "PC" })[sz.dev])
				b:SetParty({ { UserId = 1, Leader = true }, { UserId = 2 }, { UserId = 3 } }, 1)
				b:Reset()
				b:Prepare()
				b:PlayEntrance()
				for _ = 1, 80 do b:Step(1 / 60, 1000) end
				local att = attach(sg)
				b:Step(1 / 60, 1000)
				return { b = b, att = att }
			end,
			root = function(sg) return sg.Screen end,
			groups = function(sg)
				local s = sg.Screen
				local g = { Party = s.Party }
				for _, c in s.Board.Content:GetChildren() do if c:IsA("GuiObject") then g["Content." .. c.Name] = c end end
				return g
			end,
			info = function(h, sg)
				local ct = sg.Screen.Board.Content
				local c = M.centre(ct, sg.AbsolutePosition, sg.AbsoluteSize.X, sg.AbsoluteSize.Y)
				return string.format("dev %s content dx %.0f dy %.0f party %s", tostring(h.b:Inspect().Device), c.dx, c.dy, M.rect(sg.Screen.Party, sg.AbsolutePosition))
			end,
			destroy = function(h) h.att:Destroy() pcall(function() h.b:Destroy() end) end,
		}
	end
	LSP.Specs = S
	return S
end

return LSP
