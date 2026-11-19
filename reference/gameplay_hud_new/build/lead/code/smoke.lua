-- GameplayHUDNew smoke test (Edit mode, FreshRequire): binds the new binder AND the binders that share the template
-- (GameplayScreen, HudCallouts, DamageArcs, HudKeycaps) to a script-free copy of Drafts.GameplayHUDScreen_HUDNew in
-- ServerStorage, drives a fake 5 v 5 round through every flow, prints Inspect(), then destroys everything.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SG = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local F = loadstring(SS.DevTools.FreshRequire.Source)().new()
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local MH = C.UIController.MatchHud
local Keys = F:Require(RS.Shared.Types.Keys)
local Store = F:Require(MH.Store)
local HudNew = F:Require(MH.Screens.GameplayHUDNew)
local GameplayScreen = F:Require(MH.Screens.GameplayScreen)
local HudCallouts = F:Require(MH.Screens.HudCallouts)
local DamageArcs = F:Require(MH.Screens.DamageArcs)
local HudKeycaps = F:Require(MH.HudKeycaps)
local ScreenCloner = F:Require(C.UiScreens.ScreenCloner)
local Ui = F:Require(MH.Ui)
local ATTR = Keys.CombatantAttributes
local function HttpServiceJSON(v)
	local okJ, j = pcall(function()
		return game:GetService("HttpService"):JSONEncode(v)
	end)
	return if okJ then j else tostring(v)
end

local out = {}
local function log(s)
	table.insert(out, s)
