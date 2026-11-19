local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 371200662 or #src ~= 28733 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "PartyController.FriendsEvery = 30 -- s between GetFriendsOnline refreshes while the screen is shown\n", "PartyController.FriendsEvery = 30 -- s between GetFriendsOnline refreshes while the screen is shown\nPartyController.GameInviteSpacing = 5 -- (2026-11-12, audit client_ui_lobby#14) s between two Roblox invites to one friend\n" })
table.insert(H, { "local friendsAt = -1e9\n", "local friendsAt = -1e9\nlocal gameInvitedAt: { [number]: number } = {} -- (audit client_ui_lobby#14) friend -> when their last Roblox invite went\n" })
table.insert(H, { "\t\t\t\tnews(string.format('<font color=\"#49F365\">%s</font> joined your party', name))", "\t\t\t\tnews(string.format('<font color=\"#49F365\">%s</font> joined your party', PartyToast.escape(name)))" })
table.insert(H, { "\t\t\t\tnews(string.format(\"%s left the party\", name))", "\t\t\t\tnews(string.format(\"%s left the party\", PartyToast.escape(name)))" })
table.insert(H, { "\t\tnews(string.format('You joined <font color=\"#49F365\">%s</font>\\'s party', if leader then leader.Name else \"a\"))", "\t\tnews(string.format('You joined <font color=\"#49F365\">%s</font>\\'s party', PartyToast.escape(if leader then leader.Name else \"a\")))" })
table.insert(H, { "function PartyController:GameInvite(userId: number)\n\ttask.spawn(function()", "function PartyController:GameInvite(userId: number)\n\t-- (2026-11-12, audit client_ui_lobby#14) one Roblox invite per friend per GameInviteSpacing s: each click used to fire\n\t-- the remote, ask CanSendGameInviteAsync and open another prompt\n\tlocal t = now()\n\tif t - (gameInvitedAt[userId] or -math.huge) < PartyController.GameInviteSpacing then\n\t\treturn\n\tend\n\tgameInvitedAt[userId] = t\n\ttask.spawn(function()" })
table.insert(H, { "local startBody: () -> ()\nfunction PartyController:Start()", "-- (2026-11-12, audit client_ui_lobby#21) the one PartyBlur: Shown reuses it (a second Shown in a row used to add another\n-- that Hidden never removed, leaving the lobby blurred for the session)\nlocal function partyBlur(): BlurEffect\n\tlocal lighting = game:GetService(\"Lighting\")\n\tlocal blur = lighting:FindFirstChild(\"PartyBlur\")\n\tif blur ~= nil and blur:IsA(\"BlurEffect\") then\n\t\treturn blur\n\tend\n\tlocal made = Instance.new(\"BlurEffect\")\n\tmade.Name = \"PartyBlur\"\n\tmade.Size = 0\n\tmade.Parent = lighting\n\treturn made\nend\n\nlocal startBody: () -> ()\nfunction PartyController:Start()" })
table.insert(H, { "\t\tlocal blur = Instance.new(\"BlurEffect\")\n\t\tblur.Name = \"PartyBlur\"\n\t\tblur.Size = 0\n\t\tblur.Parent = game:GetService(\"Lighting\")\n\t\tlocal size = tonumber(boundGui and boundGui:GetAttribute(\"Blur\")) or 12", "\t\tlocal blur = partyBlur() -- (audit client_ui_lobby#21)\n\t\tlocal size = tonumber(boundGui and boundGui:GetAttribute(\"Blur\")) or 12" })
table.insert(H, { "\t\t\tgame:GetService(\"TweenService\"):Create(blur, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Size = 0 }):Play()\n\t\t\ttask.delay(0.2, function() blur:Destroy() end)", "\t\t\tgame:GetService(\"TweenService\"):Create(blur, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Size = 0 }):Play()\n\t\t\t-- (audit client_ui_lobby#21) every PartyBlur goes, unless the screen came back meanwhile (it reuses the blur)\n\t\t\ttask.delay(0.2, function()\n\t\t\t\tif shown then return end\n\t\t\t\tfor _, b in game:GetService(\"Lighting\"):GetChildren() do\n\t\t\t\t\tif b.Name == \"PartyBlur\" and b:IsA(\"BlurEffect\") then b:Destroy() end\n\t\t\t\tend\n\t\t\tend)" })
table.insert(H, { "\t\t\tif searching() ~= (state.Searching == true) then PartyController.Refresh() end\n\t\t\tscreenBinder:Step(now())\n\t\tend\n\t\tstepToast()\n\tend)\n\trefreshFriends(true)\nend", "\t\t\tif searching() ~= (state.Searching == true) then PartyController.Refresh() end\n\t\t\trefreshFriends() -- (2026-11-12, audit client_ui_lobby#22) every FriendsEvery s while shown (it only ran forced)\n\t\t\tscreenBinder:Step(now())\n\t\tend\n\t\tstepToast()\n\tend)\n\t-- (2026-11-12, audit client_ui_lobby#22) a player joining or leaving this server changes the ALL list while it is up\n\tlocal function playersChanged()\n\t\tif shown and screenBinder then\n\t\t\tPartyController.Refresh()\n\t\tend\n\tend\n\tPlayers.PlayerAdded:Connect(playersChanged)\n\tPlayers.PlayerRemoving:Connect(function()\n\t\ttask.delay(0.1, playersChanged) -- once the player is out of Players:GetPlayers()\n\tend)\n\trefreshFriends(true)\nend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1100401365 or #src ~= 30612 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 371200662 -> 1100401365 live=%d bytes=%d", PATH, sum(now), #now)
