# audit-hud-ui round 5 (ROUND5.md "audit-hud-ui" 1; the lead 22:2xZ): client_ui_hud#62, behind a switch, default OFF.
# What the code says (2026-11-13): with the Ink RPG on G there is no throwable, so a G press picks the RPG's slot
# (SubSpecialController: SelectSlot(UTILITY_SLOT)); Arsenal.Switch and WeaponService's switch have no cooldown check (the
# RPG's cooldown only stops its shots: Arsenal.CheckFire "Cooldown"). So the key hook's InkRPG exception is right (that press
# is never refused), while a TAP on the G slot (and a click on the G hint) refuses it during the cooldown; and a refused
# click on the G hint shakes only the hint, silently, where the slot's refusal shakes red with the error sound.
# GameplayHUDNew.SameGPress = true: one answer per G press on every path (the RPG's goes through; the hint's refusal is the
# slot's). false (default) = today, byte-for-byte the same paths. Exact unique swaps on the live sources (= after/ copies).
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

P = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew"
G, T = P, P + ".Trythis"
EDITS = {}
EDITS[G] = (957657885, [
# the switch
("""GameplayHUDNew.TouchAbilities = UDim2.fromScale(0.5, 0.79)
""",
"""GameplayHUDNew.TouchAbilities = UDim2.fromScale(0.5, 0.79)
-- (2026-11-13, audit client_ui_hud#62; DECISIONS_OVERNIGHT R5-1) one answer to one G press, whichever way it comes (the G
-- key, a tap on the G slot, a click on the G hint). false (default) = today: a tap on the G slot is refused while the Ink
-- RPG cools although the G key picks the RPG then, and a refused click on the G hint shakes only the hint, silently.
-- true: the Ink RPG's G press is never refused (it picks the RPG's slot, as the key does: the cooldown stops only its
-- shots), and a refused click on the G hint is the G slot's refusal (the slot shakes red with the error sound, the hint
-- shakes with it)
GameplayHUDNew.SameGPress = false
"""),
# the API note
("""	  :Refused(key, now)      a press the cooldown refuses ("X" / "G" / "Z"): shake + red flash
""",
"""	  :Refused(key, now)      a press the cooldown refuses ("X" / "G" / "Z"): shake + red flash
	  :PressG(now)            (2026-11-13, #62) a G press on the HUD (the G slot's tap; with SameGPress the G hint's click)
"""),
# the G slot's tap
("""			elseif key == "G" then
				if ability.Locked then
					self:Refused("G", self._now)
				else
					act(self, "Grenade")
				end
			else""",
"""			elseif key == "G" then
				self:PressG(self._now) -- (2026-11-13, audit client_ui_hud#62) the same rule; the G hint's click shares it (SameGPress)
			else"""),
# the hint's way to the slot's press (Trythis ctx)
("""			Refuse = function()
				pcall(UiFx.PlaySound, UiFx.Sounds.Error)
			end,
			MapAndKeys = designFinal, -- (2026-10-21, FinalGameplayHUD)""",
"""			Refuse = function()
				pcall(UiFx.PlaySound, UiFx.Sounds.Error)
			end,
			-- (2026-11-13, audit client_ui_hud#62) with SameGPress the G hint's click is the G slot's press (true = handled)
			PressG = function(now: number): boolean
				if GameplayHUDNew.SameGPress ~= true or self._abilities.G == nil then
					return false
				end
				self:PressG(now)
				return true
			end,
			MapAndKeys = designFinal, -- (2026-10-21, FinalGameplayHUD)"""),
# PressG
("""function GameplayHUDNew.Refused(self: GameplayHUDNew, key: string, now: number?)
""",
"""-- (2026-11-13, audit client_ui_hud#62) a G press on the HUD: the G slot's tap and, with SameGPress, the G hint's click.
-- Refused while the slot is locked (with SameGPress not the Ink RPG's: its G press picks its slot, as the G key does),
-- else the Grenade action (MatchHud: a tap of G = a quick throw, or the RPG's slot)
function GameplayHUDNew.PressG(self: GameplayHUDNew, now: number?)
	local ability = self._abilities.G
	local rpgFree = GameplayHUDNew.SameGPress == true and ability ~= nil and ability.Item == "InkRPG"
	if ability ~= nil and ability.Locked and not rpgFree then
		self:Refused("G", now or self._now)
	else
		act(self, "Grenade")
	end
end

function GameplayHUDNew.Refused(self: GameplayHUDNew, key: string, now: number?)
"""),
])
EDITS[T] = (413383518, [
("""	Refuse: (() -> ())?, -- the error sound
""",
"""	Refuse: (() -> ())?, -- the error sound
	PressG: ((now: number) -> boolean)?, -- (2026-11-13, audit client_ui_hud#62) the G slot's press for the G hint (SameGPress)
"""),
("""	elseif hint.Name == "GrenadeBtn" then
		if self._cooling then
			self:Refused("G", now)
		else
			self._ctx.Act("Grenade")
		end""",
"""	elseif hint.Name == "GrenadeBtn" then
		-- (2026-11-13, audit client_ui_hud#62) GameplayHUDNew.SameGPress: the click is the G slot's own press (a refusal = the
		-- slot's: a red shake with the error sound, this hint shaking with it); without it (today) the hint's own rule below
		local pressG = self._ctx.PressG
		if pressG ~= nil and pressG(now) then
			return
		end
		if self._cooling then
			self:Refused("G", now)
		else
			self._ctx.Act("Grenade")
		end"""),
])

