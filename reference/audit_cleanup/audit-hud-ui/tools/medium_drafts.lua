-- (2026-11-12, audit-hud-ui) Medium / Low fixes drafted from the read-only helpers' reports (verified against the live
-- source before use). Paste each PART into execute_luau (Edit) after tools/studio_session.lua; each only SAVES drafts.

-------------------------------------------------------------------------------- PART 5: UI kit (meta #15 #17 #23)
local H = _G.HudAudit
local E = H.E
local out = {}
-- meta#17: SplatWipe MaxHold + the no-art signals (SplatWipe is already at 3176759212 = after meta#1)
local e = E.open("StarterPlayer.StarterPlayerScripts.Client.UI.SplatWipe", 3176759212)
e:insertAfter("SplatWipe.MaxSpeed = 10", [==[
-- (2026-11-12, audit client_ui_meta#17) real seconds a cover may wait for its Release before it opens by itself. Every
-- caller releases far sooner (the longest: MatchHud's respawn / leave cover, RespawnFlow LeaveWait 8 s + a kept timer
-- cover 3 s + CharacterWait 1.2 s); this only ends a cover whose caller stopped before releasing it.
SplatWipe.MaxHold = 20]==], nil, 0)
e:replace("if t >= coverAt and not self._covered then", "return", [==[
if t >= coverAt and not self._covered then
    self._covered = true
    self.Covered:Fire()
end
-- (2026-11-12, audit client_ui_meta#17) MaxHold without a Release: open as Release would (Hold is long past by then)
if self._covered and not self._released and t >= coverAt + SplatWipe.MaxHold * self._speed then
    self._released = true
    self._releaseAt = t
    if self._options.Sound ~= false then
        UiFx.PlaySound(UiFx.Sounds.SplatClear)
    end
end
return]==])
e:replace("-- no wipe on this screen: done at once, as InkSplatter does without its screen", "return self", [==[
-- no wipe on this screen: done at once, as InkSplatter does without its screen
self._covered = true
self._done = true
-- (2026-11-12, audit client_ui_meta#17) and, as InkSplatter does, Covered then Done(true) right after, so a caller that
-- connects after Play still hears them (every caller today checks Supports first or polls IsDone)
task.defer(function()
    self.Covered:Fire()
    self.Done:Fire(true)
end)
return self]==])
table.insert(out, e:save())
e = E.open("StarterPlayer.StarterPlayerScripts.Client.UI.GooWipe", 3007284266)
e:replace("-- no wipe on this screen: done at once, as InkSplatter does without its screen", "return self", [==[
-- no wipe on this screen: done at once, as InkSplatter does without its screen
self._covered = true
self._done = true
-- (2026-11-12, audit client_ui_meta#17) and, as InkSplatter does, Covered then Done(true) right after, so a caller that
-- connects after Play still hears them (every caller today checks Supports first or polls IsDone)
task.defer(function()
    self.Covered:Fire()
    self.Done:Fire(true)
end)
return self]==])
table.insert(out, e:save())
-- meta#23: UiFx.Shine's endless sweep stops with its overlay (UiFx 3393644005 at 12:25Z)
e = E.open("StarterPlayer.StarterPlayerScripts.Client.UI.UiFx", 3393644005)
e:insertBefore("local shine = {", [==[
-- (2026-11-12, audit client_ui_meta#23) the endless sweep stops with its overlay: a second Shine on the same target
-- destroys the old overlay (above), and so does destroying the target, so a dropped handle never keeps tweening
overlay.Destroying:Once(function()
    tween:Cancel()
end)]==])
table.insert(out, e:save())
-- meta#15: Transitions skips a parked root's subtree while a fade steps (Transitions 3673904656 at 12:25Z)
e = E.open("StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.Transitions", 3673904656)
e:replace("type Entry = { Instance: Instance, Property: string, Base: number }", "type RootRest = { Frame: GuiObject, Position: UDim2, Scale: UIScale? }", [==[
-- (2026-11-12, audit client_ui_meta#15) Gate: the part's root frame when that root was hidden as the fade started (capture)
type Entry = { Instance: Instance, Property: string, Base: number, Gate: GuiObject? }
type RootRest = { Frame: GuiObject, Position: UDim2, Scale: UIScale? }]==])
e:replace("local function capture(gui: Instance): { Entry }", "return entries", [==[
local function capture(gui: Instance): { Entry }
    local entries: { Entry } = {}
    -- (2026-11-12, audit client_ui_meta#15) a root frame that is hidden when the fade starts (a parked look: three of
    -- InventoryScreen's four) gates its whole subtree: the per-frame step skips those parts while the root stays hidden.
    -- Every part is still recorded, written on Play's first frame and written back at the end, as before.
    local function take(item: Instance, gate: GuiObject?)
        local first = #entries + 1
        if item:IsA("GuiObject") then
            record(entries, item, "BackgroundTransparency", item.BackgroundTransparency)
            if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
                local text = item :: any
                record(entries, item, "TextTransparency", text.TextTransparency)
                record(entries, item, "TextStrokeTransparency", text.TextStrokeTransparency)
            elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
                record(entries, item, "ImageTransparency", (item :: any).ImageTransparency)
            end
        elseif item:IsA("UIStroke") then
            record(entries, item, "Transparency", item.Transparency)
        elseif item.ClassName == "UIShadow" then
            local ok, value = pcall(function(): any
                return (item :: any).Transparency
            end)
            if ok and type(value) == "number" then
                record(entries, item, "Transparency", value)
            end
        end
        if gate ~= nil then
            for index = first, #entries do
                entries[index].Gate = gate
            end
        end
    end
    for _, child in gui:GetChildren() do
        local gate: GuiObject? = nil
        if child:IsA("GuiObject") and not child.Visible then
            gate = child
        end
        take(child, gate)
        for _, item in child:GetDescendants() do
            take(item, gate)
        end
    end
    return entries]==])
e:replace("local function render(state: GuiState, kind: Kind, direction: Direction, visibility: number)", "local roots = state.Roots", [==[
local function render(state: GuiState, kind: Kind, direction: Direction, visibility: number, gated: boolean?)
    local hidden = 1 - visibility
    local entries = state.Entries
    if entries ~= nil then
        -- (2026-11-12, audit client_ui_meta#15) gated (the per-frame step): parts whose gate is still hidden are skipped
        -- (nothing of them draws); once the gate shows, they follow the fade again from that step
        local lastGate: GuiObject? = nil
        local lastShut = false
        for _, entry in entries do
            local gate = entry.Gate
            if gated and gate ~= nil then
                if gate ~= lastGate then
                    lastGate = gate
                    lastShut = not gate.Visible
                end
                if lastShut then
                    continue
                end
            end
            if entry.Instance.Parent ~= nil then
                (entry.Instance :: any)[entry.Property] = entry.Base + (1 - entry.Base) * hidden
            end
        end
    end
    local roots = state.Roots]==])
e:replace("render(state, run.Kind, run.Direction, visibility)", "if u >= 1 then", [==[
render(state, run.Kind, run.Direction, visibility, true) -- (2026-11-12, audit client_ui_meta#15) gated
if u >= 1 then]==])
table.insert(out, e:save())
return table.concat(out, "\n")

-------------------------------------------------------------------------------- PART 4: Menus (hud #17 #24 #30 #37 #38 #47 #48 #49 #50 #53)
-- Anchors checked against live/ (13:46Z pulls). Peer files (weapon inspect): Menus, SettingsFinal: keep Footer.Lobby.
local H = _G.HudAudit
local E = H.E
local M = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus"
local out = {}
local e = E.open(M, 2582331186)
e:replace("local Credits = require(script.Screens.Credits)", "local Room = require(script.Screens.Room)", [==[
-- (2026-11-12, audit client_ui_hud#17) Credits / Home / HowToPlay / Locker / Pause / Play / Profile / Room are required on
-- their first open (ensureScreen): settings-only mode (the live game) never opens them]==])
e:insertAfter("type Loadout = CombatTypes.Loadout", [==[
-- (2026-11-12, audit client_ui_hud#17) Screens/Pause's MatchInfo (that screen is required on its first open now)
type MatchInfo = {
    ModeName: string,
    MapName: string,
    Remaining: number?,
    Turf: number,
    Kills: number,
    Deaths: number,
    SpecialReady: boolean,
}]==])
e:replace("local function matchInfo(self: Menus): Pause.MatchInfo", "local modeId = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)", [==[
local function matchInfo(self: Menus): MatchInfo
    local modeId = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)]==])
e:replace("if id == \"Home\" then", "return Pause.new(app, parent, function(): Pause.MatchInfo", [==[
-- (2026-11-12, audit client_ui_hud#17) the old screens are required here, on their first open
if id == "Home" then
    return require(script.Screens.Home).new(app, parent)
elseif id == "Play" then
    return require(script.Screens.Play).new(app, parent)
elseif id == "Room" then
    return require(script.Screens.Room).new(app, parent)
elseif id == "Locker" then
    return require(script.Screens.Locker).new(app, parent)
elseif id == "Settings" then
    return Settings.new(app, parent)
elseif id == "Profile" then
    return require(script.Screens.Profile).new(app, parent)
elseif id == "Credits" then
    return require(script.Screens.Credits).new(app, parent)
elseif id == "HowToPlay" then
    return require(script.Screens.HowToPlay).new(app, parent, function(): boolean
        return self._flow.Onboarding
    end)
elseif id == "Pause" then
    return require(script.Screens.Pause).new(app, parent, function(): MatchInfo]==])
e:replaceLine("dispatch(self, { Kind = \"Tick\", Now = now })", [==[
-- (2026-11-12, audit client_ui_hud#17) settings-only mode drops Tick (dispatchSettingsOnly): no event table each frame
if not self._settingsOnly then
    dispatch(self, { Kind = "Tick", Now = now })
end]==])
e:insertAfter("local function onLobby(self: Menus, payload: any)", [==[
    -- (2026-11-12, audit client_ui_hud#37) settings-only (the live game) has no rooms, as onQueueStatus / onMatchFound
    if self._settingsOnly then
        return
    end]==], nil, 0)
table.insert(out, e:save())
e = E.open(M .. ".Kit", 3374785699)
e:insertAfter("Destroy = function(self: Button)",
    "    Kit.bindActivate(self.Root, nil) -- (2026-11-12, audit client_ui_hud#38) Kit.activate's entry holds this root: drop it")
table.insert(out, e:save())
e = E.open(M .. ".Model.SettingsBinding", 3570412299)
e:insertAfter("Refresh: (self: Binding) -> (),", "Flush: (self: Binding) -> boolean, -- (2026-11-12, audit client_ui_hud#24)")
e:insertBefore("Destroy = function(self: Binding)", [==[
-- (2026-11-12, audit client_ui_hud#24) asks the source (SettingsController) to send its pending save now, when it has
-- Flush; true = a save went out (it otherwise goes 1 s after the last change)
Flush = function(self: Binding): boolean
    local source: any = self._source
    local flush = if type(source) == "table" then source.Flush else nil
    if type(flush) ~= "function" then
        return false
    end
    local ok, sent = pcall(flush, source)
    return ok and sent == true
end,]==])
table.insert(out, e:save())
e = E.open(M .. ".Screens.SettingsFinal", 197109708)
e:insertAfter("self._keyBindsController = tryRequire(findModule(playerScripts, \"KeyBindsController\"))", [==[
-- (2026-11-12, audit client_ui_hud#30) found once and handed to every row (ctx.Audio / ctx.CrosshairPreview, FinalRows'
-- optional fields): a volume release / nudge no longer searches all of PlayerScripts; nil keeps FinalRows' own search
self._audio = tryRequire(findModule(playerScripts, "AudioController"))
self._crosshairPreview = tryRequire(findModule(playerScripts, "CrosshairPreview"))]==])
e:insertAfter("KeyBindsController = self._keyBindsController,", [==[
Audio = self._audio, -- (2026-11-12, audit client_ui_hud#30)
CrosshairPreview = self._crosshairPreview,]==])
e:replace("self:_installBridge()", "gui:SetAttribute(\"SettingsBound\", true)", [==[
-- (2026-11-12, audit client_ui_hud#47) the dev bridge only in Studio (playtests, specs, previews), like Menus' DevBridge
if RunService:IsStudio() then
    self:_installBridge()
end
gui:SetAttribute("SettingsBound", true)]==])
e:replaceLine("local ok, view = pcall(self._rowsModule.build, kind, if prototype ~= nil then prototype:Clone() else nil, item, self._app.Settings, ctx)", [==[
-- (2026-11-12, audit client_ui_hud#48) the prototype itself: FinalRows.build and StandIn.Rows.build clone it, never change it
local ok, view = pcall(self._rowsModule.build, kind, prototype, item, self._app.Settings, ctx)]==])
e:insertAfter("local ok, busy = pcall(rv.View.Step, rv.View, t)", [==[
if not ok and rv.StepWarned ~= true then
    rv.StepWarned = true -- (2026-11-12, audit client_ui_hud#49) once per row: the row stops stepping (Awake = false below)
    warn("[SettingsFinal] row " .. tostring(rv.Key or (rv.Item ~= nil and (rv.Item.Action or rv.Item.Label)) or "?") .. " step failed: " .. tostring(busy))
end]==])
e:insertBefore("self:_showToast(\"SETTINGS SAVED\")", [==[
-- (2026-11-12, audit client_ui_hud#24) SAVE sends the pending saves now (SettingsController's and KeyBindsController's
-- Flush; each goes 1 s after the last change otherwise), so "saved" holds even when the player leaves at once
local binding = self._app.Settings
if binding ~= nil and type(binding.Flush) == "function" then
    pcall(binding.Flush, binding)
end
local keyBinds = self._keyBindsController
if keyBinds ~= nil and type(keyBinds.Flush) == "function" then
    pcall(keyBinds.Flush, keyBinds)
end]==])
table.insert(out, e:save())
e = E.open(M .. ".Screens.Settings", 1241045375)
e:replace("local SettingsDesigner = require(script.Parent.SettingsDesigner)", "local SettingsInkShot = require(script.Parent.SettingsInkShot) -- (2026-10-15) the InkShot design", [==[
-- (2026-11-12, audit client_ui_hud#50) SettingsDesigner / SettingsInkShot (rollback designs) are required in tryDesigner,
-- only for a template of their design, like SettingsFinal]==])
e:replace("local builder: any = if design == \"InkShot\" then SettingsInkShot.new else SettingsDesigner.new", "return builder(app, parent, gui, screens)", [==[
local builder: any = if design == "InkShot"
    then (require :: any)(script.Parent.SettingsInkShot).new
    else (require :: any)(script.Parent.SettingsDesigner).new
return builder(app, parent, gui, screens)]==])
table.insert(out, e:save())
e = E.open(M .. ".Overlays.Backdrop", 2153388128)
e:replace("tween.Completed:Connect(function()", "if self._mode == nil and blur.Parent ~= nil then", [==[
tween.Completed:Connect(function(state: Enum.PlaybackState)
    -- (2026-11-12, audit client_ui_hud#53) only a finished fade: one cancelled by the next Set (a close during the
    -- open's fade) must not switch the blur off before the fade-out
    if state == Enum.PlaybackState.Completed and self._mode == nil and blur.Parent ~= nil then]==])
table.insert(out, e:save())
return table.concat(out, "\n")

-------------------------------------------------------------------------------- PART 6: MatchHud lifecycle (hud #5 #6 #7 #16 #56 #58 #60)
-- UNVERIFIED anchors (helper's report, 13:35Z): pull RoundEnd / MatchEndShow / UIController / GameplayScreen / DeathCam
-- first and check each anchor + the code around it. Checksums are the 12:25Z reads: re-read before use.
-- Pinned specs to update with it: MatchEnd.RoundEndShow.spec:416 (#5) and Hud.DeathFlow.spec:309 (#58).
local H = _G.HudAudit
local E = H.E
local P = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController"
local out = {}
local e = E.open(P .. ".MatchHud.RoundEnd", 4125858973)
e:replace("-- (match end) the show does not resume after a hide (it was left: camera, world, lighting back)", "return NONE", [==[
-- (match end) the show does not resume after a hide (it was left: camera, world, lighting back)
-- (2026-11-12, audit client_ui_hud#5) the settled board below stands in for it (with its LOBBY); the show's cue list
-- goes too, so none of its later cues can play over the board
note(current, "Shown", "show over")
current.Show = nil
current.Cues = nil]==])
e:insertAfter("current.EndingT = if fromEnding and existing ~= nil then existing.T else nil", [==[
-- (2026-11-12, audit client_ui_hud#6) the sequence this one replaces is left first (its show: camera, world and
-- lighting back; a drumroll still rolling stops), before this one makes its own show; FromEnding / EndingT were read
-- from it above (the normal Ending -> Results step only notes it Hidden)
self:_interrupt()]==])
e:insertBefore("sequence = newSequence(key, \"Ending\", matchId, kind)",
    "self:_interrupt() -- (2026-11-12, audit client_ui_hud#6) the sequence this one replaces is left first (no-op once hidden)")
table.insert(out, e:save())
e = E.open(P .. ".MatchHud.MatchEndShow", 1035844326)
e:insertBefore("local function enterTop3(self: MatchEndShow, args: EnterArgs)", [==[
-- (2026-11-12, audit client_ui_hud#7) A line-up whose stage cannot be solved plays its screens over the live world: an
-- MVP shot before it is undone as enterJudge does (its puppet parked, the live puppets back, the camera to Overview
-- while the show still holds it as Scripted; Leave gives it back). Nothing changes when no part took the camera.
local function leaveMvpShot(self: MatchEndShow)
    local mvp = self._mvp
    if mvp ~= nil and mvp.Feet ~= nil then
        park(self, mvp)
    end
    setLiveHidden(self, false)
    local mode = cameraMode(self)
    if self._camera.Owned == "Scripted" and (mode == nil or mode == "Scripted") then
        takeCamera(self, "Overview")
    end
end
]==], nil, 0)
e:insertAfter("showPanels(self) -- no stage: the screens play over the live world",
    "leaveMvpShot(self) -- (2026-11-12, audit client_ui_hud#7) the MVP shot's camera and hidden world given back")
e:replace("self._lineupShot = shot", "return", [==[
self._lineupShot = shot
if shot == nil then
    leaveMvpShot(self) -- (2026-11-12, audit client_ui_hud#7) no stage: the MVP shot's camera and world given back
    return]==])
table.insert(out, e:save())
-- (GameplayScreen #56a RefreshKeys moved to PART 7: one draft per script, with #4 / #42)
e = E.open(P .. ".MatchHud.DeathCam", 979873056)
e:replace("-- someone else took the camera (lobby, scripted shots): the death cam is over for this death", "return", [==[
-- someone else took the camera (lobby, scripted shots): the death cam is over for this death
self._active = false
-- (2026-11-12, audit client_ui_hud#58) and its target goes: CameraController drops the killer's root from its
-- spectate slot (only that slot; the camera's mode stays the new owner's)
self._root = nil
call(camera, "SetSpectateTarget", nil, nil)
return]==])
table.insert(out, e:save())
e = E.open(P, 706408053)
e:replace("function UIController:_build(playerGui: Instance)", "local state = me(self)", [==[
function UIController:_build(playerGui: Instance)
    local state = me(self)
    -- (2026-11-12, audit client_ui_hud#16) the menus (the Settings panel) mount first, so a match HUD that fails to
    -- build below cannot take them down with it; their results hooks ask the HUD once it exists, and a failing mount
    -- only warns (the HUD still builds)
    local menus = state._menus -- (mounted before the HUD)
    if menus ~= nil then
        local mounted, problem = pcall(function()
            menus:Mount(playerGui, {
                SetVisible = function(visible: boolean)
                    state:SetHudVisible(visible)
                end,
                IsResultsShowing = function(): boolean
                    local current = state._hud
                    return current ~= nil and current:IsResultsShowing()
                end,
                GetResultsButtons = function(): { GuiButton }
                    local current = state._hud
                    return if current ~= nil then current:GetResultsButtons() else {}
                end,
            })
        end)
        if not mounted then
            warn("[UIController] the menus could not mount: " .. tostring(problem))
        end
    end]==], nil, 0)
e:replace("local menus = state._menus", "end", "-- (2026-11-12, audit client_ui_hud#16) the menus mount at the top of _build, before the match HUD")
e:insertAfter("\"UiScreens\",", [==[
-- (2026-11-12, audit client_ui_hud#60) _build uses these too (the crosshair's squid tilt; the Equip frame's
-- BeforeRespawnNow / BlocksJump / RespawnNow); neither depends back on this controller (no cycle)
"MovementController",
"EquipController",]==])
table.insert(out, e:save())
return table.concat(out, "\n")

-------------------------------------------------------------------------------- PART 7: HUD binders (hud #4 #11 #20 #21 #32 #41 #42 #56)
-- UNVERIFIED anchors (helper's report, 13:45Z): pull HudCallouts, GameplayScreen, SplattedScreenV2, CombatTextScreen and
-- the SplattedScreen / MapVotingScreen / Top5PlayersScreen dispatchers first; check checksums (12:25Z reads below).
-- MatchHud's #56 call (gameplay:RefreshKeys()) goes with GameplayScreen.RefreshKeys (PART 6 has that function).
local H = _G.HudAudit
local E = H.E
local S = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens."
local out = {}
local e = E.open(S .. "HudCallouts", 3334792030)
e:replaceLine("if showing == nil and now >= self._calloutFreeAt and not plateUp(self) then -- (2026-10-21) not over a plate", [==[
-- (2026-11-12, audit client_ui_hud#20) a waiting quest call-out starts only while the HUD shows: under the map, a
-- menu or the death screen it waits instead of running its clock out unseen (QUEST_STALE still drops a late one)
if showing == nil and now >= self._calloutFreeAt and not plateUp(self) and self._visible then -- (2026-10-21) not over a plate]==])
e:replace("-- it ran out (not a new round's clock jumping back up): the box bursts", "if not (remaining ~= nil and remaining > HudCallouts.CountdownFrom) then", [==[
-- it ran out (not a new round's clock jumping back up): the box bursts. (2026-11-12, audit client_ui_hud#21) only
-- from its last second, or at 0 while the round still runs (into OVERTIME too): a round that stops being live with
-- seconds left (an early win; GameplayScreen.remaining reads 0 once the phase is Ended) shows no "0"
local remaining = state.Remaining
local jumpedUp = remaining ~= nil and remaining > HudCallouts.CountdownFrom
if not jumpedUp and (previous == 1 or (state.Live and remaining ~= nil and remaining <= 0)) then]==])
table.insert(out, e:save())
e = E.open(S .. "SplattedScreenV2", 969125808)
e:replaceLine("stepWave(self, view.Wave :: WaveView, t, not calm)", [==[
-- (2026-11-12, audit client_ui_hud#11) not while the screen is off (MatchHud hides it under the open map or a menu):
-- about 500 strip writes a frame nobody sees; the strips are placed from the wave's current spot when it shows again
if view.Gui.Enabled then
    stepWave(self, view.Wave :: WaveView, t, not calm)
end]==])
table.insert(out, e:save())
e = E.open(S .. "CombatTextScreen", 1261053753)
e:replaceLine("local at = (point :: Vector2) - holder.AbsolutePosition + (NUMBER_OFFSET + number.Offset - Vector2.new(0, rise)) * k", [==[
-- (2026-11-12, audit client_ui_hud#41) the top-bar inset off, as screenPoint (Ink) and the Pop look take it: the
-- viewport point counts the top bar, AbsolutePosition doesn't (the Classic rollback drew one top-bar height low)
local at = (point :: Vector2) - CombatTextScreen.guiInset() - holder.AbsolutePosition + (NUMBER_OFFSET + number.Offset - Vector2.new(0, rise)) * k]==])
table.insert(out, e:save())
e = E.open(S .. "GameplayScreen", 2707631293)
e:replace("local height = self._inkFillHeight", "end", [==[
-- (2026-11-12, audit client_ui_hud#4) not on a rig screen: the vertical tank stays hidden there (the eased share
-- still feeds the rig's gauge below); the classic tank (no rig) draws its fill as before
if self._rig == nil then
    local height = self._inkFillHeight
    fill.Size = UDim2.new(fill.Size.X.Scale, fill.Size.X.Offset, shown, height.Offset)
    -- (Group 356) it stands on the tank's bottom whatever its AnchorPoint (centre-anchored there)
    local anchorY = fill.AnchorPoint.Y
    if anchorY < 1 then
        fill.Position = UDim2.new(fill.Position.X.Scale, fill.Position.X.Offset, 1 - shown * (1 - anchorY), 0)
    end
end]==])
e:replaceLine("if fill.BackgroundColor3 ~= tint then", "if self._rig == nil and fill.BackgroundColor3 ~= tint then -- (2026-11-12, audit client_ui_hud#4) hidden on a rig screen")
e:insertAfter("_stripErrors: number,", [==[
_rigErrors: number, -- (2026-11-12, audit client_ui_hud#42) the rig's / HitInk's errors: dropped after 5, as the strip feed
_hitErrors: number,]==])
e:insertAfter("_stripErrors = 0,", [==[
_rigErrors = 0, -- (2026-11-12, audit client_ui_hud#42)
_hitErrors = 0,]==])
e:insertBefore("warn(string.format(\"[GameplayScreen] CrosshairRig:%s failed, back to the classic crosshair: %s\", method, tostring(result)))", [==[
-- (2026-11-12, audit client_ui_hud#42) a debug Inspect never drops the rig, and a failing call drops it only on the
-- 5th error (as _stripCall): one transient error must not swap the crosshair for the rest of the session
if method == "Inspect" then
    warn("[GameplayScreen] CrosshairRig:Inspect failed: " .. tostring(result))
    return nil
end
self._rigErrors += 1
if self._rigErrors < 5 then
    warn(string.format("[GameplayScreen] CrosshairRig:%s failed (%d): %s", method, self._rigErrors, tostring(result)))
    return nil
end]==])
e:insertBefore("warn(string.format(\"[GameplayScreen] HitInk:%s failed, the enemy-ink border goes on without it: %s\", method, tostring(result)))", [==[
-- (2026-11-12, audit client_ui_hud#42) as the rig: never dropped by a debug Inspect, else only on the 5th error
if method == "Inspect" then
    warn("[GameplayScreen] HitInk:Inspect failed: " .. tostring(result))
    return nil
end
self._hitErrors += 1
if self._hitErrors < 5 then
    warn(string.format("[GameplayScreen] HitInk:%s failed (%d): %s", method, self._hitErrors, tostring(result)))
    return nil
end]==])
e:insertBefore("function GameplayScreen.Destroy(self: GameplayScreen)", [==[
-- (2026-11-12, audit client_ui_hud#56) The keys in force changed (KeyBinds.Changed, MatchHud): the device-dependent
-- parts (the key caps) are written again on the next Step, as a device change does
function GameplayScreen.RefreshKeys(self: GameplayScreen)
    self._device = nil
end
]==], nil, 0)
table.insert(out, e:save())
-- #56b: MatchHud (landed 13:43Z at 2661234697) calls the new public GameplayScreen:RefreshKeys
e = E.open("StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud", 2661234697)
e:replaceLine("(gameplay :: any)._device = nil -- its _stepDevice writes the key caps again next frame",
    "gameplay:RefreshKeys() -- (2026-11-12, audit client_ui_hud#56) GameplayScreen writes its key caps again next frame")
table.insert(out, e:save())
-- #32 dispatchers: warn once on the V1 fallback
e = E.open(S .. "SplattedScreen", 490879802)
e:insertBefore("function Dispatcher.new(host: Host, source: () -> ScreenGui?): DeathScreen", [==[
-- (2026-11-12, audit client_ui_hud#32) the V1 fallback says so, once: a template edit that drops the InkShot design's
-- marks otherwise gives a half-empty death screen without a word
local warnedFallback = false
]==], nil, 0)
e:insertBefore("return V1.new(host :: any, source)", [==[
if not warnedFallback then
    warnedFallback = true
    warn("[SplattedScreen] " .. (if source() == nil then "no screen bound yet" else "the screen is not the InkShot design (SplattedScreenV2.supports)") .. ": the V1 binder draws it")
end]==])
table.insert(out, e:save())
e = E.open(S .. "MapVotingScreen", 4091063874)
e:insertBefore("function Dispatcher.new(gui: ScreenGui, ...: any): any", [==[
-- (2026-11-12, audit client_ui_hud#32) the V1 fallback says so, once (a template edit that drops the vote's marks)
local warnedFallback = false
]==], nil, 0)
e:insertBefore("local Binder = require(Dispatcher.moduleFor(gui)) :: any", [==[
if not warnedFallback and Dispatcher.designOf(gui) == "V1" then
    warnedFallback = true
    warn("[MapVotingScreen] the screen is not the InkShot vote (Version = \"InkShotVote\" + a card's Picture): the V1 binder draws it")
end]==])
table.insert(out, e:save())
e = E.open(S .. "Top5PlayersScreen", 3315166568)
e:insertBefore("function Dispatcher.new(gui: ScreenGui, ...: any): any", [==[
-- (2026-11-12, audit client_ui_hud#32) the V1 fallback says so, once (a template edit that drops the Top3 mark)
local warnedFallback = false
]==], nil, 0)
e:insertBefore("local Binder = require(Dispatcher.moduleFor(gui)) :: any", [==[
if not warnedFallback and Dispatcher.designOf(gui) == "V1" then
    warnedFallback = true
    warn("[Top5PlayersScreen] the screen is not the Top3 design (Version = \"Top3\"): the V1 binder draws it")
end]==])
table.insert(out, e:save())
return table.concat(out, "\n")
