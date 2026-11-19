# audit-hud-ui round 6 items 1-2 (ROUND6.md "audit-hud-ui"; the lead 01:0xZ): behind switches that default OFF (today):
#  1. client_ui_hud#33 MapVotingScreenV2.VoteCooldown: a client copy of the server's RequestMapVote rate budget (Remotes
#     RateLimit, QuitModel.trySpend's rule); a change press with no request left does nothing (nothing sent, no sound).
#  2. client_ui_hud#23 SettingsFinal.SettleDevice: a device change lays the rows out only once the device has stayed changed
#     DeviceSettle s (a mouse <-> pad flicker that ends on the same device rebuilds nothing).
# Exact unique swaps on the live sources (bases checked live 11-14 01:50Z) + two new Audit/Hud specs.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

V2 = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.MapVotingScreenV2"
SF = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal"
EDITS = {}
EDITS[V2] = (4244628179, [
("""local VoterField = require(script.Parent.Parent.Models.VoterField)
""",
"""local VoterField = require(script.Parent.Parent.Models.VoterField)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes) -- (2026-11-14, #33) RequestMapVote's rate budget
"""),
("""	_refusedAt: number?,
	_field: VoterField.Field?,
""",
"""	_refusedAt: number?,
	_voteTokens: number?, -- (2026-11-14, audit client_ui_hud#33) the copy of the server's vote budget (VoteCooldown)
	_voteTokensAt: number?,
	_field: VoterField.Field?,
"""),
("""MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"
""",
"""MapVotingScreenV2.RuntimeAttribute = "MapVoteRuntime"
-- (2026-11-14, audit client_ui_hud#33; DECISIONS_OVERNIGHT Round 6) a client copy of the server's rate budget for
-- RequestMapVote (Remotes: its RateLimit, Net's RateLimiter per player; a request over it is dropped WITHOUT an answer).
-- true: a press that would change the vote with no request left in the budget does nothing (nothing sent, no sound, the
-- cards stay as they are); false (default) = today: every change press sends, the server drops the ones over its budget
MapVotingScreenV2.VoteCooldown = false
do
	local limit = ((Remotes :: any).RequestMapVote or {}).RateLimit
	MapVotingScreenV2.VoteBurst = if type(limit) == "table" and type(limit.Burst) == "number" then limit.Burst else 5
	MapVotingScreenV2.VotePerSecond = if type(limit) == "table" and type(limit.PerSecond) == "number" then limit.PerSecond else 2
end
MapVotingScreenV2.VoteMargin = 0.25 -- seconds of refill kept in hand for the trip (QuitModel.RateMargin's rule)
"""),
("""function MapVotingScreenV2._pick(self: MapVotingScreenV2, card: Card): boolean
""",
"""-- (2026-11-14, audit client_ui_hud#33) Spends one request of the copy of the server's RequestMapVote budget on the
-- binder's clock (QuitModel.trySpend's rule: VoteMargin s of refill kept in hand); false: the server would drop it.
local function spendVote(self: MapVotingScreenV2): boolean
	local burst, rate = MapVotingScreenV2.VoteBurst, MapVotingScreenV2.VotePerSecond
	local at = self._voteTokensAt
	local tokens = if at == nil then burst else math.min(burst, (self._voteTokens or burst) + math.max(0, self._t - at) * rate)
	if tokens + 1e-9 < 1 + MapVotingScreenV2.VoteMargin * rate then
		return false
	end
	self._voteTokens = tokens - 1
	self._voteTokensAt = self._t
	return true
end

function MapVotingScreenV2._pick(self: MapVotingScreenV2, card: Card): boolean
"""),
("""	self:_sound(UiFx.Sounds.Confirm)
	self._pending = option.Id
""",
"""	-- (2026-11-14, audit client_ui_hud#33) VoteCooldown: a change over the server's rate budget does nothing at all
	if MapVotingScreenV2.VoteCooldown == true and not spendVote(self) then
		return false
	end
	self:_sound(UiFx.Sounds.Confirm)
	self._pending = option.Id
"""),
])
EDITS[SF] = (558203659, [
("""local SettingsFinal = {}
""",
"""local SettingsFinal = {}
-- (2026-11-14, audit client_ui_hud#23; DECISIONS_OVERNIGHT Round 6) a device change (mouse <-> pad) lays the rows out again.
-- true: only once the device has stayed changed for DeviceSettle s, so a flicker that ends on the same device rebuilds
-- nothing (the layout key is the same) and a real switch rebuilds once; false (default) = today: at once, every change
SettingsFinal.SettleDevice = false
SettingsFinal.DeviceSettle = 0.5
"""),
("""	table.insert(self._connections, app.DeviceChanged:Connect(function()
		self:_relayout(false)
	end))
""",
"""	table.insert(self._connections, app.DeviceChanged:Connect(function()
		-- (2026-11-14, audit client_ui_hud#23) SettleDevice: the layout follows once the device has settled
		if SettingsFinal.SettleDevice == true then
			self._deviceSeq = (self._deviceSeq or 0) + 1
			local seq = self._deviceSeq
			task.delay(SettingsFinal.DeviceSettle, function()
				-- the last change only, and not after Destroy (it clears the connections)
				if self._deviceSeq == seq and #self._connections > 0 then
					self:_relayout(false)
				end
			end)
			return
		end
		self:_relayout(false)
	end))
"""),
])

