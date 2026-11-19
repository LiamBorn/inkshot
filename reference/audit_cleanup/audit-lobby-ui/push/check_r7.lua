-- round 7: every round-7 script at its after-checksum (base = the pre-round-7 live copy); and the switches unset
local R = {
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteController.EmoteWheel", 4184028985, 13986, 2205479351 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteController", 437627022, 26098, 3791946847 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipViewV5", 2056581855, 60813, 334877282 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController", 3935595456, 67649, 988862406 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk.WalkTouch", 1622325017, 8723, 1077325263 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast", 4188432848, 25876, 2365296761 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions", 1192103110, 163715, 203999892 },
	{ "ServerStorage.Tests.Audit.Lobby.TouchSafe.spec", 1969205524, 10313, 0 },
}
local out, ok = {}, 0
for _, r in R do
	local inst = _G.ALU.resolve(r[1])
	local src = if inst ~= nil and inst:IsA("LuaSourceContainer") then inst.Source else nil
	if src == nil then table.insert(out, "MISSING " .. r[1])
	elseif _G.ALU.sum(src) == r[2] and #src == r[3] then ok += 1
	elseif _G.ALU.sum(src) == r[4] then table.insert(out, "AT BASE " .. r[1])
	else table.insert(out, "CHANGED " .. r[1] .. " " .. _G.ALU.sum(src)) end
end
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local sw = {}
for _, s in { { C.PartyController.PartyToast, "SafeTouch" }, { C.LobbyController.LobbyWalk.WalkTouch, "SafeInsets" }, { C.EmoteController.EmoteWheel, "TouchTargets" }, { C.EquipController, "TouchBack" }, { C.EquipController.EquipViewV5, "PhoneTouchOnly" }, { C.PassController.Missions, "SafeInsets" } } do
	table.insert(sw, s[1].Name .. "." .. s[2] .. "=" .. tostring(s[1]:GetAttribute(s[2])))
end
return ok .. " / " .. #R .. " at after\n" .. table.concat(out, "\n") .. "\nswitches: " .. table.concat(sw, ", ")
