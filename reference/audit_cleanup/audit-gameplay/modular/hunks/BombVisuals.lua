-- client_gameplay#62 (Low, the name part): the combatants folder name was hard-coded (Types.Keys owns it)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController.BombVisuals", 2995628465, {
{ [==[local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
]==], [==[local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==] },
{ [==[    local folder = ReplicatedStorage:FindFirstChild("Combatants")]==], [==[    local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder) -- (audit 2026-11-12, client_gameplay#62)]==] },
}
