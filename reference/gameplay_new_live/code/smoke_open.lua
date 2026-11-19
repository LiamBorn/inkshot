--!nocheck
-- GameplayNew Edit-mode preview (2026-10-14): a copy of the GameplayNew template (the draft, or the live one after the
-- swap) in StarterGui as "GameplayNewPreview" (Archivable false, DisplayOrder 1000, enabled), bound by GameplayScreen +
-- GameplayNew to a fake 5 v 5 round and stepped a few seconds, for screen_capture. preview_close.lua removes it.
-- _G is nil in execute_luau: state rides on the preview's attributes.
local SG = game:GetService("StarterGui")
local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local old = SG:FindFirstChild("GameplayNewPreview")
if old then old:Destroy() end
local UI = SG.UI
local src = UI:FindFirstChild("GameplayHUDScreen")
if not (src and src:GetAttribute("Layout") == "GameplayNew") then
	src = UI.Drafts:FindFirstChild("GameplayHUDScreen_GameplayNew")
end
assert(src, "no GameplayNew template")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fresh = F.new()
local MH = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local GameplayNew = fresh:Require(MH.Screens.GameplayNew)
local GameplayScreen = fresh:Require(MH.Screens.GameplayScreen)
local Store = fresh:Require(MH.Store)
local Keys = require(RS.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes

local gui = src:Clone()
gui.Name = "GameplayNewPreview"
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
for _, d in gui:GetDescendants() do
	if d:IsA("LuaSourceContainer") then d:Destroy() end
end
gui.Parent = SG

local store = Store.new()
store:SetTeam(1, "Lime", Color3.fromRGB(174, 238, 34))
store:SetTeam(2, "Magenta", Color3.fromRGB(255, 71, 231))
local avatars = { 1, 156, 261, 1000, 2000, 3000, 4000, 5000, 6000, 7000 }
local kills = { 31, 22, 24, 27, 18, 15, 12, 9, 7, 4 }
for id = 1, 10 do
	store:ApplyAttribute(id, ATTR.DisplayName, ({ "LiamBorn", "Salty_Alt", "cosmicfox", "Yeti_og", "levi", "rainBanana16", "matt766", "theRealSanti", "redmoon", "wild_spark" })[id])
	store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	store:ApplyAttribute(id, ATTR.Kills, kills[id])
	store:ApplyAttribute(id, ATTR.Deaths, 3)
	store:ApplyAttribute(id, ATTR.AvatarUserId, avatars[id])
	store:ApplyAttribute(id, ATTR.HP, if id == 4 then 90 else 200)
	store:ApplyAttribute(id, ATTR.MaxHP, 200)
end
store:ApplyAttribute(6, ATTR.Alive, false)
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
for name, value in {
	[ATTR.HP] = tonumber(gui:GetAttribute("PreviewHp")) or 128,
	[ATTR.Ink] = 62,
	[ATTR.MaxInk] = 100,
	[ATTR.ActiveSlot] = 1,
	[ATTR.WeaponPrimary] = "InkAK",
	[ATTR.WeaponSecondary] = "InkPistol",
	[ATTR.WeaponUtility] = "InkGrenade",
	[ATTR.SpecialCharge] = 0.62,
} do
	store:ApplyAttribute(1, name, value)
end
local now = WS:GetServerTimeNow()
store:OnMatchState({ MatchId = "p1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 87.4, Overtime = false, Data = { ScoreLimit = 100 } })
store:OnScores({ MatchId = "p1", Hidden = false, Teams = { { Id = 1, Score = 92 }, { Id = 2, Score = 77 } }, Combatants = {} })

local screen = GameplayScreen.new({ Gui = gui, Store = store })
local hud = GameplayNew.new({ Gui = gui, Store = store })
local errors = {}
for step = 1, 90 do
	local frame = { Dt = 1 / 30, Now = step / 30, ServerNow = WS:GetServerTimeNow(), Device = "KeyboardMouse", Camera = WS.CurrentCamera }
	local ok, err = pcall(screen.Step, screen, frame)
	if not ok then errors[#errors + 1] = "GameplayScreen: " .. tostring(err) break end
	if hud then
		ok, err = pcall(hud.Step, hud, frame, { Visible = true, MapOpen = false, BoardOpen = false })
		if not ok then errors[#errors + 1] = "GameplayNew: " .. tostring(err) break end
	end
end
local images = {}
for _, d in gui:GetDescendants() do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
		table.insert(images, d)
	end
end
-- (smoke: no preload)
local view = hud and hud:Inspect() or {}
local H = game:GetService("HttpService")
local function plain(v, depth)
	depth = depth or 0
	if typeof(v) == "table" then
		if depth > 3 then return "{..}" end
		local t = {}
		for k, x in v do t[tostring(k)] = plain(x, depth + 1) end
		return t
	elseif typeof(v) == "Color3" then return v:ToHex()
	elseif typeof(v) == "Instance" then return v:GetFullName()
	elseif type(v) == "number" or type(v) == "string" or type(v) == "boolean" then return v end
	return tostring(v)
end
local okJson, json = pcall(H.JSONEncode, H, plain(view))
if gui:GetAttribute("SmokeJson") ~= false then return "errors=" .. #errors .. " " .. table.concat(errors, " ; ") .. " | " .. (okJson and json or tostring(json)) end
return string.format("preview up: GameplayNew=%s errors=%d %s | score %s-%s time %s mode %s %s | hp %.2f | weapon %s | cards %s",
	tostring(hud ~= nil), #errors, table.concat(errors, " ; "), tostring(view.Score and view.Score[1]), tostring(view.Score and view.Score[2]),
	tostring(view.Time), tostring(view.Mode), tostring(view.Size), view.Hp or -1, tostring(view.WeaponName),
	(function() local n = 0 for _ in pairs(view.Cards or {}) do n += 1 end return tostring(n) end)())
