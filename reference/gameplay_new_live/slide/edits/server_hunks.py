# Exact-string hunks (old, new) for the server side of the slide (2026-10-14). Applied with multi_edit after a fresh read.

VALIDATOR = [  # ServerScriptService.Server.Services.MovementValidationService.MovementValidator
    (
        "\tstart, so a catch-up averages out. Bots are never pulled back.\n",
        "\tstart, so a catch-up averages out. Bots are never pulled back.\n"
        "\tSlides (GameplayNew 2026-10-14, reference/gameplay_new_live/slide): GrantSlide(id, speed, seconds, now) sanctions a slide the\n"
        "\tservice accepted (RequestSlide, Shared/Movement/Slide): until now + seconds AllowedSpeed is at least `speed` (the burst's\n"
        "\tpeak), so the speed window and GetSpeedEnvelope allow it. The sustained-speed cap and the envelope carried into the air\n"
        "\tleave it out (allowedWithoutSlide): a real slide adds ~3 studs, far inside them, and grants chained every server cooldown\n"
        "\tcannot lift the long-run limit. Reset ends it. IsSliding(id, now).\n",
    ),
    (
        "\tLaunchSpeed: number, -- ... its horizontal push (studs/s), added to the speed envelope\n",
        "\tLaunchSpeed: number, -- ... its horizontal push (studs/s), added to the speed envelope\n"
        "\tSlideUntil: number, -- (GameplayNew slide 2026-10-14) a granted slide (GrantSlide) lifts AllowedSpeed until then...\n"
        "\tSlideSpeed: number, -- ... to at least this (studs/s)\n",
    ),
    (
        "\t\t\tLaunchSpeed = 0,\n",
        "\t\t\tLaunchSpeed = 0,\n\t\t\tSlideUntil = -math.huge,\n\t\t\tSlideSpeed = 0,\n",
    ),
    (
        "\ttrack.LaunchUntil = -math.huge -- (jump pads) a new life / a server teleport is not in a launch\n",
        "\ttrack.LaunchUntil = -math.huge -- (jump pads) a new life / a server teleport is not in a launch\n"
        "\ttrack.SlideUntil = -math.huge -- (GameplayNew slide) nor in a slide\n",
    ),
    (
        "-- (Jump pads 2026-10-09) The upward speed the checks allow right now: MaxRiseSpeed, or a launch's take-off.\n",
        "--[[\n"
        "\t(GameplayNew slide 2026-10-14) Sanctions a slide the service accepted (RequestSlide): until `now + seconds` AllowedSpeed\n"
        "\tis at least `speed` (studs/s, the burst's peak). A grant while another one runs keeps the later end and the larger\n"
        "\tspeed. Invalid numbers are ignored.\n"
        "]]\n"
        "function MovementValidator.GrantSlide(self: Validator, id: CombatantId, speed: number, seconds: number, now: number)\n"
        "\tif not (speed >= 0 and speed < math.huge and seconds > 0 and seconds < math.huge) then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal track = self:_track(id, now)\n"
        "\tlocal active = now < track.SlideUntil\n"
        "\ttrack.SlideSpeed = if active then math.max(track.SlideSpeed, speed) else speed\n"
        "\ttrack.SlideUntil = math.max(track.SlideUntil, now + seconds)\n"
        "end\n"
        "\n"
        "-- (GameplayNew slide 2026-10-14) Whether a granted slide still lifts the speed envelope.\n"
        "function MovementValidator.IsSliding(self: Validator, id: CombatantId, now: number): boolean\n"
        "\tlocal track = self._tracks[id]\n"
        "\treturn track ~= nil and now < track.SlideUntil\n"
        "end\n"
        "\n"
        "-- (Jump pads 2026-10-09) The upward speed the checks allow right now: MaxRiseSpeed, or a launch's take-off.\n",
    ),
    (
        "\t-- (Jump pads 2026-10-09) a launch's horizontal push comes on top of the run momentum.\n"
        "\tif now < track.LaunchUntil then\n"
        "\t\tallowed += track.LaunchSpeed\n"
        "\tend\n"
        "\treturn allowed\n"
        "end\n",
        "\t-- (GameplayNew slide 2026-10-14) a granted slide's burst (left out of the sustained cap and the air carry)\n"
        "\tif now < track.SlideUntil then\n"
        "\t\tallowed = math.max(allowed, track.SlideSpeed)\n"
        "\tend\n"
        "\t-- (Jump pads 2026-10-09) a launch's horizontal push comes on top of the run momentum.\n"
        "\tif now < track.LaunchUntil then\n"
        "\t\tallowed += track.LaunchSpeed\n"
        "\tend\n"
        "\treturn allowed\n"
        "end\n"
        "\n"
        "-- (GameplayNew slide 2026-10-14) AllowedSpeed without a granted slide's burst: the sustained-speed cap and the envelope\n"
        "-- carried into the air use it, so chained grants never lift the long-run limit (the grant covers a slide jump itself).\n"
        "local function allowedWithoutSlide(self: Validator, track: Track, id: CombatantId, now: number): number\n"
        "\tlocal slideUntil = track.SlideUntil\n"
        "\tif now >= slideUntil then\n"
        "\t\treturn self:AllowedSpeed(id, now)\n"
        "\tend\n"
        "\ttrack.SlideUntil = -math.huge\n"
        "\tlocal allowed = self:AllowedSpeed(id, now)\n"
        "\ttrack.SlideUntil = slideUntil\n"
        "\treturn allowed\n"
        "end\n",
    ),
    (
        "\tlocal before = self:AllowedSpeed(id, now)\n\tlocal oldCap = MovementValidator.CapFor(track.State)\n",
        "\tlocal before = allowedWithoutSlide(self, track, id, now) -- (GameplayNew slide) the burst is not carried into the air\n"
        "\tlocal oldCap = MovementValidator.CapFor(track.State)\n",
    ),
    (
        "\tlocal sustainCap = math.max(allowed, MOVEMENT.Run.TopSpeed)\n",
        "\tlocal sustainCap = math.max(allowedWithoutSlide(self, track, id, now), MOVEMENT.Run.TopSpeed) -- (slide) without the burst\n",
    ),
]
