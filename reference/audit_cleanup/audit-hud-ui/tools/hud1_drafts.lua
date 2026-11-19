-- (2026-11-12, audit-hud-ui) client_ui_hud#1 (+ #3, #22) drafts. Paste each PART into execute_luau (Edit) after
-- tools/studio_session.lua. They only SAVE drafts (ServerStorage.DevTools.HudAuditDrafts); H.land(path) puts one live.
-- Expected draft checksums (base -> draft), matching drafts/*.lua rebuilt from the log on 12:58Z
-- (13:40Z: EnemyBars, Store, Announce and MatchHud gained #14 / #59 / #2 / #56 hunks: recompute after the rebuild):
--   EnemyBars 1299929134 -> 374964257          Final.Announce 1286145070 -> 1971328457
--   (Announce and Store changed again at 13:25Z: StreakVersion; recompute)
--   Final.XPFeed 386893762 -> 1312951406       Final.Roster 70161924 -> 4175451668
--   Cards 495241782 -> 1570574898              Store 4243656760 -> 1715249263
--   LeaderboardScreen 1704969727 -> 4275691200 MatchHud 3525177792 -> 2377110046
--   KeyHints 3584299131 -> 2241947580          GameplayHUDNew 3942381390 -> 1651077763
--   Trythis 1152125194 -> 413383518

-------------------------------------------------------------------------------- PART 1
local H = _G.HudAudit
local E = H.E
local P = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud."
local out = {}
local e = E.open(P .. "Screens.EnemyBars", 1299929134)
e:insertAfter("EnemyBars.TeamFullAt = 0.995 -- (2026-10-10) a teammate at or above this HP fraction counts as healed: no bar",
	"EnemyBars.RayPeriod = 0.1 -- (2026-11-12, audit client_ui_hud#1) seconds a line-of-sight answer stands (10 rays a second per combatant)", nil, 0)
e:insertAfter("_designHeight: number,", [==[
_rayAt: { [number]: number }, -- (2026-11-12, audit client_ui_hud#1) when each combatant's line of sight was last cast (frame clock)
_rayHit: { [number]: boolean }, -- the answer then: the map was in the way
_rayMap: Instance?, -- the map the ray's filter holds
_away: boolean, -- (2026-11-12, audit client_ui_hud#3) Hide ran and no Step since: every bar is already off]==])
e:insertAfter("_designHeight = if type(designHeight) == \"number\" and designHeight > 0 then designHeight else DESIGN_HEIGHT,", [==[
_rayAt = {},
_rayHit = {},
_rayMap = nil,
_away = false,]==])
e:replace("local function blocked(self: EnemyBars, eye: Vector3, position: Vector3): boolean", "return result ~= nil", [==[
local function blocked(self: EnemyBars, eye: Vector3, position: Vector3, id: number, now: number): boolean
    local map = Workspace:FindFirstChild("ActiveMap")
    if map == nil then
        return false
    end
    -- (2026-11-12, audit client_ui_hud#1) one ray per combatant per RayPeriod (10 a second), not every frame: the last
    -- answer stands until then (a bar shows / hides up to 0.1 s late at a wall's edge); the filter is set once per map
    -- instead of a new table per ray
    local castAt = self._rayAt[id]
    if castAt ~= nil and now >= castAt and now - castAt < EnemyBars.RayPeriod then
        return self._rayHit[id] == true
    end
    local params = self._ray
    if self._rayMap ~= map then
        self._rayMap = map
        params.FilterType = Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances = { map }
    end
    local direction = position - eye
    local result = Workspace:Raycast(eye, direction * 0.97, params)
    self._rayAt[id] = now
    self._rayHit[id] = result ~= nil
    return result ~= nil]==], nil, 0)
e:replaceLine("if blocked(self, eye, position) then", "if blocked(self, eye, position, id, now) then")
e:insertAfter("function EnemyBars.Step(self: EnemyBars, frame: FrameInfo)",
	"    self._away = false -- (2026-11-12, audit client_ui_hud#3) bars may show again (the next Hide hides them)", nil, 0)
e:insertAfter("self._away = false -- (2026-11-12, audit client_ui_hud#3) bars may show again (the next Hide hides them)", [==[
-- (2026-11-12, audit client_ui_hud#40) the bars' folder was destroyed from outside: its pooled BillboardGuis died
-- with it, so both pools start over (newBar makes a new folder); else no bar would show again until a rebuild
local folder = self._folder
if folder ~= nil and folder.Parent == nil then
    self._folder = nil
    table.clear(self._bars)
    table.clear(self._teamBars)
end]==])
e:insertAfter("function EnemyBars.Hide(self: EnemyBars)", [==[
    -- (2026-11-12, audit client_ui_hud#3) MatchHud calls this every frame while the HUD is away: after the first call
    -- every bar is already off (only Step shows bars again), so the other frames write nothing
    if self._away then
        return
    end
    self._away = true]==], nil, 0)
e:insertBefore("function EnemyBars.Destroy(self: EnemyBars)", [==[
-- (2026-11-12, audit client_ui_hud#14) A new match (MatchHud's noteMatch): the per-combatant memory starts over, so
-- ids the store has dropped (combatant ids are never reused) leave these tables too
function EnemyBars.Reset(self: EnemyBars)
    table.clear(self._hp)
    table.clear(self._hurtAt)
    table.clear(self._before)
    table.clear(self._aimedAt)
    table.clear(self._rayAt)
    table.clear(self._rayHit)
    self._aimed = nil
end
]==], nil, 0)
table.insert(out, e:save())
e = E.open(P .. "Screens.GameplayHUDNew.Final.Announce", 1286145070)
e:insertAfter("_source: string?, -- where the last streak came from: \"Store\" | \"KillFeats\"", [==[
_scanVersion: number?, -- (2026-11-12, audit client_ui_hud#1) the Store's RosterVersion at the last streak / 1st scan
_scanStreaks: number?, -- and its StreakVersion
_scanDirty: boolean, -- a splat event or a reset since that scan (KillFeats' streaks move with the events)]==])
e:insertAfter("_source = nil,", [==[
_scanVersion = nil,
_scanStreaks = nil,
_scanDirty = true,]==])
e:insertAfter("self._lastFirst = -math.huge", "self._scanDirty = true -- (2026-11-12, audit client_ui_hud#1) the streaks start over: scan again", 1)
e:insertAfter("self._lastFirst = -math.huge", "self._scanDirty = true -- (2026-11-12, audit client_ui_hud#1)", 2)
e:replace("local ok, entries = pcall(function(): any", "end", [==[
-- (2026-11-12, audit client_ui_hud#1) the streaks and the 1st move only with the roster (kills / deaths bump
-- RosterVersion), the Store's Streak attribute (StreakVersion) or a splat event (KillFeats): scan then, not every frame
-- (Participants() sorts a new list per call)
local version = store.RosterVersion
local streaks = (store :: any).StreakVersion -- the Store's Streak attribute (not a roster field)
if self._scanDirty or version == nil or version ~= self._scanVersion or streaks ~= self._scanStreaks then
    self._scanDirty = false
    self._scanVersion = version
    self._scanStreaks = streaks
    local ok, entries = pcall(store.Participants, store)
    if ok and type(entries) == "table" then
        watchStreaks(self, entries, now)
        watchLeader(self, entries, now)
    end
end]==])
e:insertAfter("function Announce.OnEvent(self: Announce, name: string, payload: any, now: number)", [==[
    if name == "CombatantEliminated" then
        self._scanDirty = true -- (2026-11-12, audit client_ui_hud#1) KillFeats' streaks moved: scan on the next Step
    end]==], nil, 0)
table.insert(out, e:save())
return table.concat(out, "\n")

-------------------------------------------------------------------------------- PART 2
local H = _G.HudAudit
local E = H.E
local P = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud."
local out = {}
local e = E.open(P .. "Screens.GameplayHUDNew.Final.XPFeed", 386893762)
e:replace("local numText = string.format(\"%d\", n)", "end", [==[
-- (2026-11-12, audit client_ui_hud#1) the RichText only when the number, its gold or its punch size changed (it was
-- rebuilt twice a frame per line, ~20 gsubs each); the three labels are this line's own clones, only this writes them
if line.MarkN ~= n or line.MarkGold ~= counting or line.MarkSize ~= sizeTag then
    line.MarkN, line.MarkGold, line.MarkSize = n, counting, sizeTag
    local numText = string.format("%d", n)
    local plain = markup(line.Pre, numText, line.Post, nil, sizeTag)
    setText(line.Text, markup(line.Pre, numText, line.Post, if counting then GOLD_HEX else nil, sizeTag))
    setText(line.Shade, plain)
    setText(line.Glint, plain)
end
setSize(line.Text, size)
setSize(line.Shade, size)
setSize(line.Glint, size)]==])
table.insert(out, e:save())
e = E.open(P .. "Screens.GameplayHUDNew.Final.Roster", 70161924)
e:insertAfter("_viewKey: string,", [==[
_viewVersion: number?, -- (2026-11-12, audit client_ui_hud#1) the view's key, part by part (no string built every frame)
_viewSlots: number?,
_viewLocal: number?,
_viewOnLast: boolean?,]==])
e:insertAfter("_viewKey = \"\",", [==[
_viewVersion = nil,
_viewSlots = nil,
_viewLocal = nil,
_viewOnLast = nil,]==])
e:replace("local key = string.format(\"%s|%d|%s|%s\", tostring(version), slots, tostring(localId), tostring(onLast))",
	"if version == nil or key ~= self._viewKey or self._view == nil then", [==[
-- (2026-11-12, audit client_ui_hud#1) the key's parts compared one by one: no string built every frame
if version == nil or self._view == nil or version ~= self._viewVersion or slots ~= self._viewSlots
    or localId ~= self._viewLocal or onLast ~= self._viewOnLast then]==])
e:replaceLine("self._viewKey = key", "self._viewVersion, self._viewSlots, self._viewLocal, self._viewOnLast = version, slots, localId, onLast")
table.insert(out, e:save())
e = E.open(P .. "Screens.GameplayHUDNew.Cards", 495241782)
e:insertAfter("local weapons, skins, tiers, titles, badges = {}, {}, {}, {}, {}",
	"local sq, hd = gunBox(root, false), gunBox(root, true) -- (2026-11-12, audit client_ui_hud#1) once a frame, not per card")
e:replaceLine("local sq, hd = gunBox(self._root, false), gunBox(self._root, true)", "-- (the gun boxes sq / hd are read once a frame, above the loop)")
table.insert(out, e:save())
e = E.open(P .. "Store", 4243656760)
e:sub("ColorVersion (team or ink colours).", "ColorVersion (team or ink colours),\n\tScoresVersion ((2026-11-12) MatchScoreUpdated and score clears: the CTF board's captures), StreakVersion ((2026-11-12)\n\tthe Streak attribute).")
e:insertAfter("ColorVersion: number,", [==[
ScoresVersion: number, -- (2026-11-12, audit client_ui_hud#22) MatchScoreUpdated arrivals and score clears
StreakVersion: number, -- (2026-11-12, audit client_ui_hud#1) the Streak attribute's changes (the Final HUD's streak lines)]==])
e:insertAfter("ColorVersion = 0,", [==[
ScoresVersion = 0,
StreakVersion = 0,]==])
e:replace("if name == ATTR.TeamId or name == ATTR.PaintOwnerId then", "end", [==[
if name == ATTR.TeamId or name == ATTR.PaintOwnerId then
    self.ColorVersion += 1
end
if name == STREAK then
    self.StreakVersion += 1 -- (2026-11-12, audit client_ui_hud#1) Streak is no roster field: its own counter
end]==])
e:insertAfter("table.clear(match.CombatantScores)", "self.ScoresVersion += 1 -- (2026-11-12, audit client_ui_hud#22)")
e:insertBefore("return gains", "self.ScoresVersion += 1 -- (2026-11-12, audit client_ui_hud#22)")
e:insertAfter("self.Profile = nil", "self.ScoresVersion += 1")
e:insertAfter("match.MatchId = if type(value) == \"string\" and value ~= \"\" then value else nil", [==[
-- (2026-11-12, audit client_ui_hud#14) a new match: entries whose record went before it leave the store (ids are never
-- reused, so every bot and leaver of the session would stay); within a match they still name a leaver
if match.MatchId ~= nil and before ~= match.MatchId then
    local pruned = false
    for id, entry in self.Combatants do
        if not entry.Present then
            self.Combatants[id] = nil
            pruned = true
        end
    end
    if pruned then
        self.RosterVersion += 1
        self.Version += 1
    end
end]==])
e:replace("elseif name == MATCH.PhaseEndsAt then", "match.MatchEndsAt = num(value)", [==[
elseif name == MATCH.PhaseEndsAt then
    -- (2026-11-12, audit client_ui_hud#59) end-time changes are changes too (Bindings bumps Version on them)
    before = match.PhaseEndsAt
    match.PhaseEndsAt = num(value)
    return before ~= match.PhaseEndsAt
elseif name == MATCH.MatchEndsAt then
    before = match.MatchEndsAt
    match.MatchEndsAt = num(value)
    return before ~= match.MatchEndsAt]==])
table.insert(out, e:save())
e = E.open(P .. "Screens.LeaderboardScreen", 1704969727)
e:insertAfter("_key: string?,", "_keyParts: { any }, -- (2026-11-12, audit client_ui_hud#22) the key's parts at the last rebuild (compared one by one)")
e:insertAfter("_key = nil,", "_keyParts = {},")
e:sub("local extra = if match.ModeId == CTF_MODE then store.Version else 0",
	"local extra = if match.ModeId == CTF_MODE then ((store :: any).ScoresVersion or store.Version) else 0 -- (2026-11-12, audit #22)")
e:replace("local key = keyOf(self._store)", "end", [==[
-- (2026-11-12, audit client_ui_hud#22 / #1) the key's parts compared one by one (no string built every frame); in
-- Capture the Flag the captures' own counter (Store.ScoresVersion) instead of every store change (HP, ink ...)
local store = self._store
local match = store.Match
local parts = self._keyParts
local extra = if match.ModeId == CTF_MODE then ((store :: any).ScoresVersion or store.Version) else 0
if self._key == nil or parts[1] ~= store.RosterVersion or parts[2] ~= store.ColorVersion
    or parts[3] ~= store.Player.CombatantId or parts[4] ~= match.ModeId or parts[5] ~= extra then
    parts[1], parts[2], parts[3], parts[4], parts[5] = store.RosterVersion, store.ColorVersion, store.Player.CombatantId, match.ModeId, extra
    self._key = keyOf(store)
    self:_rebuild()
end]==])
table.insert(out, e:save())
return table.concat(out, "\n")

-------------------------------------------------------------------------------- PART 3 (peer files: weapon inspect)
local H = _G.HudAudit
local E = H.E
local P = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud"
local out = {}
local e = E.open(P, 3525177792)
e:replace("local ok, err = pcall(function(): string?", "end)", [==[
-- (2026-11-12, audit client_ui_hud#1) the body itself: no wrapper closure per call (about 13 screens a frame)
local ok, err = pcall(body)]==], 3)
e:insertAfter("self._matchId = matchId", "table.clear(self._errors) -- (2026-11-12, audit client_ui_hud#2) a new match: every screen and hook gets its 5 tries back")
e:insertAfter("self._feats:Reset()", [==[
-- (2026-11-12, audit client_ui_hud#14) and the enemy bars' per-combatant memory (the store drops the old match's leavers)
local bars = self._screens.EnemyBars
if bars ~= nil then
    bars:Reset()
end]==])
table.insert(out, e:save())
e = E.open(P .. ".KeyHints", 3584299131)
e:replaceLine("function KeyHints.text(action: string, device: Device): string", "local function resolve(action: string, device: Device): string")
e:insertBefore("return KeyHints", [==[
-- (2026-11-12, audit client_ui_hud#1) The HUD asks for about 20 key caps a frame. Each answer is kept until the keys can
-- have changed: KeyBinds.Changed (a rebind in Settings), KeyBinds' Enabled switch, a pad connected / disconnected (its
-- style), and at most CacheSeconds in any case (a backstop for anything else the glyphs read). Touch is never cached.
KeyHints.CacheSeconds = 0.5
local cache: { [string]: { [string]: { Text: string, At: number } } } = { KeyboardMouse = {}, Gamepad = {} }
local cacheEnabled: boolean? = nil
local function forget()
    for _, entries in cache do
        table.clear(entries)
    end
end
KeyBinds.Changed:Connect(forget)
UserInputService.GamepadConnected:Connect(forget)
UserInputService.GamepadDisconnected:Connect(forget)

-- The key-cap text of `action` on `device` ("" on touch or when nothing is known).
function KeyHints.text(action: string, device: Device): string
    local entries = cache[device]
    if entries == nil then
        return resolve(action, device)
    end
    local enabled = KeyBinds.IsEnabled()
    if enabled ~= cacheEnabled then
        cacheEnabled = enabled
        forget()
    end
    local now = os.clock()
    local hit = entries[action]
    if hit ~= nil and now >= hit.At and now - hit.At < KeyHints.CacheSeconds then
        return hit.Text
    end
    local text = resolve(action, device)
    if hit ~= nil then
        hit.Text, hit.At = text, now
    else
        entries[action] = { Text = text, At = now }
    end
    return text
end

]==], nil, 0)
table.insert(out, e:save())
e = E.open(P .. ".Screens.GameplayHUDNew", 3942381390)
e:insertBefore("local function config(name: string): any",
	"local CONFIGS: { [string]: any } = {} -- (2026-11-12, audit client_ui_hud#1) each config module required once: the HUD reads two or three a frame", nil, 0)
e:insertAfter("local function config(name: string): any", [==[
    local cached = CONFIGS[name]
    if cached ~= nil then
        return cached
    end]==], nil, 0)
e:replaceLine("local ok, value = pcall(require, module)", [==[
local ok, value = pcall(require, module)
if ok and value ~= nil then
    CONFIGS[name] = value
end]==])
e:replaceLine("local BASE: { [Instance]: number } = setmetatable({}, { __mode = \"k\" }) :: any", [==[
-- (2026-11-12, audit client_ui_hud#19) strong keys: a weak table keyed by Instance loses an entry whenever the part's Lua
-- wrapper is collected while the part lives (a half see-through label then drew opaque); Destroy forgets this HUD's parts
local BASE: { [Instance]: number } = {}]==])
e:insertAfter("for _, d in self._root:GetDescendants() do",
    "    BASE[d] = nil -- (2026-11-12, audit client_ui_hud#19) the strong table forgets this HUD's parts")
e:replaceLine("if not processed and io.KeyCode == Enum.KeyCode.Z and self._visible then", [==[
-- (2026-11-12, audit client_ui_hud#18) only while the HUD is on screen: MatchHud stops stepping it in the lobby, on the
-- death screen and the results (Visible is always true there), and UiScreens turns the ScreenGui off
if not processed and io.KeyCode == Enum.KeyCode.Z and self._visible and self._gui.Enabled then]==])
table.insert(out, e:save())
e = E.open(P .. ".Screens.GameplayHUDNew.Trythis", 1152125194)
e:insertBefore("-- keys and pad buttons held for `action` (HudKeycaps' list when it is there)", [==[
-- (2026-11-12, audit client_ui_hud#1) held() runs per key hint per frame: its fallback keys and the key test are made
-- once here, not a new table and closure on every call
local HELD_FALLBACK: { [string]: Enum.KeyCode } = { Settings = Enum.KeyCode.K, Scoreboard = Enum.KeyCode.Tab, SubWeapon = Enum.KeyCode.G, Lobby = Enum.KeyCode.L, Inspect = Enum.KeyCode.V }
local NO_KEYS: { any } = {}
local function keyDown(key: any): boolean
    if key.Value >= 1000 then
        return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, key)
    end
    return UserInputService:IsKeyDown(key)
end
]==], nil, 0)
e:replaceLine("local list: { any } = {}", "local list: { any } = NO_KEYS -- (2026-11-12) only read, never changed")
e:replaceLine("local fallback = { Settings = Enum.KeyCode.K, Scoreboard = Enum.KeyCode.Tab, SubWeapon = Enum.KeyCode.G, Lobby = Enum.KeyCode.L, Inspect = Enum.KeyCode.V }",
	"local fallback = HELD_FALLBACK")
e:replace("local ok, down = pcall(function()", "end)", "local ok, down = pcall(keyDown, key)")
table.insert(out, e:save())
return table.concat(out, "\n")

-------------------------------------------------------------------------------- PART 0 (rollback copy for SplatWipe, landed 12:33Z)
-- Rebuilds SplatWipe's exact before text in memory by undoing the meta#1 hunk (nothing live changes), checks it is
-- 787736137 and stores it as ServerStorage.AuditRollback.Hud.SplatWipe_before (AfterSum = the live 3176759212).
local H = _G.HudAudit
local e = H.E.open("StarterPlayer.StarterPlayerScripts.Client.UI.SplatWipe", 3176759212)
local i = e:find("-- (2026-11-12, audit client_ui_meta#1 = fix 8) One droplet spray per layer, reused by every wipe (InkSplatter keeps one")
assert(e.Lines[i + 17] == "end", "unexpected block end")
e:splice(i, i + 17, {})
e:sub("Spray = sprayFor(layer), -- (2026-11-12, audit fix 8) one per layer, reused", "Spray = InkSplat.Spray.new(layer),")
assert(H.sum(e:text()) == 787736137, "rebuilt before text differs: " .. H.sum(e:text()))
H.recordBefore(e.Inst, e:text())
H.recordAfter(e.Inst)
return "SplatWipe_before stored"