end
local src = SG.UI.Drafts:FindFirstChild("GameplayHUDScreen_HUDNew") or SG.UI:FindFirstChild("GameplayHUDScreen")
local host = Instance.new("Folder")
host.Name = "HudNewSmoke"
host.Parent = SS
local ok, err = pcall(function()
	local gui = ScreenCloner.CloneScreen(src, host)
	local root = gui:FindFirstChild("Screen")
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, if id == 1 then 4 else 20 - id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
	end
	store:ApplyAttribute(3, ATTR.Alive, false)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.HP] = 128, [ATTR.Ink] = 62, [ATTR.ActiveSlot] = 1, [ATTR.WeaponPrimary] = "InkShotgun",
		[ATTR.WeaponSecondary] = "InkPistol", [ATTR.WeaponUtility] = "InkGrenade", [ATTR.SpecialId] = "TidalSlam",
		[ATTR.SpecialReady] = true, [ATTR.SpecialCharge] = 1,
	} do
		store:ApplyAttribute(1, name, value)
	end
	local now0 = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now0 + 8.4, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 70 }, { Id = 2, Score = 75 } }, Combatants = {} })
	local calls = {}
	local actions = setmetatable({}, { __index = function(_, k)
		return function(...)
			table.insert(calls, k .. "(" .. table.concat({ ... }, ",") .. ")")
		end
	end })
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions })
	assert(hud, "GameplayHUDNew.new returned nil on the draft")
	local gs = GameplayScreen.new({ Gui = gui, Store = store, SwitchSlot = function() end, Lobby = function() end })
	local callouts = HudCallouts.new(root)
	local arcs = DamageArcs.new(root, { Indicator = Ui.image(root, "IncomingShot.Indicator") })
	local caps = HudKeycaps.new(root, { Clock = function() return 0 end })
	log("bound: hud " .. tostring(hud ~= nil) .. ", GameplayScreen " .. tostring(gs ~= nil) .. ", callouts " .. tostring(callouts ~= nil) .. ", arcs " .. tostring(arcs ~= nil) .. ", keycaps " .. tostring(caps ~= nil))
	local t = 0
	local function step(n, device)
		for _ = 1, n do
			t += 1 / 60
			local fr = { Dt = 1 / 60, Now = t, ServerNow = Workspace:GetServerTimeNow() + (t - 0), Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }
			if gs ~= nil then
				local okGs, e = pcall(gs.Step, gs, fr)
				if not okGs then
					log("GameplayScreen:Step ERROR " .. tostring(e))
					gs = nil
				end
			end
			hud:Step(fr, { Visible = true, MapOpen = false, BoardOpen = false })
		end
	end
	step(30)
	local i = hud:Inspect()
	log(string.format("first: time %s clock %s cards %d slots %d abilities %d keys %d", i.Time, tostring(i.ClockColor), i.CardCount, i.SlotCount, i.AbilityCount, i.KeyCount))
	local shown = {}
	for name, c in i.Cards or {} do
		table.insert(shown, name .. "=" .. tostring(c.Rank) .. "/" .. tostring(c.Kills) .. (c.Local and "L" or "") .. (c.Grey > 0.5 and "x" or ""))
	end
	table.sort(shown)
	log("cards: " .. table.concat(shown, " "))
	log("points: " .. HttpServiceJSON(i.Points) .. " leading " .. tostring(i.Leading))
	log("slots: held " .. tostring(i.Slots.Held) .. " sizes " .. table.concat(i.Slots.Sizes, "/") .. " name " .. i.Slots.Name .. " tier " .. i.Slots.Tier)
	-- switch to slot 3 (RPG utility? no: grenade) and let the spring settle
	store:ApplyAttribute(1, ATTR.ActiveSlot, 3)
	step(30)
	i = hud:Inspect()
	log("after switch: held " .. tostring(i.Slots.Held) .. " sizes " .. table.concat(i.Slots.Sizes, "/") .. " name " .. i.Slots.Name .. " tier " .. i.Slots.Tier)
	local s3 = root.GunSlots.Slot3
	local s2 = root.GunSlots.Slot2
	log(string.format("Slot3 size %.4f,%.4f pos %.4f,%.4f | Slot2 size %.4f pos %.4f | Num3 pos %.4f,%.4f", s3.Size.X.Scale, s3.Size.Y.Scale, s3.Position.X.Scale, s3.Position.Y.Scale, s2.Size.X.Scale, s2.Position.X.Scale, root.GunSlots.Numbers.Num3.Position.X.Scale, root.GunSlots.Numbers.Num3.Position.Y.Scale))
	-- an RPG utility -> legendary name
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkRPG")
	step(20)
	i = hud:Inspect()
	log("rpg: name " .. i.Slots.Name .. " tier " .. i.Slots.Tier .. " | G item " .. tostring(i.Abilities.G.Item) .. " tier " .. i.Abilities.G.Tier)
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
	-- the special used: a 10 s lock; the grenade thrown: 10 s
	local sn = Workspace:GetServerTimeNow()
	store:ApplyAttribute(1, ATTR.SpecialLockedUntil, sn + 10 + t)
	store:ApplyAttribute(1, "GrenadeLockedUntil", sn + 6 + t)
	step(15)
	i = hud:Inspect()
	log(string.format("cooling: X %s count %s level %.2f | G %s count %s level %.2f | Z soon %s count %s", tostring(i.Abilities.X.Locked), i.Abilities.X.Count, i.Abilities.X.Level, tostring(i.Abilities.G.Locked), i.Abilities.G.Count, i.Abilities.G.Level, tostring(i.Abilities.Z.Soon), i.Abilities.Z.Count))
	hud:Refused("X", t)
	hud:Refused("Z", t)
	step(5)
	-- coins + a score
	hud:OnReward({ { Kind = "Splat", Amount = 5 }, { Kind = "Headshot", Amount = 3 } }, t)
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 80 }, { Id = 2, Score = 75 } }, Combatants = {} })
	step(10)
	i = hud:Inspect()
	log("coins: " .. table.concat(i.Coins or {}, " | ") .. " | points " .. HttpServiceJSON(i.Points) .. " leading " .. tostring(i.Leading))
	-- the viewer hurt
	store:ApplyAttribute(1, ATTR.HP, 40)
	step(40)
	i = hud:Inspect()
	log(string.format("hp: %.2f shown %.2f trail %.2f low %s", i.Hp.Fraction, i.Hp.Shown, i.Hp.Trail, tostring(i.Hp.Low)))
	log("keys: " .. HttpServiceJSON(i.Keys) .. " | version " .. tostring(i.Version))
	-- touch + gamepad
	step(3, "Touch")
	log("touch: GunSlots " .. tostring(root.GunSlots.Position) .. " Abilities " .. tostring(root.Abilities.Position) .. " WeaponName visible " .. tostring(root.GunSlots.WeaponName.Visible))
	step(3, "Gamepad")
	i = hud:Inspect()
	log("pad keys: " .. HttpServiceJSON(i.Keys))
	-- every button
	for _, path in { "GunSlots.Slot2", "Abilities.AbilityX", "Abilities.AbilityG", "Abilities.AbilityZ", "KeyBar.BoardBtn", "KeyBar.MeleeBtn", "KeyBar.EmoteBtn", "KeyBar.MenuBtn" } do
		local b = Ui.find(root, path)
		if b and b:IsA("GuiButton") then
			pcall(function()
				Ui.Fx.Activate(b)
			end)
		else
			log("not a button: " .. path)
		end
	end
	task.wait()
	log("clicks: " .. table.concat(calls, " "))
	-- runtime parts gone after Destroy
	hud:Destroy()
	local left = 0
	for _, d in gui:GetDescendants() do
		if d:GetAttribute("HudNewRuntime") then
			left += 1
		end
	end
	log("runtime parts after Destroy: " .. left)
	if gs then
		gs:Destroy()
	end
	if callouts and callouts.Destroy then
		callouts:Destroy()
	end
	if arcs and arcs.Destroy then
		arcs:Destroy()
	end
	if caps and caps.Destroy then
		caps:Destroy()
	end
end)
host:Destroy()
if not ok then
	log("ERROR " .. tostring(err))
end
return table.concat(out, "\n")
