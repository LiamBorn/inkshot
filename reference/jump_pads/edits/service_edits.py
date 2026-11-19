# Edits for ServerScriptService.Server.Services.MovementValidationService (jump pads 2026-10-09).
EDITS = [
(
"""	position and SecurityConfig HandBackGrace applies. IsExempt(id).
	Owner: Chat 03""",
"""	position and SecurityConfig HandBackGrace applies. IsExempt(id).
	Jump pads 2026-10-09: before each player sample is judged, the feet motion since the previous sample is
	tested against the active map's jump pads (Shared/Movement/JumpPads): passing over a pad top, or
	entering its launch column from outside, sanctions the client's launch (MovementValidator.GrantLaunch:
	the take-off rise, no Flight report until it is back at the pad's height). IsLaunching(id).
	Owner: Chat 03"""),
(
"""local GroundProbe = require(ReplicatedStorage.Shared.Movement.GroundProbe)
""",
"""local GroundProbe = require(ReplicatedStorage.Shared.Movement.GroundProbe)
local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)
"""),
(
"""local samples: { [CombatantId]: MovementValidator.Sample } = {}
""",
"""local samples: { [CombatantId]: MovementValidator.Sample } = {}
local padFeet: { [CombatantId]: Vector3 } = {} -- (jump pads) a player's feet at its previous sample
"""),
(
"""-- One validation step for a combatant with a root (the tick, and CheckNow).
local function observe(combatant: Core.Combatant, root: BasePart, time: number)
	local id = combatant.Id
	local sample = sampleFor(id, time)""",
"""--[[
	Jump pads (2026-10-09): MovementController launches its character when the feet stand on a pad. The
	feet motion since this player's previous sample passing over a pad top, or entering the pad's launch
	column from outside (a replication gap skipped the take-off), sanctions that launch before the checks
	see the rise. Bots are server-simulated (never launched, never judged).
]]
local function notePads(id: CombatantId, root: BasePart, time: number)
	local feet = feetOf(root)
	local from = padFeet[id] or feet
	padFeet[id] = feet
	for _, pad in JumpPads.Active(time) do
		if JumpPads.Touches(pad, from, feet) or JumpPads.Enters(pad, from, feet) then
			validator:GrantLaunch(id, pad.Rise, pad.Forward, pad.Flight + JumpPads.Config.Validation.WindowSlack, time)
			return
		end
	end
end

-- One validation step for a combatant with a root (the tick, and CheckNow).
local function observe(combatant: Core.Combatant, root: BasePart, time: number)
	local id = combatant.Id
	if combatant.Player ~= nil then
		notePads(id, root, time)
	end
	local sample = sampleFor(id, time)"""),
(
"""		validator:Reset(combatant.Id, if root then root.Position else nil, now(), V.SpawnGrace, combatant.Player ~= nil)
""",
"""		validator:Reset(combatant.Id, if root then root.Position else nil, now(), V.SpawnGrace, combatant.Player ~= nil)
		padFeet[combatant.Id] = nil -- (jump pads) a new life starts its pad history at the spawn
"""),
(
"""		validator:Reset(combatant.Id, nil, now(), nil)
		samples[combatant.Id] = nil
	end)""",
"""		validator:Reset(combatant.Id, nil, now(), nil)
		samples[combatant.Id] = nil
		padFeet[combatant.Id] = nil
	end)"""),
(
"""		validator:Untrack(combatant.Id)
		samples[combatant.Id] = nil
	end)""",
"""		validator:Untrack(combatant.Id)
		samples[combatant.Id] = nil
		padFeet[combatant.Id] = nil
	end)"""),
(
"""-- Admin panel 2026-10-08: whether any SetExempt reason holds `id`.
function MovementValidationService:IsExempt(id: CombatantId): boolean
	return validator ~= nil and validator:IsExempt(id)
end
""",
"""-- Admin panel 2026-10-08: whether any SetExempt reason holds `id`.
function MovementValidationService:IsExempt(id: CombatantId): boolean
	return validator ~= nil and validator:IsExempt(id)
end

-- Jump pads 2026-10-09: whether a sanctioned jump pad launch (MovementValidator.GrantLaunch) is in the air.
function MovementValidationService:IsLaunching(id: CombatantId): boolean
	return validator ~= nil and validator:IsLaunching(id, now())
end
"""),
]
