"""Applies the matchmaking (mm-tp) edits to Client.Controllers.EquipController: before/EquipController.lua ->
code/EquipController.lua (exact strings, each once). Adds :OpenPrematch() (BACKEND.md E6, D12).  python3 patch_equip.py
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent
src = (ROOT / "before" / "EquipController.lua").read_text()
EDITS = []


def edit(old, new):
    EDITS.append((old, new))


edit(
    """	DevBridge adds "Key" <KeyCode name> (the bound key handler, as a press of that key) and "Category" <1 | 2>.
]]""",
    """	DevBridge adds "Key" <KeyCode name> (the bound key handler, as a press of that key) and "Category" <1 | 2>.

	(2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, code_map/BACKEND.md E6, D12) PREMATCH: the
	opening pick on a match server. :OpenPrematch() (MatchTripController, at the arrival screen's reveal while the match
	has not started: MatchPhase Waiting / Lobby / Loading) opens the frame with the respawn look's parts (no SPAWN, no
	Back, no hint), the join's blur, and no auto-deploy; every pick is saved into the selected loadout as at join (V3
	D11), so the first spawn takes it. It locks PrematchLead s before Loading ends (PhaseEndsAt), when the phase moves on
	(Intro: MatchMachine spawns everyone), or after PrematchMax s; the lock sends the slots
	(RequestEquipLoadout). The module attribute Prematch = false switches it off (rollback). DevBridge "Preview" takes
	{ Mode = "Prematch" }.
]]""",
)
edit(
    """	Mode: "Respawn" | "Join",
	OpenedAt: number,""",
    """	Mode: "Respawn" | "Join" | "Prematch", -- (2026-10-20, matchmaking) Prematch: the opening pick on a match server
	OpenedAt: number,""",
)
edit(
    """EquipController.AutoDeployDelay = 0.6 -- (2026-10-17, LoadoutSelect D4 A) the join screen deploys this long after its last pick
""",
    """EquipController.AutoDeployDelay = 0.6 -- (2026-10-17, LoadoutSelect D4 A) the join screen deploys this long after its last pick
-- (2026-10-20, matchmaking) the prematch frame: the phases it may stay open in, how long before Loading ends it locks
-- (the picks reach the server before Intro spawns everyone), and how long it may stay open at most
EquipController.PrematchPhases = { Waiting = true, Lobby = true, Loading = true }
EquipController.PrematchLead = 0.5
EquipController.PrematchMax = 90

