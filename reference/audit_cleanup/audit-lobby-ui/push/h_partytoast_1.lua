local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 4202376120 or #src ~= 21188 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "function PartyToast.new(env: any): any", "-- (2026-11-12, audit client_ui_lobby#41) a display name inside RichText markup: & < > and quotes as entities\nfunction PartyToast.escape(text: string): string\n\treturn (string.gsub(text, \"[&<>\\\"']\", { [\"&\"] = \"&amp;\", [\"<\"] = \"&lt;\", [\">\"] = \"&gt;\", ['\"'] = \"&quot;\", [\"'\"] = \"&apos;\" }))\nend\n\nfunction PartyToast.new(env: any): any" })
table.insert(H, { "\tgui.Parent = if env.Parent ~= nil then env.Parent else Players.LocalPlayer:WaitForChild(\"PlayerGui\") -- (env.Parent: a spec's holder)", "\t-- (env.Parent: a spec's holder) (2026-11-12, audit client_ui_lobby#36) no yield inside the controller's Start: without a\n\t-- PlayerGui yet, the toast goes in once it exists\n\tlocal playerGui = if env.Parent ~= nil then env.Parent else Players.LocalPlayer:FindFirstChildOfClass(\"PlayerGui\")\n\tif playerGui ~= nil then\n\t\tgui.Parent = playerGui\n\telse\n\t\ttask.spawn(function()\n\t\t\tlocal later = Players.LocalPlayer:WaitForChild(\"PlayerGui\")\n\t\t\tpcall(function()\n\t\t\t\tif gui.Parent == nil then\n\t\t\t\t\tgui.Parent = later\n\t\t\t\tend\n\t\t\tend)\n\t\tend)\n\tend" })
table.insert(H, { "\t\twho.Text = string.format('%s <font transparency=\"0.4\">invited you!</font>', invite.Name)", "\t\twho.Text = string.format('%s <font transparency=\"0.4\">invited you!</font>', PartyToast.escape(invite.Name))" })
table.insert(H, { "\tlocal lastAnchor = { Right = 0, Top = 0, K = 1 }\n\tlocal function anchor(): (number, number, number)\n\t\tlocal cam = workspace.CurrentCamera\n\t\tlocal view = if cam then cam.ViewportSize else Vector2.new(1920, 1080)\n\t\tlocal lobby = env.Lobby()\n\t\tlocal players = if lobby then lobby:FindFirstChild(\"Players\", true) else nil", "\tlocal lastAnchor = { Right = 0, Top = 0, K = 1 }\n\tlocal playersFrame: Instance? = nil -- (2026-11-12, audit client_ui_lobby#31) the lobby's Players list, found once\n\tlocal function anchor(): (number, number, number)\n\t\tlocal cam = workspace.CurrentCamera\n\t\tlocal view = if cam then cam.ViewportSize else Vector2.new(1920, 1080)\n\t\tlocal lobby = env.Lobby()\n\t\t-- (audit client_ui_lobby#31) a recursive search of the lobby ran every frame while an invite showed\n\t\tlocal players = playersFrame\n\t\tif lobby == nil then\n\t\t\tplayers = nil\n\t\telseif players == nil or not players:IsDescendantOf(lobby) then\n\t\t\tplayers = lobby:FindFirstChild(\"Players\", true)\n\t\t\tplayersFrame = players\n\t\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 677149352 or #src ~= 22262 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 4202376120 -> 677149352 live=%d bytes=%d", PATH, sum(now), #now)
