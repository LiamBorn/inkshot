--[[
	preview_round.lua — the Edit-mode visual check of piece E (round): a temporary, non-Archivable copy of the FinalV5
	draft in StarterGui (Folder "RoundPreview_E"), driven by the real modules through FreshRequire on a fixed clock, kept in
	_G.RoundPreviewE between calls. Call with MODE = "build" | "won" | "lost" | "point" | "hit" | "feed" | "remove".
	ALWAYS run "remove" afterwards.
]]
local MODE = "build"

local StarterGui = game:GetService("StarterGui")
local P = _G.RoundPreviewE
if MODE == "remove" then
	local folder = StarterGui:FindFirstChild("RoundPreview_E")
	if folder then
		folder:Destroy()
	end
	_G.RoundPreviewE = nil
	return "removed"
end
if MODE == "build" then
	local old = StarterGui:FindFirstChild("RoundPreview_E")
	if old then
		old:Destroy()
	end
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local fr = F.new()
	local MH = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
	local Keys = fr:Require(game.ReplicatedStorage.Shared.Types.Keys)
	local Store = fr:Require(MH.Store)
	local Roster = fr:Require(MH.Screens.GameplayHUDNew.Final.Roster)
	local Goo = fr:Require(MH.Screens.GameplayHUDNew.Final.Goo)
	local Ui = fr:Require(MH.Ui)
	local KillBarModel = fr:Require(MH.Models.KillBarModel)
	local StripFeed = fr:Require(MH.Screens.GameplayScreen.StripFeed)
	local HitInk = fr:Require(MH.Screens.GameplayScreen.HitInk)
	local UiScale = fr:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiScale)
	local ATTR = Keys.CombatantAttributes
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	local names = { "LiamBorn", "Ottolu12", "Eva_cookie24", "bot_jeams" }
	for id = 1, 4 do
		store:ApplyAttribute(id, ATTR.DisplayName, names[id])
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, 5 - id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:OnMatchState({ MatchId = "duel", Phase = "Playing", ModeId = "Duel", Data = { ScoreLimit = 3 } })
	local folder = Instance.new("Folder")
	folder.Name = "RoundPreview_E"
	folder.Archivable = false
	local gui = StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5:Clone()
	gui.Name = "RoundPreview"
	gui.Enabled = true
	gui.DisplayOrder = 90
	gui.Parent = folder
	folder.Parent = StarterGui
	local root = gui.Screen
	local roster = Roster.new({ Root = root, Gui = gui, Store = store, Goo = Goo, Lib = { Ui = Ui, KillBarModel = KillBarModel } })
	local feed = StripFeed.new({ Feed = root.KillFeed, Gui = gui, Store = store, Root = root })
	local hit = HitInk.new(root.EnemyInkBorder)
	P = { gui = gui, root = root, store = store, roster = roster, feed = feed, hit = hit, T = 0, UiScale = UiScale }
	_G.RoundPreviewE = P
	-- strokes at this viewport's scale (as the template's Scaler does in game)
	local factor = UiScale.FactorOf(gui)
	UiScale.ApplyAll(gui, factor)
	-- the feed: four rows at rest (the board's lines: yours yellow)
	local function line(id, k, v)
		return { Id = id, CreatedAt = -100, KillerId = k, KillerName = names[k], KillerTeam = if k % 2 == 1 then 1 else 2, HasKiller = true, VictimId = v, VictimName = names[v], VictimTeam = if v % 2 == 1 then 1 else 2, IconKind = "Weapon", Pictogram = "Skull", Mine = k == 1 or v == 1 }
	end
	feed:Layout({ line(1, 3, 2), line(2, 1, 4), line(3, 3, 2), line(4, 1, 3) }, 0, false)
end
local function step(to)
	while P.T < to - 1e-9 do
		local d = math.min(1 / 60, to - P.T)
		P.T += d
		P.roster:Step({ Dt = d, Now = P.T, ServerNow = P.T, Device = "KeyboardMouse" }, { MapOpen = false }, nil)
		P.feed:Step(P.T, d, false, false)
		P.hit:Step({ Now = P.T, InInk = false, BorderAlpha = 0, MapOpen = false, Reduced = false, Ink = Color3.new(1, 0, 1) })
	end
end
if MODE == "build" then
	step(2)
	return "built; T=" .. P.T
end
local function banner(id, text, data)
	data.Id = id
	data.Text = text
	P.roster:OnEvent("Notify", { Kind = "Banner", Text = text, Data = data }, P.T)
end
if MODE == "won" or MODE == "lost" then
	banner("RoundOver", "ROUND OVER!", { Round = 2, WinnerTeamId = if MODE == "won" then 1 else 2, Reason = "Elimination" })
	step(P.T + 0.2)
	return MODE .. " at +0.2 s"
elseif MODE == "point" then
	P.store:OnScores({ Teams = { { Id = 1, Score = 2 }, { Id = 2, Score = 1 } }, Combatants = {} })
	banner("RoundStart", "ROUND 4", { Round = 4, Duration = 60 })
	step(P.T + 0.6)
	return "point at +0.6 s"
elseif MODE == "hit" then
	P.hit:Flash(P.T)
	step(P.T + 0.1)
	return "hit flash at +0.1 s (held)"
elseif MODE == "feed" then
	local line = { Id = 9, CreatedAt = P.T, KillerId = 1, KillerName = "LiamBorn", KillerTeam = 1, HasKiller = true, VictimId = 2, VictimName = "Ottolu12", VictimTeam = 2, IconKind = "Weapon", Pictogram = "Skull", Mine = true }
	P.feed:Layout({ { Id = 2 }, { Id = 3 }, { Id = 4 }, line }, P.T, true)
	step(P.T + 0.15)
	return "feed: a new row half way in"
end
return "?"
