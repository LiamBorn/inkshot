# Round 4 (2026-11-13), perf pass, step 1: the step gets a PerfProbe label ("PartyController") so a perf capture
# (DiagnosticsController DevBridge Begin / Finish) times it before and after the perf changes. Off by default:
# while no capture runs, Wrap costs one call and one boolean check. Nothing else changes.
# Plus audit-server's Low (round 4 item 1): IsFriendsWith -> IsFriendsWithAsync (the same fallback pattern the file
# already uses for GetFriendsOnlineAsync).
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController'
HUNKS = [
    ('local RunService = game:GetService("RunService")\n', 'local RunService = game:GetService("RunService")\nlocal PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n'),
    ('\tRunService.RenderStepped:Connect(function()\n\t\tif not enabled() then return end\n', '\tRunService.RenderStepped:Connect(PerfProbe.Wrap("PartyController", function()\n\t\tif not enabled() then return end\n'),
    ('\t\tstepToast()\n\tend)\n', '\t\tstepToast()\n\tend))\n'),
    ('\t\t\t\tlocal okF, isFriend = pcall(function() return player:IsFriendsWith(p.UserId) end)\n', "\t\t\t\t-- (2026-11-13, round 4: audit-server's Low) IsFriendsWithAsync, the current name; the deprecated one only if it fails\n\t\t\t\tlocal okF, isFriend = pcall(function() return (player :: any):IsFriendsWithAsync(p.UserId) end)\n\t\t\t\tif not okF then\n\t\t\t\t\tokF, isFriend = pcall(function() return player:IsFriendsWith(p.UserId) end)\n\t\t\t\tend\n"),
]
