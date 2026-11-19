-- shared#46 (Low): the Form type ("Kid" | "Squid") was declared in four places; Characters/RigContract owns it
return "ReplicatedStorage.Shared.Movement.CharacterRig", 2747800564, {
{ [==[local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==], [==[local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
]==] },
{ [==[export type Form = "Kid" | "Squid"
]==], [==[export type Form = RigContract.Form -- (audit 2026-11-12, shared#46) one owner: Characters/RigContract
]==] },
}
