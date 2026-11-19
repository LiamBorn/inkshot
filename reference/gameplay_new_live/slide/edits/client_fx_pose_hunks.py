# Exact-string hunks (old, new) for FXController, PuppetAnimator and MovementController.TestHooks (slide, 2026-10-14).

FX = [  # StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController
    (
        "\t                                     FormChanged -> Squid adds a short burst)\n",
        "\t                                     FormChanged -> Squid adds a short burst); (GameplayNew slide 2026-10-14)\n"
        "\t                                     SlideChanged: a slide's start bursts the speed lines and kicks up my ink\n"
        "\t                                     at the feet (SlideConfig.Fx); my puppet holds the low \"Slide\" pose meanwhile\n",
    ),
    (
        "local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)\n",
        "local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)\n"
        "local SlideConfig = require(ReplicatedStorage.Shared.Config.SlideConfig) -- (GameplayNew slide 2026-10-14)\n",
    ),
    (
        "local function onLocalDived()\n",
        "-- (GameplayNew slide 2026-10-14; reference/gameplay_new_live/slide) my slide: its start bursts the speed lines and kicks\n"
        "-- up my ink at the feet (SlideConfig.Fx); my puppet holds the low \"Slide\" pose while it runs\n"
        "local function onLocalSlideChanged(sliding: boolean)\n"
        "\tif not started then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal id = localId()\n"
        "\tif id ~= nil then\n"
        "\t\tCharacterVisualController:PlayAction(id, \"Slide\" :: any, { Active = sliding == true })\n"
        "\tend\n"
        "\tif sliding ~= true then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal fx = SlideConfig.Fx\n"
        "\tif speedLines and fx.SpeedLineBurst > 0 then\n"
        "\t\t(speedLines :: SpeedLines.SpeedLines):Burst(fx.SpeedLineBurst)\n"
        "\tend\n"
        "\tlocal feet = if fx.InkKick then localFeet() else nil\n"
        "\tif feet then\n"
        "\t\tplayRecipe(\"JumpSplash\", feet, { Color = localColor(), Local = true, Scale = fx.InkKickScale })\n"
        "\tend\n"
        "\trecordTrace(\"Slide\", feet)\n"
        "end\n"
        "\n"
        "local function onLocalDived()\n",
    ),
    (
        "\tconnect(movement.SwimWake, onLocalSwimWake)\n",
        "\tconnect(movement.SwimWake, onLocalSwimWake)\n"
        "\tconnect(movement.SlideChanged, onLocalSlideChanged) -- (GameplayNew slide 2026-10-14)\n",
    ),
]

