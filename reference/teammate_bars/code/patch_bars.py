#!/usr/bin/env python3
"""Teammates' health bars (2026-10-10): received/EnemyBars.lua -> EnemyBars.lua, received/MatchHud.lua -> MatchHud.lua."""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent


class Patch:
    def __init__(self, name: str, out: str):
        self.name = name
        self.out = out
        self.src = (HERE / "received" / f"{name}.lua").read_text()

    def sub(self, old: str, new: str, count: int = 1):
        found = self.src.count(old)
        if found != count:
            sys.exit(f"{self.name}: expected {count} x {old[:80]!r}, found {found}")
        self.src = self.src.replace(old, new)

    def save(self):
        (HERE / f"{self.out}.lua").write_text(self.src)
        print("ok", self.out, len(self.src))


p = Patch("EnemyBars", "EnemyBars")
p.sub(
    """		EnemyBars.new(options) -> EnemyBars
		  options = { Store, Template: GuiObject?, Parent: Instance?, Attachment: ((id, name) -> Attachment?)? }
		:OnHit(victimId, now)    :Step(frame)    frame = { Now, Dt, Camera: Camera?, Aiming: boolean? }
		:Hide()    :Inspect()    :Destroy()
]]""",
    """	(2026-10-10, user request: "Make it so that a user can also see their teammates health as well"; the user's answers:
	over their heads, only when hurt, hidden behind walls) Teammates get the same bar over their heads ("TeamBar" N in
	the same folder): its fill (and the hit line's glow) painted in the team's ink, their name above it. A teammate's
	bar shows while they are below full health (HP / MaxHP under TeamFullAt) and shrinks away once they heal up; the
	same rules as an enemy's otherwise (alive, on screen, within MaxDistance, not swimming hidden in ink, a wall hides
	it), never aimed at. At most TeamMax, the most hurt first. A hit drains, ghosts and flashes like an enemy's.

		EnemyBars.new(options) -> EnemyBars
		  options = { Store, Template: GuiObject?, Parent: Instance?, Attachment: ((id, name) -> Attachment?)? }
		:OnHit(victimId, now)    :Step(frame)    frame = { Now, Dt, Camera: Camera?, Aiming: boolean? }
		:Hide()    :Inspect() -> { Bars (enemies), Team (teammates, 2026-10-10), Aimed }    :Destroy()
]]""",
)
p.sub(
    """	Fraction: number,
	GhostFraction: number,
	GhostHoldUntil: number,
	Factor: number,
	Adornee: Attachment?,
}
""",
    """	Fraction: number,
	GhostFraction: number,
	GhostHoldUntil: number,
	Factor: number,
	Adornee: Attachment?,
	-- (2026-10-10) a teammate's bar is painted in the team's ink
	FillGradient: UIGradient?, -- the fill's shading (the authored salmon on an enemy's bar)
	Glow: GuiObject?, -- the hit line's glow (Flash.Glow)
	Tint: Color3?, -- the ink it is painted in (nil: as authored)
}
""",
)
p.sub(
    """EnemyBars.Lift = 0.55 -- studs above the head-top attachment
""",
    """EnemyBars.Lift = 0.55 -- studs above the head-top attachment
EnemyBars.TeamMax = 9 -- (2026-10-10) teammates' bars at once (a 10 v 10 team), the most hurt first
EnemyBars.TeamFullAt = 0.995 -- (2026-10-10) a teammate at or above this HP fraction counts as healed: no bar
""",
)
p.sub(
    """	_bars: { Bar },
	_hp: { [number]: number },""",
    """	_bars: { Bar },
	_teamBars: { Bar }, -- (2026-10-10) the teammates' bars
	_hp: { [number]: number },""",
)
p.sub(
    """		_bars = {},
		_hp = {},""",
    """		_bars = {},
		_teamBars = {},
		_hp = {},""",
)
p.sub(
    """local function newBar(self: EnemyBars, index: number): Bar?""",
    """local function newBar(self: EnemyBars, index: number, kind: string): Bar?""",
)
p.sub(
    """	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyBar" .. index
""",
    """	local gui = Instance.new("BillboardGui")
	gui.Name = (if kind == "Team" then "TeamBar" else "EnemyBar") .. index
""",
)
p.sub(
    """	gui.Parent = folder
	return {
		Gui = gui,""",
    """	gui.Parent = folder
	local fillGradient = if fill ~= nil then (fill :: GuiObject):FindFirstChildOfClass("UIGradient") else nil
	local glow = if flash ~= nil then (flash :: GuiObject):FindFirstChild("Glow") else nil
	return {
		Gui = gui,""",
)
p.sub(
    """		Factor = -1,
		Adornee = nil,
	}
end
""",
    """		Factor = -1,
		Adornee = nil,
		FillGradient = fillGradient,
		Glow = if glow ~= nil and glow:IsA("GuiObject") then glow else nil,
		Tint = nil,
	}
end

-- (2026-10-10) Paints a teammate's bar in the team's ink: the fill's shading (light top, the ink, a darker bottom, like
-- the authored salmon's) and the hit line's glow.
local function paint(bar: Bar, ink: Color3)
	if bar.Tint == ink then
		return
	end
	bar.Tint = ink
	local white, black = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
	local gradient = bar.FillGradient
	if gradient ~= nil then
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ink:Lerp(white, 0.18)),
			ColorSequenceKeypoint.new(0.45, ink),
			ColorSequenceKeypoint.new(1, ink:Lerp(black, 0.32)),
		})
	elseif bar.Fill ~= nil then
		(bar.Fill :: GuiObject).BackgroundColor3 = ink
	end
	local glow = bar.Glow
	if glow ~= nil then
		glow.BackgroundColor3 = ink:Lerp(white, 0.45)
	end
end
""",
)

