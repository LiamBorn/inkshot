-- shared#29 (Low): "ActiveMap" hard-coded (Types.Keys owns it)
return "ReplicatedStorage.Shared.Movement.JumpPads", 2525611102, {
{ [==[local JumpPadConfig = require(ReplicatedStorage.Shared.Config.JumpPadConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
]==], [==[local JumpPadConfig = require(ReplicatedStorage.Shared.Config.JumpPadConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==] },
{ [==[local ACTIVE_MAP = "ActiveMap" -- Keys.Instances.ActiveMap]==], [==[local ACTIVE_MAP = Keys.Instances.ActiveMap -- (audit 2026-11-12, shared#29) was a copy of the name]==] },
}