-- (2026-10-20, matchmaking) pure (specs, Equip/EquipPrematch): may the prematch frame open (the match not started, the
-- switch on, a profile loaded) / must it lock now (Loading ends within PrematchLead s, the phase moved on, or it has
-- been open PrematchMax s; NOT the Deployed attribute: the Studio trip's suspended rotation marks everyone deployed
-- before the match starts, and a match server's rotation never runs); the view's look for a session (the prematch
-- frame wears the respawn look's parts: no SPAWN, Back or hint)
function EquipController.prematchOpens(phase: any, switch: any, source: any): boolean
	return switch ~= false and source ~= "None" and EquipController.PrematchPhases[phase] == true
end
function EquipController.prematchLocks(phase: any, endsAt: any, serverNow: number, _deployed: boolean, openFor: number): boolean
	if EquipController.PrematchPhases[phase] ~= true then
		return true
	end
	if phase == "Loading" and type(endsAt) == "number" and serverNow >= endsAt - EquipController.PrematchLead then
		return true
	end
	return openFor >= EquipController.PrematchMax
end
function EquipController.viewMode(mode: string): string
	return if mode == "Prematch" then "Respawn" else mode
end
""",
)
# show: the respawn look's parts (no SPAWN / Back / hint) with the join's blur
edit(
    """	view:Open(state, { Mode = s.Mode, Header = if v2 then mapHeader() else headerText() }, t)""",
    """	-- (2026-10-20, matchmaking) the prematch frame: the respawn look's parts (no SPAWN, Back or hint), the join's blur
	view:Open(state, { Mode = EquipController.viewMode(s.Mode), Header = if v2 then mapHeader() else headerText() }, t)""",
)
edit(
    """	setBlur(if s.Mode == "Join" then EquipMotion.T.BlurJoin else EquipMotion.T.BlurRespawn)
	bindInput(true)
end""",
    """	setBlur(if s.Mode == "Join" or s.Mode == "Prematch" then EquipMotion.T.BlurJoin else EquipMotion.T.BlurRespawn)
	bindInput(true)
end""",
)
# pad X: SPAWN at join, RESPAWN NOW on respawn, nothing before the match
edit(
    """	elseif code == Enum.KeyCode.ButtonX then
		if s.Mode == "Join" then
			lock("Spawn")
		else""",
    """	elseif code == Enum.KeyCode.ButtonX then
		if s.Mode == "Prematch" then
			return Enum.ContextActionResult.Pass -- (2026-10-20) nothing to spawn into yet: the match starts it
		elseif s.Mode == "Join" then
			lock("Spawn")
		else""",
)
# the watch: the prematch frame locks when the match starts
edit(
    """	if s ~= nil then
		-- the join frame closes by itself when the player got deployed another way or the round's end screens show
		if s.Mode == "Join" and not s.Locked and not s.Preview""",
    """	if s ~= nil and s.Mode == "Prematch" then
		-- (2026-10-20, matchmaking) the opening pick locks just before Intro (everyone spawns then), when the phase moved
		-- on, or after PrematchMax s; the slots go with the first spawn
		if not s.Locked and not s.Preview then
			local endsAt = ReplicatedStorage:GetAttribute(attr(MATCH.PhaseEndsAt, "PhaseEndsAt"))
			if EquipController.prematchLocks(phase, endsAt, Workspace:GetServerTimeNow(), deployed, now() - s.OpenedAt) then
				lock("Intro")
			end
		end
		return
	end
	if s ~= nil then
		-- the join frame closes by itself when the player got deployed another way or the round's end screens show
		if s.Mode == "Join" and not s.Locked and not s.Preview""",
)
# DevBridge Preview { Mode = "Prematch" }
edit(
    """			local mode = if type(argument) == "table" and argument.Mode == "Join" then "Join" else "Respawn"
			if mode == "Join" then
				EquipController:OpenJoin({}, true)
			else""",
    """			local mode = if type(argument) == "table" and argument.Mode == "Join" then "Join" else "Respawn"
			if type(argument) == "table" and argument.Mode == "Prematch" then
				EquipController:OpenPrematch(true) -- (2026-10-20, matchmaking)
			elseif mode == "Join" then
				EquipController:OpenJoin({}, true)
			else""",
)
# the API
edit(
    """-- The lobby's F / SPAWN while the join frame is open (LobbyController.deploy): deploy with the picks.
function EquipController:Confirm(): boolean""",
    """-- (2026-10-20, lobby matchmaking: BACKEND.md E6, D12) The opening pick on a match server: MatchTripController opens it
-- at the arrival screen's reveal while the match has not started (MatchPhase Waiting / Lobby / Loading). Picks are
-- saved into the selected loadout as at join; no SPAWN, Back or auto-deploy; it locks before Intro (see the watch).
-- true = open (or already open as the prematch frame); false = not available (the attribute Prematch = false, not
-- bound, no profile yet, another frame open, the match already started): the first spawn takes the saved loadout.
function EquipController:OpenPrematch(preview: boolean?): boolean
	local s = session
	if s ~= nil and not s.Locked then
		return s.Mode == "Prematch"
	end
	if s ~= nil then
		session = nil -- still fading out: a fresh frame at once
		model = nil
	end
	if preview ~= true then
		local phase = ReplicatedStorage:GetAttribute(attr(MATCH.MatchPhase, "MatchPhase"))
		if not enabled() or not EquipController.prematchOpens(phase, script:GetAttribute("Prematch"), data.Source) then
			return false
		end
	end
	if gui == nil or view == nil then
		return false
	end
	session = {
		Mode = "Prematch",
		OpenedAt = now(),
		DeathKey = nil,
		RespawnAt = nil,
		ReadyAt = nil,
		Locked = false,
		ClosedAt = nil,
		Hidden = false,
		Actions = nil,
		Preview = preview == true,
		Category = nil,
		DeployAt = nil,
		DeployTicket = nil,
	}
	return safeShow(session :: Session)
end

-- The lobby's F / SPAWN while the join frame is open (LobbyController.deploy): deploy with the picks.
function EquipController:Confirm(): boolean""",
)
# Confirm while the prematch frame is open: nothing to deploy into (the match spawns everyone)
edit(
    """	if s.Mode == "Join" then
		lock("Spawn")
		return true
	end
	local respawn = EquipController.RespawnNow""",
    """	if s.Mode == "Join" then
		lock("Spawn")
		return true
	end
	if s.Mode == "Prematch" then
		return false -- (2026-10-20) the match starts it
	end
	local respawn = EquipController.RespawnNow""",
)

for old, new in EDITS:
    count = src.count(old)
    assert count == 1, f"expected once, found {count}: {old[:100]!r}"
    src = src.replace(old, new)

(ROOT / "code" / "EquipController.lua").write_text(src)
print("code/EquipController.lua", len(src.encode()), "bytes")
