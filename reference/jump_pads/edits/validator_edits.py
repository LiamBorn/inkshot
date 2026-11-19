# Edits for ServerScriptService.Server.Services.MovementValidationService.MovementValidator (jump pads 2026-10-09).
# Each (old, new) must match exactly once. Applied in order.
EDITS = [
(
"""	Owner: Chat 03 (ink and wall-swim rules, latency fix: Chat 06).
]]""",
"""	Launches (jump pads 2026-10-09): GrantLaunch(id, rise, speed, seconds, now) sanctions a launch the
	service saw start on a jump pad (Shared/Movement/JumpPads). Until it lands back at the pad's height
	(+ slack) the rise limit and the vertical teleport budget use the take-off speed `rise` when larger,
	`speed` (the pad's horizontal push) is added to the speed envelope, and Flight is not judged. The other
	checks still run. Reset ends it. IsLaunching(id, now).
	Owner: Chat 03 (ink and wall-swim rules, latency fix: Chat 06).
]]"""),
(
"""	Exempt: { [string]: boolean }, -- (admin panel 2026-10-08) exemption reasons (SetExempt); empty = checked
}""",
"""	Exempt: { [string]: boolean }, -- (admin panel 2026-10-08) exemption reasons (SetExempt); empty = checked
	LaunchUntil: number, -- (jump pads 2026-10-09) a sanctioned launch (GrantLaunch) is in the air until then
	LaunchRise: number, -- ... its take-off speed (studs/s up)
	LaunchSpeed: number, -- ... its horizontal push (studs/s), added to the speed envelope
}"""),
(
"""			Exempt = {},
		}
		self._tracks[id] = track""",
"""			Exempt = {},
			LaunchUntil = -math.huge,
			LaunchRise = 0,
			LaunchSpeed = 0,
		}
		self._tracks[id] = track"""),
(
"""	track.Correction = nil -- a new life / a server teleport starts from a server-chosen position
""",
"""	track.Correction = nil -- a new life / a server teleport starts from a server-chosen position
	track.LaunchUntil = -math.huge -- (jump pads) a new life / a server teleport is not in a launch
"""),
(
"""--[[
	(Admin panel 2026-10-08, CONTRACT §6) Turns one exemption reason on or off.""",
"""--[[
	(Jump pads 2026-10-09) Sanctions a launch the service saw start on a jump pad: until `now + seconds`
	the rise limit and the vertical teleport budget use `rise` (the take-off speed, studs/s) when larger,
	`speed` (the pad's horizontal push) is added to the speed envelope, and the flight check is off (the
	arc stays far above the ground for longer than HoverTime). A launch granted while another one is in
	the air keeps the larger values. Invalid numbers are ignored.
]]
function MovementValidator.GrantLaunch(self: Validator, id: CombatantId, rise: number, speed: number, seconds: number, now: number)
	if not (rise >= 0 and rise < math.huge and speed >= 0 and speed < math.huge and seconds > 0 and seconds < math.huge) then
		return
	end
	local track = self:_track(id, now)
	local active = now < track.LaunchUntil
	track.LaunchRise = if active then math.max(track.LaunchRise, rise) else rise
	track.LaunchSpeed = if active then math.max(track.LaunchSpeed, speed) else speed
	track.LaunchUntil = math.max(track.LaunchUntil, now + seconds)
	track.AirSince = nil
end

-- (Jump pads 2026-10-09) Whether a sanctioned launch (GrantLaunch) is still in the air.
function MovementValidator.IsLaunching(self: Validator, id: CombatantId, now: number): boolean
	local track = self._tracks[id]
	return track ~= nil and now < track.LaunchUntil
end

-- (Jump pads 2026-10-09) The upward speed the checks allow right now: MaxRiseSpeed, or a launch's take-off.
local function riseCap(track: Track, now: number): number
	if now < track.LaunchUntil then
		return math.max(V.MaxRiseSpeed, track.LaunchRise)
	end
	return V.MaxRiseSpeed
end

--[[
	(Admin panel 2026-10-08, CONTRACT §6) Turns one exemption reason on or off."""),
(
"""	if CharacterState.GetInfo(track.State).Speed == "Air" and now <= track.AirCarryUntil then
		allowed = math.max(allowed, track.AirCarry)
	end
	return allowed""",
"""	if CharacterState.GetInfo(track.State).Speed == "Air" and now <= track.AirCarryUntil then
		allowed = math.max(allowed, track.AirCarry)
	end
	-- (Jump pads 2026-10-09) a launch's horizontal push comes on top of the run momentum.
	if now < track.LaunchUntil then
		allowed += track.LaunchSpeed
	end
	return allowed"""),
(
"""	local upBudget = V.MaxRiseSpeed * V.SpeedTolerance * elapsed + V.TeleportSlack""",
"""	local upBudget = riseCap(track, now) * V.SpeedTolerance * elapsed + V.TeleportSlack -- (jump pads) launches"""),
(
"""			if rise > V.MaxRiseSpeed * V.SpeedTolerance + V.SpeedSlack and now >= track.NextSpeedReport then""",
"""			if rise > riseCap(track, now) * V.SpeedTolerance + V.SpeedSlack and now >= track.NextSpeedReport then"""),
(
"""	elseif not sample.Grounded and sample.Height > V.HoverMinHeight and profile ~= "WallSwim" then""",
"""	elseif not sample.Grounded and sample.Height > V.HoverMinHeight and profile ~= "WallSwim" and now >= track.LaunchUntil then
		-- (jump pads 2026-10-09: a sanctioned launch is not judged; its hover clock starts after it)"""),
]
