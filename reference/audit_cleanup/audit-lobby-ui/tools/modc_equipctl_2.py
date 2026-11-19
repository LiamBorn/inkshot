# Modular (2026-11-13, the literals audit-gameplay passed on), EquipController, round 2: the combatant records' folder
# reads Keys.Instances.CombatantsFolder ("Combatants" today) instead of a copy.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController"
HUNKS = [
    (
        """    local folder = ReplicatedStorage:FindFirstChild("Combatants")""",
        """    local folder = ReplicatedStorage:FindFirstChild((Keys :: any).Instances.CombatantsFolder) -- (2026-11-13, audit Modular)""",
    ),
]