SPEC_VOTE = r'''--!strict
-- Audit/Hud/VoteCooldown (2026-11-14, audit client_ui_hud#33; DECISIONS_OVERNIGHT Round 6): MapVotingScreenV2.VoteCooldown,
-- a client copy of the server's RequestMapVote rate budget (Remotes RateLimit; QuitModel.trySpend's rule, VoteMargin s of
-- refill kept in hand). Off (the default) = today: every change press sends. On: change presses past the budget do
-- nothing (nothing sent, no sound); the budget refills on the binder's clock. The InkShot vote's binder on a
-- non-Archivable clone of its template (Hud/MapVotingScreenV2's way), the binder's clock moved only by Step.

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Dispatcher = require(MatchHudFolder.Screens.MapVotingScreen) :: any
local BinderV2 = require(MatchHudFolder.Screens.MapVotingScreenV2) :: any
local Store = require(MatchHudFolder.Store)

local MAP = "TidewaterPlaza"
local CTF, TDM = "TidewaterPlaza:CaptureTheFlag", "TidewaterPlaza:TeamDeathmatch"
local ME = 4242
local SERVER = 5000

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MapVotingScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotVote" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("MapVotingScreen_V2") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function option(id: string, modeId: string): any
	return { Id = id, MapId = MAP, ModeId = modeId, DisplayName = "Tidewater Plaza", Votes = 0, Voters = {}, Replay = false }
end

type Rig = { Screen: any, Store: any, Sent: { string }, Played: { string }, Folder: Folder, Clock: number, Server: number }

local function rig(): Rig?
	local source = template()
	if source == nil then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "VoteCooldownSpec"
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = source:Clone()
	gui.Archivable = false
	gui.Parent = folder
	local store = Store.new()
	local vote = { Options = { option(CTF, "CaptureTheFlag"), option(TDM, "TeamDeathmatch") }, EndsAt = SERVER + 30 }
	store:OnRotation({ Phase = "Voting", MapId = MAP, ModeId = "CaptureTheFlag", Deployed = true, Vote = vote } :: any, 0)
	local r: Rig = { Screen = nil, Store = store, Sent = {}, Played = {}, Folder = folder, Clock = 0, Server = SERVER }
	r.Screen = Dispatcher.new(gui, store, function(id: string)
		table.insert(r.Sent, id)
	end, function() end, { Random = Random.new(22), UserId = ME, PlaySound = function(cue: string)
		table.insert(r.Played, cue) -- every cue (the binder's own log keeps 40)
	end, LowQuality = function()
		return false
	end })
	return r
end

local function step(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		r.Clock += 1 / 60
		r.Server += 1 / 60
		r.Screen:Step({ Now = r.Clock, ServerNow = r.Server })
	end
end

local function done(r: Rig)
	r.Screen:Destroy()
	r.Folder:Destroy()
end

local function count(list: { string }, value: string): number
	local n = 0
	for _, entry in list do
		if entry == value then
			n += 1
		end
	end
	return n
end

-- eight change presses at one instant (cards 1, 2, 1, 2, ...: each one changes the vote)
local function burst(r: Rig, presses: number)
	for i = 1, presses do
		r.Screen:_press(if i % 2 == 1 then 1 else 2)
	end
end

return function(t: TestKit.Context)
	t.describe("the vote's client cool-down (audit client_ui_hud#33)", function()
		local function withSwitch(value: boolean, body: () -> ())
			local module = BinderV2 :: any
			local was = module.VoteCooldown
			module.VoteCooldown = value
			local ok, err = pcall(body)
			module.VoteCooldown = was
			if not ok then
				error(err, 0)
			end
		end

		t.it("off (the default, today): every change press sends", function()
			t.expect((BinderV2 :: any).VoteCooldown).toBe(false)
			withSwitch(false, function()
				local r = rig()
				if r == nil then
					t.fail("no vote template")
					return
				end
				step(r, 1.2)
				burst(r, 8)
				t.expect(#r.Sent).toBe(8)
				done(r)
			end)
		end)

		t.it("on: presses past the server's budget do nothing (nothing sent, no sound); it refills on the binder's clock", function()
			withSwitch(true, function()
				local r = rig()
				if r == nil then
					t.fail("no vote template")
					return
				end
				local burstN, rate, margin = (BinderV2 :: any).VoteBurst, (BinderV2 :: any).VotePerSecond, (BinderV2 :: any).VoteMargin
				t.expect(burstN).toBe(5) -- Remotes: RequestMapVote's RateLimit
				t.expect(rate).toBe(2)
				local allowed = 0 -- what the budget lets through at one instant (the margin kept in hand)
				local tokens = burstN
				while tokens + 1e-9 >= 1 + margin * rate do
					tokens -= 1
					allowed += 1
				end
				step(r, 1.2)
				local before = #r.Played
				burst(r, 8)
				t.expect(#r.Sent).toBe(allowed)
				local played = { table.unpack(r.Played, before + 1) }
				t.expect(count(played, "UiConfirm")).toBe(allowed) -- one Confirm per sent change
				t.expect(count(played, "UiError")).toBe(0) -- nothing for the ignored ones
				-- the budget refills: after a second a change sends again
				step(r, 1)
				r.Screen:_press(if allowed % 2 == 0 then 1 else 2)
				t.expect(#r.Sent).toBe(allowed + 1)
				done(r)
			end)
		end)
	end)
end
'''

