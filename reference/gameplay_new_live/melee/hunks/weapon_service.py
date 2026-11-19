"""Quick Melee hunks for ServerScriptService.Server.Services.WeaponService (exact strings, tabs)."""

HUNKS = [
    # 1. requires (after the admin dashboard's Powers, the last require)
    (
        "local Powers = require(script.Parent.AdminService.Powers) -- (2026-10-14, admin dashboard) pure: requires only Players\n",
        "local Powers = require(script.Parent.AdminService.Powers) -- (2026-10-14, admin dashboard) pure: requires only Players\n"
        "local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig) -- (2026-10-14, GameplayNew quick melee)\n"
        "local Melee = require(script.Melee) -- (2026-10-14, GameplayNew quick melee) the swing's server rules\n",
    ),
    # 2. the message
    (
        'local MESSAGE_RELOAD = "RequestReload"\n',
        'local MESSAGE_RELOAD = "RequestReload"\n'
        'local MESSAGE_MELEE = "RequestMelee" -- (2026-10-14, GameplayNew quick melee)\n',
    ),
    # 3. the wire shape
    (
        "local validateReload = RequestSchemas.Validators.RequestReload\n",
        "local validateReload = RequestSchemas.Validators.RequestReload\n"
        "-- (2026-10-14, GameplayNew quick melee) RequestMelee: a swing starts (WeaponService/Melee checks the rest)\n"
        "local validateMelee = Schema.table({\n"
        "\tSeq = Schema.number({ min = 1, integer = true }),\n"
        "\tClientTime = Schema.number({ min = 0 }),\n"
        "\tDirection = Schema.unitVector(),\n"
        "})\n",
    ),
    # 4. the melee unit and its API, before the bots' aim
    (
        "-- Bots: publish an upper-body aim (players send AimUpdate).\n",
        "------------------------------------------------------------------------------------------------\n"
        "-- (2026-10-14, GameplayNew quick melee; reference/gameplay_new_live/melee) RequestMelee -> WeaponService/Melee\n"
        "------------------------------------------------------------------------------------------------\n"
        "\n"
        "local melee = Melee.new({\n"
        "\tNow = now,\n"
        "\tExists = function(combatantId: CombatantId): boolean\n"
        "\t\treturn CharacterService:GetCombatant(combatantId) ~= nil\n"
        "\tend,\n"
        "\tGetState = function(combatantId: CombatantId): number\n"
        "\t\treturn CharacterService:GetState(combatantId)\n"
        "\tend,\n"
        "\tGetInfo = function(stateId: number): { Form: string, CanFire: boolean }\n"
        "\t\tif not CharacterState.IsValidId(stateId) then\n"
        "\t\t\treturn { Form = \"None\", CanFire = false }\n"
        "\t\tend\n"
        "\t\treturn CharacterState.GetInfo(stateId) :: any\n"
        "\tend,\n"
        "\tGetRootPart = function(combatantId: CombatantId): BasePart?\n"
        "\t\treturn CharacterService:GetRootPart(combatantId)\n"
        "\tend,\n"
        "\tGetCombatantIds = function(): { number }\n"
        "\t\tlocal ids: { number } = {}\n"
        "\t\tfor _, combatant in CharacterService:GetCombatants() do\n"
        "\t\t\ttable.insert(ids, combatant.Id)\n"
        "\t\tend\n"
        "\t\treturn ids\n"
        "\tend,\n"
        "\tGetHistorySample = function(combatantId: CombatantId, time: number): Melee.Sample?\n"
        "\t\treturn ProjectileService:GetHistorySample(combatantId, time) :: any\n"
        "\tend,\n"
        "\tGetObservedVelocity = function(combatantId: CombatantId, time: number, span: number): Vector3?\n"
        "\t\treturn ProjectileService:GetObservedVelocity(combatantId, time, span)\n"
        "\tend,\n"
        "\tIsLineBlocked = function(from: Vector3, to: Vector3): boolean\n"
        "\t\treturn ProjectileService:IsLineBlocked(from, to)\n"
        "\tend,\n"
        "\tCanDamage = function(attackerId: CombatantId, victimId: CombatantId): boolean\n"
        "\t\treturn TeamService:CanDamage(attackerId, victimId) == true\n"
        "\tend,\n"
        "\t-- the archetypes' damage path: ProjectileService:ApplyDamage -> DamageService:ApplyDamage (+ the specs' sink)\n"
        "\tApplyDamage = context.ApplyDamage,\n"
        "\tGetAim = function(combatantId: CombatantId): (number?, number?)\n"
        "\t\tlocal current = relay\n"
        "\t\tif current == nil then\n"
        "\t\t\treturn nil, nil\n"
        "\t\tend\n"
        "\t\treturn current:GetAim(combatantId)\n"
        "\tend,\n"
        "\tControlsLocked = controlsLockedNow,\n"
        "\tCheckSequence = function(combatantId: CombatantId, seq: number): (boolean, string?)\n"
        "\t\tlocal record = recordFor(combatantId)\n"
        "\t\tif record == nil then\n"
        "\t\t\treturn false, \"NoCombatant\"\n"
        "\t\tend\n"
        "\t\tlocal ok, reason = FireValidator.CheckSequence(record.Entry, \"Melee\" :: any, seq)\n"
        "\t\treturn ok, reason\n"
        "\tend,\n"
        "\tTimingAllowance = timingAllowance,\n"
        "\tRewindAllowance = rewindAllowance,\n"
        "\tOriginLead = function(player: Player): number\n"
        "\t\treturn originLead(player)\n"
        "\tend,\n"
        "\tReport = report,\n"
        "\t-- the record attribute MeleeAt (other clients play the swing); a swing ends a running inspect\n"
        "\tPublish = function(combatantId: CombatantId, startedAt: number)\n"
        "\t\tlocal combatant = CharacterService:GetCombatant(combatantId)\n"
        "\t\tif combatant ~= nil then\n"
        "\t\t\tsetAttribute(combatant.Record, MeleeConfig.Attribute, startedAt)\n"
        "\t\tend\n"
        "\t\tlocal record = recordFor(combatantId)\n"
        "\t\tif record ~= nil then\n"
        "\t\t\tendInspect(combatantId, record)\n"
        "\t\tend\n"
        "\tend,\n"
        "\tLog = function(message: string)\n"
        "\t\tlog:Error(\"%s\", message)\n"
        "\tend,\n"
        "})\n"
        "\n"
        "-- (2026-10-14, GameplayNew quick melee) A swing for a combatant (players come through RequestMelee; bots or specs may\n"
        "-- call it with a server-clock ClientTime). (accepted, refusal reason)\n"
        "function WeaponService:SubmitMelee(combatantId: CombatantId, request: any): (boolean, string?)\n"
        "\tif type(combatantId) ~= \"number\" then\n"
        "\t\terror(\"WeaponService:SubmitMelee: combatantId must be a CombatantId\", 2)\n"
        "\tend\n"
        "\treturn melee:Submit(combatantId, playerOf(combatantId), request)\n"
        "end\n"
        "\n"
        "-- (2026-10-14, quick melee) Specs only: lands the strikes due at `time` (default now; the Heartbeat does it live).\n"
        "function WeaponService:_StepMelee(time: number?): number\n"
        "\treturn melee:Step(time)\n"
        "end\n"
        "\n"
        "-- (2026-10-14, quick melee) Accepted swings, strikes, hits, kills and refusals by reason (diagnostics, specs).\n"
        "function WeaponService:GetMeleeStats(): Melee.Stats\n"
        "\treturn melee:GetStats()\n"
        "end\n"
        "\n"
        "-- Bots: publish an upper-body aim (players send AimUpdate).\n",
    ),
    # 5. the validator and the handler
    (
        "\tNet.Server.SetValidator(MESSAGE_RELOAD, validateReload)\n",
        "\tNet.Server.SetValidator(MESSAGE_RELOAD, validateReload)\n"
        "\tNet.Server.SetValidator(MESSAGE_MELEE, validateMelee) -- (2026-10-14, GameplayNew quick melee)\n",
    ),
    (
        "\tmaid:Add(Net.Server.On(MESSAGE_RELOAD, function(player: Player, payload: any)\n"
        "\t\tlocal combatant = CharacterService:GetCombatantByPlayer(player)\n"
        "\t\tif combatant ~= nil then\n"
        "\t\t\tsubmitReload(combatant.Id, player, payload)\n"
        "\t\tend\n"
        "\tend))\n",
        "\tmaid:Add(Net.Server.On(MESSAGE_RELOAD, function(player: Player, payload: any)\n"
        "\t\tlocal combatant = CharacterService:GetCombatantByPlayer(player)\n"
        "\t\tif combatant ~= nil then\n"
        "\t\t\tsubmitReload(combatant.Id, player, payload)\n"
        "\t\tend\n"
        "\tend))\n"
        "\t-- (2026-10-14, GameplayNew quick melee) the swing request (WeaponService/Melee)\n"
        "\tmaid:Add(Net.Server.On(MESSAGE_MELEE, function(player: Player, payload: any)\n"
        "\t\tlocal combatant = CharacterService:GetCombatantByPlayer(player)\n"
        "\t\tif combatant ~= nil then\n"
        "\t\t\tmelee:Submit(combatant.Id, player, payload)\n"
        "\t\tend\n"
        "\tend))\n",
    ),
    # 6. a combatant leaving drops its swing
    (
        "\t\trecords[combatant.Id] = nil\n\t\tif relay ~= nil then\n\t\t\trelay:Remove(combatant.Id)\n\t\tend\n",
        "\t\trecords[combatant.Id] = nil\n\t\tmelee:Remove(combatant.Id) -- (2026-10-14, quick melee)\n"
        "\t\tif relay ~= nil then\n\t\t\trelay:Remove(combatant.Id)\n\t\tend\n",
    ),
    # 7. the Heartbeat lands due strikes
    (
        "\t\tstepInspects(now()) -- (2026-10-10, gun inspect)\n",
        "\t\tstepInspects(now()) -- (2026-10-10, gun inspect)\n"
        "\t\tmelee:Step(now()) -- (2026-10-14, GameplayNew quick melee) the strikes whose wind-up is over\n",
    ),
    # 8. the header
    (
        "\tOwner: Chat 07 (archetype behaviours: Chat 12; wave H slots / magazines: Chat 32).\n]]\n",
        "\tQuick Melee (2026-10-14, GameplayNew; reference/gameplay_new_live/melee/CHANGES.md): RequestMelee { Seq, ClientTime,\n"
        "\tDirection } (owner WeaponService; no result words, Damage/NoClientDamage) -> WeaponService/Melee: shape, combatant,\n"
        "\tclock (before the Seq), Seq stream \"Melee\", Shared/Weapons/MeleeMath.judge (MeleeConfig.Enabled, the controls lock,\n"
        "\tan alive kid able to fire, the 0.9 s cooldown) -> the record attribute MeleeAt (the latency-bounded start; other\n"
        "\tclients play the swing) and a strike WindUp (0.25 s) later on the Heartbeat: the shots' lag compensation (victims\n"
        "\trewound by the view delay, the attacker's chest also carried along its velocity for the origin lead), hostile\n"
        "\ttargets only (TeamService:CanDamage), a wall drops one; the nearest in the 2.6-stud, 60-degree cone (+ Server\n"
        "\tslack) takes 70 through context.ApplyDamage as SourceKind \"Weapon\", WeaponId \"Melee\", Tags { \"Melee\" }.\n"
        "\tAdditive API: :SubmitMelee(combatantId, request), :GetMeleeStats(), :_StepMelee(time?) (specs).\n"
        "\tRollback: MeleeConfig's attribute Enabled = false (every request refused \"Disabled\").\n"
        "\tOwner: Chat 07 (archetype behaviours: Chat 12; wave H slots / magazines: Chat 32).\n]]\n",
    ),
]
