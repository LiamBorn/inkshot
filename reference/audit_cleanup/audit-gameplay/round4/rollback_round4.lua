-- audit-gameplay ROUND 4 ROLLBACK (2026-11-13): puts back the 12 scripts Round 4 changed (newest first), each gated on its
-- Round 4 after-checksum and pinned to its before (all or none: a dry run of every edit first). Needs DevTools.AgEdit
-- (tools/agedit.lua). REMOVE_SPECS = true also removes the Round 4 specs in Tests.Audit.Gameplay (they pin these changes).
-- Run it BEFORE skips/rollback_skips.lua, deadspecs/rollback_deadspecs.lua, decisions/rollback_d10.lua,
-- modular/rollback_modular.lua and rollback.lua (MathUtil and the others are not touched by those, but keep the order).
local REMOVE_SPECS = false
local SPECS = { "SplatPayoutSchema.spec", "LogLiveLevel.spec", "UpdateLogFrozen.spec", "CameraHitchVelocity.spec", "PadAssistMouse.spec", "RankedOff.spec" }
local edit = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local EDITS = {
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.RankedController", 2926302451, 2466693460, {
		{ [=======[function RankedController:JoinQueue(queueId: string): (boolean, string?)
<T>if not enabled() then
<T><T>return false, "Disabled" -- (audit 2026-11-13, "Remove Ranked") off: no request is sent
<T>end
<T>local playlist = QueueConfig.Playlists[queueId]]=======], [=======[function RankedController:JoinQueue(queueId: string): (boolean, string?)
<T>local playlist = QueueConfig.Playlists[queueId]]=======] },
		{ [=======[function RankedController:GetPlaylists(): { Playlist }
<T>local list: { Playlist } = {}
<T>if not enabled() then
<T><T>return list -- (audit 2026-11-13, "Remove Ranked") off: no ranked playlists, so the menus host no ranked panel
<T>end
]=======], [=======[function RankedController:GetPlaylists(): { Playlist }
<T>local list: { Playlist } = {}
]=======] },
		{ [=======[-- (audit 2026-11-13, Round 4, "Remove Ranked") false while RankedConfig.Enabled is false
function RankedController:IsEnabled(): boolean
<T>return enabled()
end

function RankedController:GetStatus(): RankedStatus?]=======], [=======[function RankedController:GetStatus(): RankedStatus?]=======] },
		{ [=======[function RankedController:Init()
<T>-- (audit 2026-11-13, Round 4, "Remove Ranked") off: nothing listens (the Studio DevBridge still reports the state)
<T>if enabled() then
<T><T>maid:Add(Net.Client.On("RankedStatus", onStatus))
<T><T>maid:Add(Net.Client.On("RankedLeaderboard", onLeaderboard))
<T>end
<T>installDevBridge()
end]=======], [=======[function RankedController:Init()
<T>maid:Add(Net.Client.On("RankedStatus", onStatus))
<T>maid:Add(Net.Client.On("RankedLeaderboard", onLeaderboard))
<T>installDevBridge()
end]=======] },
		{ [=======[local RankedPanel = require(script.RankedPanel)

-- (audit 2026-11-13, Round 4, "Remove Ranked") ranked is on unless RankedConfig.Enabled is false (audit-server's switch)
local function enabled(): boolean
<T>return (RankedConfig :: any).Enabled ~= false
end
]=======], [=======[local RankedPanel = require(script.RankedPanel)
]=======] },
		{ [=======[<T>  :CreatePanel(options?) -> RankedPanel   a self-contained ranked panel (RankedPanel.luau)
<T>  :IsEnabled() -> boolean                 (audit 2026-11-13, "Remove Ranked") false while RankedConfig.Enabled is
<T>                                          false: then nothing listens, GetPlaylists is empty (no ranked panel in
<T>                                          the menus) and JoinQueue refuses "Disabled"; unset = on, as before
]=======], [=======[<T>  :CreatePanel(options?) -> RankedPanel   a self-contained ranked panel (RankedPanel.luau)
]=======] },
	} },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController", 831888873, 321486699, {
		{ [=======[<T><T><T>cframe, focusPoint = stepFollow(dt, root, lookDelta, recoilKick, frameDt)]=======], [=======[<T><T><T>cframe, focusPoint = stepFollow(dt, root, lookDelta, recoilKick)]=======] },
		{ [=======[<T>local consumedLook, mouseLook = InputController:ConsumeLookDelta()
<T>assist.MouseLook = mouseLook == true -- (audit 2026-11-13, cg#51) for applyLook's NoPadAssistOnMouse switch
<T>local lookDelta = consumedLook + scriptedLook]=======], [=======[<T>local lookDelta = InputController:ConsumeLookDelta() + scriptedLook]=======] },
		{ [=======[local function stepFollow(dt: number, root: BasePart, lookDelta: Vector2, recoilKick: number, frameDt: number?): (CFrame, Vector3)
<T>local feet = Subject.feetPosition(root, feetOffsetOverride)
<T>local velocity = subjectVelocity(root, feet, dt, frameDt) -- (audit 2026-11-13, cg#50) + the raw frame time]=======], [=======[local function stepFollow(dt: number, root: BasePart, lookDelta: Vector2, recoilKick: number): (CFrame, Vector3)
<T>local feet = Subject.feetPosition(root, feetOffsetOverride)
<T>local velocity = subjectVelocity(root, feet, dt)]=======] },
		{ [=======[<T>local strength = AimSolver.deviceStrength(device, SettingsController:GetValue("AimAssist") == true, adminAim)
<T>-- (audit 2026-11-13, Round 4, cg#51) switch "NoPadAssistOnMouse" on this module (unset = off, today's): a frame whose
<T>-- look came from the mouse gets no pad assist (with a pad plugged in, slow mouse moves under the 2 px device switch
<T>-- kept it); the admin Auto Aim power keeps its assist on mouse and keyboard, as designed
<T>if assist.MouseLook and not adminAim and script:GetAttribute("NoPadAssistOnMouse") == true then
<T><T>strength = 0
<T>end
]=======], [=======[<T>local strength = AimSolver.deviceStrength(device, SettingsController:GetValue("AimAssist") == true, adminAim)
]=======] },
		{ [=======[-- (audit 2026-11-13, Round 4, cg#50) The velocity of an anchored (scripted) subject from two feet positions: over the
-- clamped step `dt` as before; with the switch "RawFrameVelocity" on this module (unset = off, today's) over the raw
-- frame time, so a frame longer than FOLLOW.MaxFrameDt (a hitch) no longer reads up to 5x too fast. Pure (specs).
local function kinematicVelocity(previous: Vector3?, feet: Vector3, dt: number, frameDt: number?, raw: boolean): Vector3
<T>local span = if raw and frameDt ~= nil then frameDt else dt
<T>if previous ~= nil and span > 0 then
<T><T>return (feet - previous) / span
<T>end
<T>return Vector3.zero
end
CameraController._kinematicVelocity = kinematicVelocity -- specs

local function subjectVelocity(root: BasePart, feet: Vector3, dt: number, frameDt: number?): Vector3
<T>if not root.Anchored then
<T><T>return root.AssemblyLinearVelocity
<T>end
<T>-- Kinematic motion (scripted flights) has no assembly velocity: use the frame difference.
<T>return kinematicVelocity(lastFeet, feet, dt, frameDt, script:GetAttribute("RawFrameVelocity") == true)
end]=======], [=======[local function subjectVelocity(root: BasePart, feet: Vector3, dt: number): Vector3
<T>if not root.Anchored then
<T><T>return root.AssemblyLinearVelocity
<T>end
<T>-- Kinematic motion (scripted flights) has no assembly velocity: use the frame difference.
<T>local previous = lastFeet
<T>if previous ~= nil and dt > 0 then
<T><T>return (feet - previous) / dt
<T>end
<T>return Vector3.zero
end]=======] },
		{ [=======[<T>SteerTimer = 0,
<T>MouseLook = false, -- (audit 2026-11-13, cg#51) this frame's look came (partly) from the mouse
]=======], [=======[<T>SteerTimer = 0,
]=======] },
	} },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController", 3652072895, 4111210571, {
		{ [=======[function InputController:ConsumeLookDelta(): (Vector2, boolean)
<T>return processor:ConsumeLookDelta() -- (audit 2026-11-13, cg#51) + whether mouse movement fed it
end]=======], [=======[function InputController:ConsumeLookDelta(): Vector2
<T>return processor:ConsumeLookDelta()
end]=======] },
	} },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController.InputProcessor", 3962586540, 1941637800, {
		{ [=======[-- Look since the last call, radians (yaw, pitch), sensitivity and invert applied. Clears it.
-- (audit 2026-11-13, cg#51) The second value: true when mouse movement fed that look (any size, even below the device
-- switch's threshold), so pad aim assist can stand down on mouse frames. It clears too.
function Processor.ConsumeLookDelta(self: InputProcessor): (Vector2, boolean)
<T>local delta = Vector2.new(self._lookYaw, self._lookPitch)
<T>local fromMouse = self._lookFromMouse
<T>self._lookYaw = 0
<T>self._lookPitch = 0
<T>self._lookFromMouse = false
<T>return delta, fromMouse
end]=======], [=======[-- Look since the last call, radians (yaw, pitch), sensitivity and invert applied. Clears it.
function Processor.ConsumeLookDelta(self: InputProcessor): Vector2
<T>local delta = Vector2.new(self._lookYaw, self._lookPitch)
<T>self._lookYaw = 0
<T>self._lookPitch = 0
<T>return delta
end]=======] },
		{ [=======[<T>local scale = math.rad(InputConfig.Mouse.DegreesPerPixel) * self._settings.MouseSensitivity
<T>self._lookYaw -= delta.X * scale
<T>self._lookPitch -= delta.Y * scale * lookSign(self)
<T>self._lookFromMouse = true -- (audit 2026-11-13, cg#51) any size, even below the device switch's 2 px
end]=======], [=======[<T>local scale = math.rad(InputConfig.Mouse.DegreesPerPixel) * self._settings.MouseSensitivity
<T>self._lookYaw -= delta.X * scale
<T>self._lookPitch -= delta.Y * scale * lookSign(self)
end]=======] },
		{ [=======[<T><T>_menuLook = false,
<T><T>_lookFromMouse = false,
<T><T>_suppressed = {},]=======], [=======[<T><T>_menuLook = false,
<T><T>_suppressed = {},]=======] },
		{ [=======[<T>_menuLook: boolean, -- (2026-10-18, lobby camera) SetMenuLook: the Menu context gets the Gameplay look
<T>_lookFromMouse: boolean, -- (audit 2026-11-13, cg#51) mouse movement fed the look since the last ConsumeLookDelta
]=======], [=======[<T>_menuLook: boolean, -- (2026-10-18, lobby camera) SetMenuLook: the Menu context gets the Gameplay look
]=======] },
	} },
	{ "ReplicatedStorage.Shared.Types.Net", 1966845973, 2479315261, {
		{ [=======[export type CombatantEliminated = Combat.EliminationEvent

-- (audit 2026-11-13, Round 4, client_ui_hud #13) The server's own numbers for one splat, sent right after
-- CombatantEliminated to each player who earned from it: the killer (Role "Killer") and each assister (Role "Assist").
-- ServerTime is that CombatantEliminated's own, so a client pairs the two by VictimId + ServerTime. Lines use
-- Modes/KillRewards' Line shape (Kind "Splat" | "Headshot" | "Dominating" | "Assist", Label, Amount); Total is their sum.
-- KillerStreak (the killer's streak after this splat) and FirstSplat (the match's first splat) are set for "Killer" only.
export type SplatPayoutLine = { Kind: string, Label: string, Amount: number }
export type SplatPayout = {
<T>VictimId: CombatantId,
<T>ServerTime: ServerTime,
<T>Role: "Killer" | "Assist",
<T>Lines: { SplatPayoutLine },
<T>Total: number,
<T>KillerStreak: number?,
<T>FirstSplat: boolean?,
<T>MatchId: string?,
}
]=======], [=======[export type CombatantEliminated = Combat.EliminationEvent
]=======] },
	} },
	{ "ReplicatedStorage.Shared.Networking.Remotes", 1139142280, 1463727777, {
		{ [=======[<T>RotationStateChanged   = s2c("RotationStateChanged", "RotationService", "Server rotation state (round / results / voting / loading, vote options), per recipient."),
<T>-- (audit 2026-11-13, Round 4, client_ui_hud #13) ---------------------------------------------------------------------
<T>SplatPayout            = s2c("SplatPayout", "MatchService", "The coins, streak and first-splat flag one splat paid a player (after CombatantEliminated)."),
}]=======], [=======[<T>RotationStateChanged   = s2c("RotationStateChanged", "RotationService", "Server rotation state (round / results / voting / loading, vote options), per recipient."),
}]=======] },
	} },
	{ "ReplicatedStorage.Shared.Utilities.Log", 4245338862, 3397393290, {
		{ [=======[<T>globalRank = startRank -- (audit 2026-11-13, shared#34) "Info", or the live switch's level outside Studio
<T>table.clear(tagRanks)]=======], [=======[<T>globalRank = RANK[DEFAULT_LEVEL]
<T>table.clear(tagRanks)]=======] },
		{ [=======[local function rankOf(level: any): number?
<T>return if type(level) == "string" then RANK[level] else nil
end

-- (audit 2026-11-13, shared#34) The level a VM starts at: "Info" in Studio; outside it the LiveLevel attribute when it
-- names a level, else "Info".
function Log.liveLevel(attribute: any, isStudio: boolean): Level
<T>if isStudio or rankOf(attribute) == nil then
<T><T>return DEFAULT_LEVEL
<T>end
<T>return attribute :: Level
end

local startRank = RANK[Log.liveLevel(script:GetAttribute("LiveLevel"), game:GetService("RunService"):IsStudio())]
globalRank = startRank
]=======], [=======[local function rankOf(level: any): number?
<T>return if type(level) == "string" then RANK[level] else nil
end
]=======] },
		{ [=======[<T>  output (tests, tooling). State is per Luau VM (server and client are independent).
<T>* (audit 2026-11-13, shared#34) Outside Studio the starting level is this module's LiveLevel attribute ("Debug",
<T>  "Info", "Warn", "Error" or "Off"; unset = "Info", as before): set "Warn" for launch to keep Info lines out of live
<T>  servers' and players' consoles. Studio always starts at "Info". Log.liveLevel(attribute, isStudio) is the rule.
]]]=======], [=======[<T>  output (tests, tooling). State is per Luau VM (server and client are independent).
]]]=======] },
	} },
	{ "ReplicatedStorage.Shared.Config.UpdateLog", 2968384435, 1802532562, {
		{ [=======[
-- (audit 2026-11-13, shared#39) Read-only: the blocks and the list are frozen, so no script can change them by mistake
-- (Shared.UpdateLogModel only reads them and copies what it shows). Edit the blocks above as before.
for _, block in UpdateLog do
<T>if type(block) == "table" and not table.isfrozen(block) then
<T><T>table.freeze(block)
<T>end
end
return table.freeze(UpdateLog)
]=======], [=======[
return UpdateLog
]=======] },
	} },
	{ "ReplicatedStorage.Shared.Weapons.Recoil", 3690977560, 425915441, {
		{ [=======[local function attribute(name: string): any
<T>-- (audit 2026-11-13, Round 4, shared#24) no closure per shot: pcall the method itself (the same read, nil on failure)
<T>local ok, value = pcall(CONFIG_SCRIPT.GetAttribute, CONFIG_SCRIPT, name)
<T>return if ok then value else nil
end]=======], [=======[local function attribute(name: string): any
<T>local ok, value = pcall(function(): any
<T><T>return CONFIG_SCRIPT:GetAttribute(name)
<T>end)
<T>return if ok then value else nil
end]=======] },
	} },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun", 1732764681, 408995289, {
		{ [=======[<T>local breathOffset, breathRoll = ViewFeel.breath(TAU * BREATH.Hz * state.Breath, BREATH, idleK)]=======], [=======[<T>local w = TAU * BREATH.Hz * state.Breath
<T>local breathOffset = Vector3.new(math.sin(w) * BREATH.Amount.X, math.sin(2 * w) * BREATH.Amount.Y, 0) * idleK
<T>local breathRoll = math.rad(math.sin(w) * BREATH.Roll * idleK)]=======] },
		{ [=======[local clampVector = MathUtil.clampVector -- (audit 2026-11-12, Modular) one copy: Shared/Utilities/MathUtil]=======], [=======[local function clampVector(v: Vector3, limit: Vector3): Vector3
<T>return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end]=======] },
		{ [=======[local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
local ViewFeel = require(script.Parent.ViewFeel) -- (audit 2026-11-12, Modular) the breathing figure eight
]=======], [=======[local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
]=======] },
	} },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewFeel", 869582038, 604165972, {
		{ [=======[<T><T>local breathOffset, breathRoll = ViewFeel.breath(TAU * BREATH.Hz * state.Breath, BREATH, idle)
<T><T>offset += breathOffset
<T><T>turn *= CFrame.fromOrientation(0, 0, breathRoll)]=======], [=======[<T><T>local w = TAU * BREATH.Hz * state.Breath
<T><T>offset += Vector3.new(math.sin(w) * BREATH.Amount.X, math.sin(2 * w) * BREATH.Amount.Y, 0) * idle
<T><T>turn *= CFrame.fromOrientation(0, 0, math.rad(math.sin(w) * BREATH.Roll * idle))]=======] },
		{ [=======[-- (audit 2026-11-12, Modular) The breathing figure eight at phase `w` (radians) of a Breath block (Amount, Roll) scaled
-- by `k`: the offset (camera space, studs) and the roll (radians). ViewGun reads it too (it had its own copy).
function ViewFeel.breath(w: number, breath: any, k: number): (Vector3, number)
<T>return Vector3.new(math.sin(w) * breath.Amount.X, math.sin(2 * w) * breath.Amount.Y, 0) * k,
<T><T>math.rad(math.sin(w) * breath.Roll * k)
end

function ViewFeel.step(state: State, input: Input): Output]=======], [=======[function ViewFeel.step(state: State, input: Input): Output]=======] },
		{ [=======[local clampVector = MathUtil.clampVector -- (audit 2026-11-12, Modular) one copy: Shared/Utilities/MathUtil]=======], [=======[local function clampVector(v: Vector3, limit: Vector3): Vector3
<T>return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end]=======] },
	} },
	{ "ReplicatedStorage.Shared.Utilities.MathUtil", 1629719359, 1205170446, {
		{ [=======[function MathUtil.clamp(x: number, min: number, max: number): number
<T>if x < min then
<T><T>return min
<T>elseif x > max then
<T><T>return max
<T>end
<T>return x
end

-- (audit 2026-11-12, Modular) Each component of `v` clamped to [-limit, limit] (math.clamp per axis; ViewGun and
-- ViewFeel had a copy each).
function MathUtil.clampVector(v: Vector3, limit: Vector3): Vector3
<T>return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end
]=======], [=======[function MathUtil.clamp(x: number, min: number, max: number): number
<T>if x < min then
<T><T>return min
<T>elseif x > max then
<T><T>return max
<T>end
<T>return x
end
]=======] },
	} },
}
local out = {}
for _, e in EDITS do
	local r = edit(e[1], e[2], e[4], { Raw = true, Expect = e[3], DryRun = true })
	if string.sub(r, 1, 3) ~= "DRY" then return "NOTHING WRITTEN: " .. r end
end
for _, e in EDITS do
	table.insert(out, edit(e[1], e[2], e[4], { Raw = true, Expect = e[3] }))
end
if REMOVE_SPECS then
	for _, name in SPECS do
		local spec = game.ServerStorage.Tests.Audit.Gameplay:FindFirstChild(name)
		if spec ~= nil then spec.Parent = nil; table.insert(out, "removed " .. name) end
	end
end
return table.concat(out, "\n")