ANIMATOR = [  # ReplicatedStorage.Shared.Characters.PuppetAnimator
    (
        "\tkid form.\n]]\n",  # re-anchored after the melee session's header block (2026-10-14)
        "\tkid form.\n"
        "\t(GameplayNew slide 2026-10-14) \"Slide\" { Active } holds a low skid (SlideConfig.Pose) while Active and on the ground: the\n"
        "\tlegs stop striding, the knees bend (Kid.Crouch) and the body tilts back (FXController sends it for the local player).\n"
        "]]\n",
    ),
    (
        "local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)\n",
        "local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)\n"
        "local SlideConfig = require(ReplicatedStorage.Shared.Config.SlideConfig) -- (GameplayNew slide 2026-10-14)\n",
    ),
    (
        "\t| \"InspectEnd\"\n",
        "\t| \"InspectEnd\"\n\t| \"Slide\" -- (GameplayNew slide 2026-10-14) { Active }\n",
    ),
    (
        "\t\t_spinBrace: number,\n",
        "\t\t_spinBrace: number,\n"
        "\t\t_sliding: boolean, -- (GameplayNew slide 2026-10-14) \"Slide\" action: the low skid is wanted\n"
        "\t\t_slide: number, -- ... and how far it is blended in (0..1)\n",
    ),
    (
        "local INSPECT_REST: InspectMotion.Pose = table.freeze(InspectMotion.rest())\n",
        "local INSPECT_REST: InspectMotion.Pose = table.freeze(InspectMotion.rest())\n"
        "local SLIDE_POSE = SlideConfig.Pose -- (GameplayNew slide 2026-10-14)\n",
    ),
    (
        "\tself._spinBrace = 0\n",
        "\tself._spinBrace = 0\n\tself._sliding = false -- (GameplayNew slide)\n\tself._slide = 0\n",
    ),
    (
        "\t\tself._spinning = false\n\t\tendInspect(self, not newInfo.Alive)",
        "\t\tself._spinning = false\n\t\tself._sliding = false -- (GameplayNew slide) a squid / roll / death ends the skid\n"
        "\t\tendInspect(self, not newInfo.Alive)",
    ),
    (
        "\telseif action == \"Spin\" then\n\t\tself._spinning = not (data ~= nil and data.Active == false)\n",
        "\telseif action == \"Spin\" then\n\t\tself._spinning = not (data ~= nil and data.Active == false)\n"
        "\telseif action == \"Slide\" then\n"
        "\t\tself._sliding = not (data ~= nil and data.Active == false) -- (GameplayNew slide 2026-10-14)\n",
    ),
    (
        "local function updateKidParams(self: PuppetAnimator, input: Input, dt: number, horizontalSpeed: number)\n\tlocal kid = self.Kid\n",
        "local function updateKidParams(self: PuppetAnimator, input: Input, dt: number, horizontalSpeed: number)\n\tlocal kid = self.Kid\n"
        "\t-- (GameplayNew slide 2026-10-14) \"Slide\": a low skid (SlideConfig.Pose): the gait, the lean and the footsteps see the\n"
        "\t-- speed fade out (the legs stop striding), the knees bend and the body tilts back\n"
        "\tself._slide = damp(self._slide, if self._sliding and not self._inAir then 1 else 0, SLIDE_POSE.Rate, dt)\n"
        "\thorizontalSpeed *= 1 - self._slide\n",
    ),
    (
        "\tkid.Crouch = math.max(clamp01(self._crouch), self._spinBrace)\n",
        "\tkid.Crouch = math.max(clamp01(self._crouch), self._spinBrace, self._slide * SLIDE_POSE.Crouch)\n",
    ),
    (
        "\t\t\tleanTarget += KID.RollerLean -- (Chat 28) \"Roll\": pushing the roller drum\n\t\tend\n",
        "\t\t\tleanTarget += KID.RollerLean -- (Chat 28) \"Roll\": pushing the roller drum\n\t\tend\n"
        "\t\tleanTarget += self._slide * SLIDE_POSE.Lean -- (GameplayNew slide) leaning back into the skid\n",
    ),
]

TESTHOOKS = [  # StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController.TestHooks
    (
        "\t\tbridge:Invoke(\"TraceRead\", { Stop = true? })              -> { Entries, Peaks, Duration }\n",
        "\t\tbridge:Invoke(\"TraceRead\", { Stop = true? })              -> { Entries, Peaks, Duration }\n"
        "\t\tbridge:Invoke(\"Slide\")                                    -> MovementController:TrySlide() (GameplayNew slide)\n",
    ),
    (
        "function TestHooks.new(parent: Instance, snapshot: () -> { [string]: any }): Bridge?\n",
        "-- `commands` (GameplayNew slide 2026-10-14): extra commands by name (MovementController's \"Slide\").\n"
        "function TestHooks.new(parent: Instance, snapshot: () -> { [string]: any }, commands: { [string]: (args: any) -> any }?): Bridge?\n",
    ),
    (
        "\t\terror(\"MovementController.DevBridge: unknown command \" .. tostring(command), 0)\n",
        "\t\tlocal extra = if commands ~= nil then commands[command] else nil\n"
        "\t\tif extra ~= nil then\n"
        "\t\t\treturn extra(args)\n"
        "\t\tend\n"
        "\t\terror(\"MovementController.DevBridge: unknown command \" .. tostring(command), 0)\n",
    ),
]