SPEC_DEVICE = r'''--!strict
-- Audit/Hud/DeviceSettle (2026-11-14, audit client_ui_hud#23; DECISIONS_OVERNIGHT Round 6): SettingsFinal.SettleDevice. Off
-- (the default) = today: every device change (mouse <-> pad) lays the rows out again at once. On: the layout follows only
-- once the device has stayed changed for DeviceSettle s: a flicker that ends on the same device rebuilds nothing, a real
-- switch rebuilds once. SettingsFinal on a script-free copy of its template with a fake app (Menus/SettingsFinal's way);
-- rebuilds counted on the instance's _buildPages.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local SettingsFinal = require(Menus.Screens.SettingsFinal) :: any
local StandIn = require(Menus.Screens.SettingsFinal.StandIn)

local function template(): ScreenGui
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("SettingsScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Final" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_Final") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return StandIn.template()
end

type World = { App: any, Gui: ScreenGui, Screen: any, Canvas: Frame, Device: { string }, Builds: { number } }

local function build(): World
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		values[key] = value
	end
	local current = { "KeyboardMouse" }
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return current[1]
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function() end,
		Toast = function() end,
		Cue = function() end,
		Studio = true,
	}
	local gui = ScreenCloner.CloneScreen(template(), nil, 57)
	local canvas = Instance.new("Frame")
	local screen = SettingsFinal.new(app, canvas, gui, nil)
	local builds = { 0 }
	screen._buildPages = function(s: any, ...: any)
		builds[1] += 1
		return SettingsFinal._buildPages(s, ...)
	end
	return { App = app, Gui = gui, Screen = screen, Canvas = canvas, Device = current, Builds = builds }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

local function rowKey(world: World): any
	local rows = (world.Gui:FindFirstChild("FinalBridge") :: BindableFunction):Invoke("Rows", 4)
	return rows[4].Key
end

local function flip(world: World, device: string)
	world.Device[1] = device
	world.App.DeviceChanged:Fire()
end

return function(t: TestKit.Context)
	t.describe("the Settings rows and device flicker (audit client_ui_hud#23)", function()
		local function withSwitch(value: boolean, settle: number, body: () -> ())
			local was, wasSettle = SettingsFinal.SettleDevice, SettingsFinal.DeviceSettle
			SettingsFinal.SettleDevice = value
			SettingsFinal.DeviceSettle = settle
			local ok, err = pcall(body)
			SettingsFinal.SettleDevice, SettingsFinal.DeviceSettle = was, wasSettle
			if not ok then
				error(err, 0)
			end
		end

		t.it("off (the default, today): a mouse -> pad -> mouse flicker rebuilds the rows twice, at once", function()
			t.expect(SettingsFinal.SettleDevice).toBe(false)
			withSwitch(false, 0.5, function()
				local world = build()
				t.expect(rowKey(world)).toBe("ToggleAim")
				flip(world, "Gamepad")
				t.expect(rowKey(world)).toBe("AimAssist")
				flip(world, "KeyboardMouse")
				t.expect(world.Builds[1]).toBe(2)
				destroy(world)
			end)
		end)

		t.it("on: a flicker that ends on the same device rebuilds nothing; a real switch rebuilds once, after the settle", function()
			withSwitch(true, 0.2, function()
				local world = build()
				flip(world, "Gamepad")
				flip(world, "KeyboardMouse")
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(0)
				t.expect(rowKey(world)).toBe("ToggleAim")
				flip(world, "Gamepad")
				t.expect(rowKey(world)).toBe("ToggleAim") -- not yet: the device has to settle
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(1)
				t.expect(rowKey(world)).toBe("AimAssist")
				destroy(world)
			end)
		end)

		t.it("on: a change pending when the screen goes does nothing after Destroy", function()
			withSwitch(true, 0.2, function()
				local world = build()
				flip(world, "Gamepad")
				destroy(world)
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(0)
			end)
		end)
	end)
end
'''