# --- Step: teammates as a second pool -----------------------------------------------------------------------------
p.sub(
    """	local candidates: { Candidate } = {}
	local aimed: number? = nil""",
    """	local candidates: { Candidate } = {}
	local teamCandidates: { Candidate } = {} -- (2026-10-10) hurt teammates
	local aimed: number? = nil""",
)
p.sub(
    """			if localTeam ~= 0 and entry.TeamId == localTeam then
				continue
			end
			local ok, info = pcall(CharacterState.GetInfo, entry.State)""",
    """			-- (2026-10-10) a teammate: only while below full health (then the same visibility rules, never aimed at)
			local teammate = localTeam ~= 0 and entry.TeamId == localTeam
			local fraction = clamp01(entry.HP / math.max(entry.MaxHP, 1))
			if teammate and fraction >= EnemyBars.TeamFullAt then
				continue
			end
			local ok, info = pcall(CharacterState.GetInfo, entry.State)""",
)
p.sub(
    """			if blocked(self, eye, position) then
				continue -- (2026-10-07) behind a wall
			end
""",
    """			if blocked(self, eye, position) then
				continue -- (2026-10-07) behind a wall
			end
			if teammate then
				table.insert(teamCandidates, { Id = id, Attachment = anchor, Fraction = fraction, Rank = fraction })
				continue
			end
""",
)
p.sub(
    """			table.insert(candidates, {
				Id = id,
				Attachment = anchor,
				Fraction = clamp01(entry.HP / math.max(entry.MaxHP, 1)),
				Rank = if recent then now - math.max(hurt or -math.huge, lastAim or -math.huge) else math.huge,
			})""",
    """			table.insert(candidates, {
				Id = id,
				Attachment = anchor,
				Fraction = fraction,
				Rank = if recent then now - math.max(hurt or -math.huge, lastAim or -math.huge) else math.huge,
			})""",
)
# the assignment + animation becomes stepBars (shared by both pools)
p.sub(
    """		if candidate.Id == aimed or candidate.Rank < math.huge then
			wanted[candidate.Id] = candidate
			count += 1
		end
	end
	-- bars keep their enemy; free bars take new ones
	local held: { [number]: Bar } = {}
	for _, bar in self._bars do""",
    """		if candidate.Id == aimed or candidate.Rank < math.huge then
			wanted[candidate.Id] = candidate
			count += 1
		end
	end
	stepBars(self, self._bars, wanted, EnemyBars.Max, "Enemy", now, dt)
	-- (2026-10-10) the teammates' bars: the most hurt first, in the team's ink
	table.sort(teamCandidates, function(a: Candidate, b: Candidate): boolean
		if a.Rank ~= b.Rank then
			return a.Rank < b.Rank
		end
		return a.Id < b.Id
	end)
	local teamWanted: { [number]: Candidate } = {}
	for index, candidate in teamCandidates do
		if index > EnemyBars.TeamMax then
			break
		end
		teamWanted[candidate.Id] = candidate
	end
	local ink = if localTeam ~= 0 then store:TeamColor(localTeam) else nil
	for _, bar in self._teamBars do
		if ink ~= nil then
			paint(bar, ink)
		end
	end
	stepBars(self, self._teamBars, teamWanted, EnemyBars.TeamMax, "Team", now, dt)
	for _, bar in self._teamBars do
		if ink ~= nil then
			paint(bar, ink) -- a bar made this frame
		end
	end
end

--[[
	(2026-10-10, from Step) One pool of bars (the enemies' or the teammates'): bars keep their combatant, free bars take
	new ones (at most `max`), then every bar grows / shrinks, drains, ghosts and flashes.
]]
function stepBars(self: EnemyBars, bars: { Bar }, wanted: { [number]: Candidate }, max: number, kind: string, now: number, dt: number)
	local store = self._store
	-- bars keep their combatant; free bars take new ones
	local held: { [number]: Bar } = {}
	for _, bar in bars do""",
)
p.sub(
    """		if held[id] == nil then
			local free: Bar? = nil
			for _, bar in self._bars do
				if (bar.Id == nil or wanted[bar.Id :: number] == nil) and bar.Shown <= 0 then
					free = bar
					break
				end
			end
			if free == nil and #self._bars < EnemyBars.Max then
				free = newBar(self, #self._bars + 1)
				if free ~= nil then
					table.insert(self._bars, free)
				end
			end""",
    """		if held[id] == nil then
			local free: Bar? = nil
			for _, bar in bars do
				if (bar.Id == nil or wanted[bar.Id :: number] == nil) and bar.Shown <= 0 then
					free = bar
					break
				end
			end
			if free == nil and #bars < max then
				free = newBar(self, #bars + 1, kind)
				if free ~= nil then
					table.insert(bars, free)
				end
			end""",
)
p.sub(
    """	for _, bar in self._bars do
		local candidate = if bar.Id ~= nil then wanted[bar.Id :: number] else nil
		local isHeld = candidate ~= nil and held[candidate.Id] == bar
		-- a splatted or departed enemy's bar goes at once (its puppet may already be recycled)""",
    """	for _, bar in bars do
		local candidate = if bar.Id ~= nil then wanted[bar.Id :: number] else nil
		local isHeld = candidate ~= nil and held[candidate.Id] == bar
		-- a splatted or departed combatant's bar goes at once (its puppet may already be recycled)""",
)
p.sub(
    """type Candidate = { Id: number, Attachment: Attachment, Fraction: number, Rank: number }
""",
    """type Candidate = { Id: number, Attachment: Attachment, Fraction: number, Rank: number }

local stepBars: (self: EnemyBars, bars: { Bar }, wanted: { [number]: Candidate }, max: number, kind: string, now: number, dt: number) -> ()
""",
)
p.sub(
    """-- Every bar away at once (the HUD hides: the map, a menu, the death screen).
function EnemyBars.Hide(self: EnemyBars)
	for _, bar in self._bars do
		bar.Shown = 0
		bar.Id = nil
		bar.Adornee = nil
		bar.Gui.Adornee = nil
		if bar.Gui.Enabled then
			bar.Gui.Enabled = false
		end
	end""",
    """-- Every bar away at once (the HUD hides: the map, a menu, the death screen); (2026-10-10) the teammates' too.
function EnemyBars.Hide(self: EnemyBars)
	for _, pool in { self._bars, self._teamBars } do
		for _, bar in pool do
			bar.Shown = 0
			bar.Id = nil
			bar.Adornee = nil
			bar.Gui.Adornee = nil
			if bar.Gui.Enabled then
				bar.Gui.Enabled = false
			end
		end
	end""",
)
p.sub(
    """export type Inspection = {
	Bars: { { Id: number, Fill: number, Shown: number, Ghost: number, Flash: boolean, Name: string? } },
	Aimed: number?,
}

function EnemyBars.Inspect(self: EnemyBars): Inspection
	local bars = {}
	for _, bar in self._bars do
		if bar.Id ~= nil and bar.Gui.Enabled then
			table.insert(bars, {
				Id = bar.Id :: number,
				Fill = math.floor(bar.Fraction * 100 + 0.5) / 100,
				Shown = math.floor(bar.Shown * 100 + 0.5) / 100,
				Ghost = math.floor(bar.GhostFraction * 100 + 0.5) / 100, -- (2026-10-07)
				Flash = bar.Flash ~= nil and (bar.Flash :: GuiObject).Visible,
				Name = if bar.Name ~= nil then (bar.Name :: TextLabel).Text else nil,
			})
		end
	end
	table.sort(bars, function(a, b)
		return a.Id < b.Id
	end)
	return { Bars = bars, Aimed = self._aimed }
end""",
    """export type BarView = { Id: number, Fill: number, Shown: number, Ghost: number, Flash: boolean, Name: string?, Tint: Color3? }

export type Inspection = {
	Bars: { BarView }, -- the enemies'
	Team: { BarView }, -- (2026-10-10) the teammates'
	Aimed: number?,
}

local function viewsOf(pool: { Bar }): { BarView }
	local bars: { BarView } = {}
	for _, bar in pool do
		if bar.Id ~= nil and bar.Gui.Enabled then
			table.insert(bars, {
				Id = bar.Id :: number,
				Fill = math.floor(bar.Fraction * 100 + 0.5) / 100,
				Shown = math.floor(bar.Shown * 100 + 0.5) / 100,
				Ghost = math.floor(bar.GhostFraction * 100 + 0.5) / 100, -- (2026-10-07)
				Flash = bar.Flash ~= nil and (bar.Flash :: GuiObject).Visible,
				Name = if bar.Name ~= nil then (bar.Name :: TextLabel).Text else nil,
				Tint = bar.Tint,
			})
		end
	end
	table.sort(bars, function(a, b)
		return a.Id < b.Id
	end)
	return bars
end

function EnemyBars.Inspect(self: EnemyBars): Inspection
	return { Bars = viewsOf(self._bars), Team = viewsOf(self._teamBars), Aimed = self._aimed }
end""",
)
p.sub(
    """		folder:Destroy()
		self._folder = nil
	end
	table.clear(self._bars)
end""",
    """		folder:Destroy()
		self._folder = nil
	end
	table.clear(self._bars)
	table.clear(self._teamBars)
end""",
)
p.save()

# --- MatchHud: the doc line only (EnemyBars is stepped as before) ------------------------------------------------
m = Patch("MatchHud", "MatchHud")
m.sub(
    """	Screens/EnemyBars (health bars over enemies: aimed at, or hurt in the last seconds). :MountMinimap puts""",
    """	Screens/EnemyBars (health bars over enemies: aimed at, or hurt in the last seconds; (2026-10-10) and over
	teammates while they are below full health, in the team's ink). :MountMinimap puts""",
)
m.save()
