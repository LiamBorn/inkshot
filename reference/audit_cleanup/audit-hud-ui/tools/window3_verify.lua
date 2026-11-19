-- audit-hud-ui Modular window, step 1 (read-only): the four bases, the 34 landed copies, helpers, leftovers.
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local W = {
	{ C.MatchHud.Screens.SplattedScreenV1, 1200720383 },
	{ C.MatchHud.Screens.SplattedScreenV2, 3726308401 },
	{ C.Menus.Model.QuitModel, 435344653 },
	{ C.MatchHud.Models.LobbyLeave, 2138916268 },
}
local out = {}
for _, w in W do
	local got = sum(w[1].Source)
	table.insert(out, string.format("%s %s", w[1].Name, if got == w[2] then "ok" else "MOVED " .. got .. " (want " .. w[2] .. ")"))
end
local folder = game.ServerStorage.AuditRollback.Hud
local bad, n = {}, 0
for _, c in folder:GetChildren() do
	if c:IsA("ModuleScript") then
		n += 1
		local segs, cur = string.split(c:GetAttribute("Path"), "."), game
		-- (names with dots: try the longest match first)
		local i = 1
		while cur ~= nil and i <= #segs do
			local found = nil
			for j = #segs, i, -1 do
				local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
				if child ~= nil then
					found, i = child, j + 1
					break
				end
			end
			cur = found
		end
		if cur == nil or sum(cur.Source) ~= c:GetAttribute("AfterSum") then
			table.insert(bad, c.Name)
		end
	end
end
table.insert(out, string.format("rollback copies %d, off their after-sum: %s", n, if #bad > 0 then table.concat(bad, ", ") else "none"))
table.insert(out, "SplattedScreenParts: " .. tostring(C.MatchHud.Screens:FindFirstChild("SplattedScreenParts")))
table.insert(out, "helpers: " .. tostring(_G.HudAudit ~= nil) .. "; Studio " .. (if game:GetService("RunService"):IsRunning() then "RUNNING" else "Edit"))
return table.concat(out, "\n")