plan = []
for path, (base_sum, swaps) in EDITS.items():
    src_path = os.path.join(HERE, "before", path + ".lua")
    src = open(src_path, "rb").read()
    assert h(src) == base_sum, (path, h(src))
    text = src.decode("utf8")
    for old, new in swaps:
        assert text.count(old) == 1, (path, text.count(old), old[:70])
        text = text.replace(old, new)
    out = text.encode("utf8")
    open(os.path.join(HERE, "after", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base_sum, "After": h(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-50s %10d -> %10d  %6d -> %6d B" % (path[-50:], base_sum, h(out), len(src), len(out)))
specs = {}
for name, text in (("VoteCooldown.spec", SPEC_VOTE), ("DeviceSettle.spec", SPEC_DEVICE)):
    b = text.encode("utf8")
    for i, line in enumerate(text.split("\n"), 1):
        assert not line.lstrip().startswith("("), (name, i, line)
    open(os.path.join(HERE, "after", "ServerStorage.Tests.Audit.Hud." + name + ".lua"), "wb").write(b)
    specs[name] = {"Sum": h(b), "Bytes": len(b)}
    print("%s %d B %d" % (name, len(b), h(b)))
json.dump({"plan": plan, "specs": specs}, open(os.path.join(HERE, "plan_r6.json"), "w"), indent=1)
