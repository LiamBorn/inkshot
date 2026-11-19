-- path: ServerScriptService.Server.Services.MovementValidationService.MovementValidator
-- server_match#21: a non-finite sampled position (NaN / infinity) skipped every check: it is a teleport now (reported,
-- pulled back to the last recorded position, never recorded). Chained after the D4 reader hunk.
return {
	{ [==[local function distrust(track: Track, now: number, kind: ("Lag" | "CatchUp")?)]==], [==[-- (audit 2026-11-12, server_match#21) every component a real number (no NaN, no infinity)
local function finite(v: Vector3): boolean
⇥return v.X == v.X
⇥⇥and v.Y == v.Y
⇥⇥and v.Z == v.Z
⇥⇥and math.abs(v.X) < math.huge
⇥⇥and math.abs(v.Y) < math.huge
⇥⇥and math.abs(v.Z) < math.huge
end

local function distrust(track: Track, now: number, kind: ("Lag" | "CatchUp")?)]==] },
	{ [==[⇥local track = self:_track(id, now)
⇥self:_noteState(track, id, state, now)
]==], [==[⇥local track = self:_track(id, now)
⇥-- (audit 2026-11-12, server_match#21) a non-finite position would slip past every check below (NaN compares false):
⇥-- a teleport, pulled back to the last recorded position, never recorded
⇥if not finite(position) then
⇥⇥self._report(id, "Movement.Teleport", "High", "non-finite position")
⇥⇥local recorded = track.Points[#track.Points]
⇥⇥if recorded ~= nil then
⇥⇥⇥track.Correction = recorded.Position
⇥⇥⇥track.CorrectionUntil = now + SECURITY.CorrectionHold
⇥⇥⇥distrust(track, now)
⇥⇥⇥return nil, recorded.Position
⇥⇥end
⇥⇥return nil, nil
⇥end
⇥self:_noteState(track, id, state, now)
]==] },
}
