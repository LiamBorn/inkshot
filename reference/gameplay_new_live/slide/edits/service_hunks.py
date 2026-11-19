SERVICE = [  # ServerScriptService.Server.Services.MovementValidationService
    (
        "\tcarried objective (the CTF flag) must drop; a stall catch-up or one Medium speed report only distrusts (IsTrusted).\n",
        "\tcarried objective (the CTF flag) must drop; a stall catch-up or one Medium speed report only distrusts (IsTrusted).\n"
        "\tSlides (GameplayNew 2026-10-14, reference/gameplay_new_live/slide): RequestSlide (empty payload, Slide.validateRequest) from a\n"
        "\tclient that started a slide: a player whose server state is a kid one and whose last grant is SlideConfig.Server.Cooldown\n"
        "\told gets the burst's speed envelope (MovementValidator.GrantSlide: Slide.GrantSpeed for Slide.GrantSeconds); refusals are\n"
        "\tsilent (an ungranted slide still fits the normal envelope). Off while SlideConfig's Enabled attribute is false. IsSliding(id).\n",
    ),
    (
        "local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)\n",
        "local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)\n"
        "local Slide = require(ReplicatedStorage.Shared.Movement.Slide) -- (GameplayNew slide 2026-10-14)\n"
        "local Net = require(ReplicatedStorage.Shared.Networking.Net) -- (GameplayNew slide) RequestSlide\n",
    ),
    (
        "local launchedAt: { [CombatantId]: number } = {} -- (weekly quests) when Launched last fired for a player\n",
        "local launchedAt: { [CombatantId]: number } = {} -- (weekly quests) when Launched last fired for a player\n"
        "local slideGrants: { [CombatantId]: number } = {} -- (GameplayNew slide 2026-10-14) a player's last granted slide\n",
    ),
    (
        "function MovementValidationService:Init()\n",
        "--[[\n"
        "\t(GameplayNew slide 2026-10-14; reference/gameplay_new_live/slide) RequestSlide: the client started a slide. A player whose\n"
        "\tserver state is a kid one and whose last grant is SlideConfig.Server.Cooldown old gets the burst's speed envelope\n"
        "\t(MovementValidator.GrantSlide). Returns why not (nil = granted); refusals are silent.\n"
        "]]\n"
        "local function onSlideRequest(player: Player): string?\n"
        "\tlocal combatant = CharacterService:GetCombatantByPlayer(player)\n"
        "\tif combatant == nil then\n"
        "\t\treturn \"NoCombatant\"\n"
        "\tend\n"
        "\tlocal id = combatant.Id\n"
        "\tlocal time = now()\n"
        "\tlocal why = Slide.WhyNotGrant(CharacterService:GetState(id), slideGrants[id], time)\n"
        "\tif why ~= nil then\n"
        "\t\treturn why\n"
        "\tend\n"
        "\tslideGrants[id] = time\n"
        "\tvalidator:GrantSlide(id, Slide.GrantSpeed(), Slide.GrantSeconds(), time)\n"
        "\treturn nil\n"
        "end\n"
        "\n"
        "function MovementValidationService:Init()\n",
    ),
    (
        "\t\tlaunchedAt[combatant.Id] = nil\n\tend)\n",
        "\t\tlaunchedAt[combatant.Id] = nil\n\t\tslideGrants[combatant.Id] = nil -- (GameplayNew slide)\n\tend)\n",
    ),
    (
        "\tCharacterService:SetStateRequestValidator(function(id: CombatantId, requested: StateId): (boolean, string?)\n"
        "\t\treturn MovementValidationService:ValidateStateRequest(id, requested)\n"
        "\tend)\nend\n",
        "\tCharacterService:SetStateRequestValidator(function(id: CombatantId, requested: StateId): (boolean, string?)\n"
        "\t\treturn MovementValidationService:ValidateStateRequest(id, requested)\n"
        "\tend)\n"
        "\t-- (GameplayNew slide 2026-10-14) RequestSlide: the burst's speed envelope (a missing Remotes entry only logs)\n"
        "\tlocal registered, problem = pcall(function()\n"
        "\t\tNet.Server.SetValidator(\"RequestSlide\", Slide.validateRequest)\n"
        "\t\tNet.Server.On(\"RequestSlide\", function(player: Player, _payload: any)\n"
        "\t\t\tonSlideRequest(player)\n"
        "\t\tend)\n"
        "\tend)\n"
        "\tif not registered then\n"
        "\t\tlog:Warn(\"RequestSlide is not registered: %s\", tostring(problem))\n"
        "\tend\n"
        "end\n",
    ),
    (
        "\treturn validator ~= nil and validator:IsLaunching(id, now())\nend\n",
        "\treturn validator ~= nil and validator:IsLaunching(id, now())\nend\n"
        "\n"
        "-- (GameplayNew slide 2026-10-14) whether a granted slide (RequestSlide -> MovementValidator.GrantSlide) still lifts the envelope.\n"
        "function MovementValidationService:IsSliding(id: CombatantId): boolean\n"
        "\treturn validator ~= nil and validator:IsSliding(id, now())\n"
        "end\n",
    ),
]
