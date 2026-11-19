-- shared#46 (Low): three admin attribute names were copies of Types.Keys' PlayerAttributes (RAW hunk: <T> = a tab)
return "ReplicatedStorage.Shared.Admin.AdminProtocol", 4230015760, {
{ [==[<T>  * Attributes: the Player attributes, the same strings as Keys.PlayerAttributes (server-written).]==], [==[<T>  * Attributes: the Player attributes, read from Keys.PlayerAttributes (server-written; audit 2026-11-12, shared#46).]==] },
{ [==[local Immutable = require(script.Parent.Parent.Core.Immutable)
]==], [==[local Immutable = require(script.Parent.Parent.Core.Immutable)
local Keys = require(script.Parent.Parent.Types.Keys)
]==] },
{ [==[<T>Attributes = { IsAdmin = "IsAdmin", Fly = "AdminFly", Frozen = "AdminFrozen" },]==], [==[<T>Attributes = {
<T><T>IsAdmin = Keys.PlayerAttributes.IsAdmin,
<T><T>Fly = Keys.PlayerAttributes.AdminFly,
<T><T>Frozen = Keys.PlayerAttributes.AdminFrozen,
<T>},]==] },
}
