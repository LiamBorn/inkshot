"""Polish 2 fix round 1: MapDiorama.spec edit pairs (exact strings, multi_edit order). Base = polish fix round 2 (live)."""

EDITS = [
    # 1. header bullet
    (
        """	    letting go still closes the short way; MapController takes the seed through seedTurn with the crane it showed
	    before this frame's step (the source contract).
]]""",
        """	    letting go still closes the short way; MapController takes the seed through seedTurn with the crane it showed
	    before this frame's step (the source contract).
	  * (motion v2 polish 2 fix round 1; motion_v2/CHANGES.md "Polish 2 fix round 1") A gameplay view looking level or up
	    keeps the stage in frame: the "Framed" crane tips an upward view toward the stage pose's pitch by Crane.TipBy of
	    open factor and hands back to the look-at pitch (TipBackFrom..TipBackTo), instead of polish 2's even tip over the
	    whole crane (the stage sank below the bottom edge from about 0 degrees up). The framing test runs at gameplay pitch
	    -12, the respawn pitch (CameraConfig Pitch.Respawn), 0, +10, +20, +30 and +45 (the whole box in view for at least
	    65 % / 60 % of the open, the stage centre on screen from k 0.4); the turns-once test at -60, -12, 0, +10, +20,
	    +30, +45 and +66 (at most 1300 degrees/s, 32000 degrees/s^2), its dense sweep also at +20.
]]""",
    ),
    # 2. the turns-once test: more gameplay pitches
    (
        """			-- MapController's replay (crane open factor, settle, orbit, blend with the turn fed back): open, hold, close,
			-- 16 facings x 3 spots (the own base's end, the middle, a side) x 3 cursors x 30 / 60 / 144 fps, the gameplay
			-- camera looking 60 degrees down to 66 up""",
        """			-- MapController's replay (crane open factor, settle, orbit, blend with the turn fed back): open, hold, close,
			-- 16 facings x 3 spots (the own base's end, the middle, a side) x 3 cursors x 30 / 60 / 144 fps, the gameplay
			-- camera looking 60 degrees down to 66 up ((polish 2 fix round 1) also level, +10, +20 and +45: the upward tip
			-- peaks near 1260 deg/s at +66, 1160 at +30)""",
    ),
    (
        """						for _, pitch in { -60, -12, 30, 66 } do""",
        """						for _, pitch in { -60, -12, 0, 10, 20, 30, 45, 66 } do""",
    ),
    (
        """			local MAX_ACCEL = math.rad(32000) -- per second squared (about 24900 at worst; the look-at crane: 140k-3M)""",
        """			local MAX_ACCEL = math.rad(32000) -- per second squared (about 25400 at worst; the look-at crane: 140k-3M)""",
    ),
    # 3. the dense sweep: also at +20
    (
        """			-- last 15 % twice: x1.9 at e 0.85; (polish 2) "Framed" has no joins at all): the speed sampled densely along the
			-- open factor, a settled tilted tray, the gameplay camera 12 degrees down or 66 up
			local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0), room))
			for _, sample in { 0, 45, 90, 135, 180, 1000, 1045, 1090, 1135, 1180 } do
				local heading = sample % 1000
				local gameplay = gameplayFacing(Vector3.new(0, 4, 0), heading, if sample >= 1000 then 66 else -12)""",
        """			-- last 15 % twice: x1.9 at e 0.85; (polish 2) "Framed" has no joins at all): the speed sampled densely along the
			-- open factor, a settled tilted tray, the gameplay camera 12 degrees down, 66 up or ((polish 2 fix round 1) the
			-- upward tip and its hand-back) 20 up
			local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0), room))
			for _, sample in { 0, 45, 90, 135, 180, 1000, 1045, 1090, 1135, 1180, 2000, 2045, 2090, 2135, 2180 } do
				local heading = sample % 1000
				local gameplay = gameplayFacing(Vector3.new(0, 4, 0), heading, if sample >= 2000 then 20 elseif sample >= 1000 then 66 else -12)""",
    ),
    (
        """				if jump > 0.03 * peak then
					table.insert(failures, string.format("facing %d: the turn speed jumps %.1f %% of its peak between neighbours", heading, jump / peak * 100))
				end""",
        """				if jump > 0.03 * peak then
					table.insert(failures, string.format("facing %d (sample %d): the turn speed jumps %.1f %% of its peak between neighbours", heading, sample, jump / peak * 100))
				end""",
    ),
    (
        """				if math.abs(above / below - 1) > 0.1 then
					table.insert(failures, string.format("facing %d: the turn speed steps x%.2f at e 0.85", heading, above / below))
				end""",
        """				if math.abs(above / below - 1) > 0.1 then
					table.insert(failures, string.format("facing %d (sample %d): the turn speed steps x%.2f at e 0.85", heading, sample, above / below))
				end""",
    ),
    # 4. the framing test: the knobs, and every gameplay pitch from -12 to +45
    (
        """			-- (polish 2) the "Framed" crane's knobs
			local crane = MapCamera.Crane
			t.expect(crane.LeadMax).toBe(4)
			t.expect(crane.BigTurn).toBeCloseTo(math.rad(90), 1e-9)
			t.expect(crane.FullTurn).toBeCloseTo(math.rad(135), 1e-9)
			t.expect(crane.UpFrom).toBeCloseTo(math.rad(-15), 1e-9)
			t.expect(crane.UpTo).toBeCloseTo(math.rad(30), 1e-9)""",
        """			-- (polish 2) the "Framed" crane's knobs
			local crane = MapCamera.Crane
			t.expect(crane.LeadMax).toBe(4)
			t.expect(crane.BigTurn).toBeCloseTo(math.rad(90), 1e-9)
			t.expect(crane.FullTurn).toBeCloseTo(math.rad(135), 1e-9)
			t.expect(crane.UpFrom).toBeCloseTo(math.rad(-15), 1e-9)
			t.expect(crane.UpTo).toBeCloseTo(math.rad(30), 1e-9)
			-- (polish 2 fix round 1) the upward view's tip and its hand-back to the look-at pitch
			t.expect(crane.TipBy).toBeCloseTo(0.45, 1e-9)
			t.expect(crane.TipSpan).toBeCloseTo(math.rad(90), 1e-9)
			t.expect(crane.TipBackFrom).toBeCloseTo(0.7, 1e-9)
			t.expect(crane.TipBackTo).toBeCloseTo(1.2, 1e-9)""",
    ),
    (
        """			-- (polish 2) the look-at crane's own framing: it had the whole box in view in 70-74 % of these frames (the "Turn"
			-- crane 25 %, fix round 1's "Arc" 48-66 %); "Framed" measured 73 % / 67 %
			local GROUPS = {
				{ Name = "the stage's way", Headings = { 0, 22.5, -22.5, 45, -45 }, Box = 0.65 },
				{ Name = "sideways", Headings = { 90, -90 }, Box = 0.6 },
			}
			for _, entry in { STAGES[1], STAGES[2] } do""",
        """			-- (polish 2) the look-at crane's own framing: it had the whole box in view in 70-74 % of these frames (the "Turn"
			-- crane 25 %, fix round 1's "Arc" 48-66 %); "Framed" measured 73 % / 67 %
			local GROUPS = {
				{ Name = "the stage's way", Headings = { 0, 22.5, -22.5, 45, -45 }, Box = 0.65 },
				{ Name = "sideways", Headings = { 90, -90 }, Box = 0.6 },
			}
			-- (polish 2 fix round 1) at every common gameplay pitch, level and looking up included (polish 2's even tip: 61 / 52 %
			-- level, 29 % at +10, 21 % and the centre off screen in 150 frames at +20); the tip and hand-back measured
			-- 70.0-74.0 % / 64.0-67.5 % from -12 to +45
			local PITCHES = { -12, CameraConfig.Pitch.Respawn, 0, 10, 20, 30, 45 }
			for _, entry in { STAGES[1], STAGES[2] } do""",
    ),
    # (the framing loop over the gameplay pitches: built below from the base text, re-indented one level)
]