SPEC = r'''--!strict
-- Audit/Hud/GPress (2026-11-13, audit client_ui_hud#62; DECISIONS_OVERNIGHT R5-1): one answer to one G press, whichever
-- way it comes. With the Ink RPG on G a G press picks the RPG's slot (SubSpecialController; neither Arsenal.Switch nor the
-- server's switch checks the RPG's cooldown, which stops only its shots), so the G key is never refused for it. Today
-- (GameplayHUDNew.SameGPress = false, the default) a tap on the G slot still refuses it while it cools, and a refused click
-- on the G hint shakes only the hint, silently. SameGPress = true: the RPG's press goes through on every path, and a
-- refused click on the G hint is the G slot's refusal (the slot's red shake with the error sound, the hint with it).
-- The live GameplayHUDScreen template, a detached copy; the G key = a fake InputController.SubWeaponPressed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew)
local Store = require(MatchHudFolder.Store)
local Ui = require(MatchHudFolder.Ui)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes

-- 10 participants (5 v 5); the viewer is id 1 (team 1) with `utility` on G
local function world(utility: string): any
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.Ink] = 62,
		[ATTR.ActiveSlot] = 1,
		[ATTR.WeaponPrimary] = "InkShotgun",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = utility,
		[ATTR.SpecialId] = "TidalSlam",
		[ATTR.SpecialReady] = true,
		[ATTR.SpecialCharge] = 1,
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 60, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })
	return store
end

type Rig = { Host: Folder, Root: Instance, Store: any, Hud: any, Calls: { string }, Keys: { () -> () }, T: number, S0: number }
local function rig(utility: string): Rig?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if source == nil or not source:IsA("ScreenGui") or source:GetAttribute("Layout") ~= "GameplayHUDNew" then
		return nil
	end
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	local calls: { string } = {}
	local actions = setmetatable({}, {
		__index = function(_, name: string)
			return function()
				table.insert(calls, name)
			end
		end,
	})
	local keys: { () -> () } = {}
	local input = {
		SubWeaponPressed = {
			Connect = function(_self: any, fn: () -> ())
				table.insert(keys, fn)
				return { Disconnect = function() end }
			end,
		},
	}
	local store = world(utility)
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any, Input = input })
	if hud == nil then
		host:Destroy()
		return nil
	end
	return { Host = host, Root = gui:FindFirstChild("Screen") :: Instance, Store = store, Hud = hud, Calls = calls, Keys = keys, T = 0, S0 = Workspace:GetServerTimeNow() }
end
local function step(r: Rig, n: number)
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
	end
end
local function done(r: Rig)
	r.Hud:Destroy()
	r.Host:Destroy()
end
-- the G key (every SubWeaponPressed listener), a tap on the G slot, a click on the G hint
local function key(r: Rig)
	for _, fn in r.Keys do
		fn()
	end
end
local function tap(r: Rig, path: string)
	Ui.Fx.Activate(Ui.find(r.Root, path) :: GuiButton)
	task.wait()
end
-- the stamps the shakes read: the G slot's RefusedAt and the G hint's
local function stamps(r: Rig): (number, number)
	local slot = (r.Hud :: any)._abilities.G
	local hintAt = -math.huge
	local try = (r.Hud :: any)._try
	for _, hint in (if try ~= nil then try._hints else {}) :: { any } do
		if hint.Name == "GrenadeBtn" then
			hintAt = hint.RefusedAt
		end
	end
	return (if slot ~= nil then slot.RefusedAt else -math.huge), hintAt
end
local function cool(r: Rig, seconds: number)
	r.Store:ApplyAttribute(1, "GrenadeLockedUntil", r.S0 + r.T + seconds)
	step(r, 15)
end

return function(t: TestKit.Context)
	t.describe("one answer to one G press (audit client_ui_hud#62)", function()
		local function withSwitch(value: boolean, body: () -> ())
			local module = HudNew :: any
			local was = module.SameGPress
			module.SameGPress = value
			local ok, err = pcall(body)
			module.SameGPress = was
			if not ok then
				error(err, 0)
			end
		end

		t.it("today (SameGPress off): the RPG's G key goes through, a tap on the G slot refuses it, the hint's refusal is the hint's", function()
			t.expect((HudNew :: any).SameGPress).toBe(false) -- the default keeps today's answers
			withSwitch(false, function()
				local r = rig("InkRPG")
				if r == nil then
					t.fail("no GameplayHUDScreen template / binder")
					return
				end
				step(r, 10)
				cool(r, 6)
				local i = r.Hud:Inspect()
				t.expect(i.Abilities.G.Item).toBe("InkRPG")
				t.expect(i.Abilities.G.Locked).toBe(true)
				local slot0, hint0 = stamps(r)
				key(r) -- picks the RPG's slot: no refusal
				local slot1, hint1 = stamps(r)
				t.expect(slot1).toBe(slot0)
				t.expect(hint1).toBe(hint0)
				tap(r, "Abilities.AbilityG") -- refused
				local slot2 = stamps(r)
				t.expect(#r.Calls).toBe(0)
				t.expect(slot2 > slot1).toBe(true)
				step(r, 20)
				tap(r, "KeyBar.GrenadeBtn") -- refused: the hint shakes, the slot does not (no sound)
				local slot3, hint3 = stamps(r)
				t.expect(#r.Calls).toBe(0)
				t.expect(slot3).toBe(slot2)
				t.expect(hint3 > slot2).toBe(true)
				done(r)
			end)
		end)

		t.it("SameGPress on: the RPG's press goes through on every path; a refused grenade press is the slot's on every path", function()
			withSwitch(true, function()
				local r = rig("InkRPG")
				if r == nil then
					t.fail("no GameplayHUDScreen template / binder")
					return
				end
				step(r, 10)
				cool(r, 6)
				t.expect(r.Hud:Inspect().Abilities.G.Locked).toBe(true)
				local slot0, hint0 = stamps(r)
				key(r)
				tap(r, "Abilities.AbilityG")
				tap(r, "KeyBar.GrenadeBtn")
				local slot1, hint1 = stamps(r)
				t.expect(table.concat(r.Calls, " ")).toBe("Grenade Grenade") -- the slot and the hint: the RPG's slot, like the key
				t.expect(slot1).toBe(slot0)
				t.expect(hint1).toBe(hint0)
				-- a grenade (a throwable) on G, still cooling: every path refuses, the hint's click as the slot's
				table.clear(r.Calls)
				r.Store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
				step(r, 15)
				local i = r.Hud:Inspect()
				t.expect(i.Abilities.G.Item).toBe("InkGrenade")
				t.expect(i.Abilities.G.Locked).toBe(true)
				tap(r, "KeyBar.GrenadeBtn")
				local slot2, hint2 = stamps(r)
				t.expect(#r.Calls).toBe(0)
				t.expect(slot2 > slot1).toBe(true) -- the slot's refusal (its red shake; the error sound)
				t.expect(hint2).toBe(slot2) -- the hint shakes with it
				step(r, 20)
				key(r)
				local slot3 = stamps(r)
				t.expect(slot3 > slot2).toBe(true)
				step(r, 20)
				tap(r, "Abilities.AbilityG")
				local slot4 = stamps(r)
				t.expect(slot4 > slot3).toBe(true)
				t.expect(#r.Calls).toBe(0)
				done(r)
			end)
		end)
	end)
end
'''

plan = []
for path, (base_sum, swaps) in EDITS.items():
    src = open(os.path.join(HERE, "before", path + ".lua"), "rb").read()
    assert h(src) == base_sum, (path, h(src))
    text = src.decode("utf8")
    for old, new in swaps:
        assert text.count(old) == 1, (path, text.count(old), old[:70])
        text = text.replace(old, new)
    out = text.encode("utf8")
    open(os.path.join(HERE, "after", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base_sum, "After": h(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-60s %10d -> %10d  %6d -> %6d B" % (path[-60:], base_sum, h(out), len(src), len(out)))
spec = SPEC.encode("utf8")
open(os.path.join(HERE, "after", "ServerStorage.Tests.Audit.Hud.GPress.spec.lua"), "wb").write(spec)
print("GPress.spec %d B %d" % (len(spec), h(spec)))
json.dump({"plan": plan, "spec": {"Name": "GPress.spec", "Sum": h(spec), "Bytes": len(spec)}}, open(os.path.join(HERE, "plan_r5.json"), "w"), indent=1)
