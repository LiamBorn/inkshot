-- round 6: every round-6 script at its after-checksum (base = the pre-round-6 live copy)
local R = {
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController.CrateOpenScreen", 2124096705, 32817, 426073869 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController", 615736559, 46426, 753494168 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController", 4190780433, 70364, 1772393615 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController", 3045770531, 148224, 1998940116 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Crates.CrateReveal", 1710210953, 14072, 135846816 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Crates.CrateShow", 3604772611, 38719, 4115001522 },
	{ "StarterPlayer.StarterPlayerScripts.Client.Crates.Styles.Koi", 1839935666, 34825, 1528526633 },
	{ "ServerStorage.Tests.Audit.Lobby.CrateLiveLod.spec", 1689223779, 14698, 0 },
	{ "ServerStorage.Tests.Audit.Lobby.CoinBalance.spec", 2657441277, 11899, 0 },
	{ "ServerStorage.Tests.Audit.Lobby.BootOrder.spec", 3020887575, 2223, 0 },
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
return ok .. " / " .. #R .. " at after\n" .. table.concat(out, "\n")