import os as _os

_BASE = open(_os.path.join(_os.path.dirname(_os.path.abspath(__file__)), '..', 'before', 'spec__SuperJump__Map__MapDiorama__spec.lua'), encoding='utf-8').read()
_A = _BASE.index('\t\t\t\tfor _, group in GROUPS do\n')
_B = _BASE.index('\t\t\t\tend\n\t\t\tend\n\t\t\tif #failures > 0 then\n\t\t\t\tt.fail(table.concat(failures, "; ", 1, math.min(#failures, 8)))', _A)
_OLD = _BASE[_A:_B + len('\t\t\t\tend\n')]
_NEW = ''.join('\t' + line if line.strip() else line for line in _OLD.splitlines(True))
for _old, _new in (
    ('local gameplay = gameplayFacing(spot, heading)', 'local gameplay = gameplayFacing(spot, heading, pitch)'),
    ('"%s, spot %d, facing %.1f, cursor %d: the stage centre left the screen at k %.2f (%.2f, %.2f)",', '"%s, pitch %.1f, spot %d, facing %.1f, cursor %d: the stage centre left the screen at k %.2f (%.2f, %.2f)",'),
    ('entry.Name, s, heading, c, k, x, y))', 'entry.Name, pitch, s, heading, c, k, x, y))'),
    ('"%s, facing %s: the whole stage was in view in %.0f %% of the open (want %.0f %%)",', '"%s, pitch %.1f, facing %s: the whole stage was in view in %.0f %% of the open (want %.0f %%)",'),
    ('entry.Name, group.Name, boxed / counted * 100, group.Box * 100))', 'entry.Name, pitch, group.Name, boxed / counted * 100, group.Box * 100))'),
):
    assert _NEW.count(_old) == 1, _old
    _NEW = _NEW.replace(_old, _new)
_NEW = '\t\t\t\tfor _, pitch in PITCHES do\n' + _NEW + '\t\t\t\tend\n'
EDITS.append((_OLD, _NEW))
