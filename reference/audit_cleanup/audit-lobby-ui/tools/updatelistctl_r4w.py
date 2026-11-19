# Round 4 (2026-11-13), perf pass, step 1: the step gets a PerfProbe label ("UpdateListController") so a perf capture
# (DiagnosticsController DevBridge Begin / Finish) times it before and after the perf changes. Off by default:
# while no capture runs, Wrap costs one call and one boolean check. Nothing else changes.
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.UpdateListController'
HUNKS = [
    ('local RunService = game:GetService("RunService")\n', 'local RunService = game:GetService("RunService")\nlocal PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n'),
    ('\tRunService.RenderStepped:Connect(function()\n\t\tlocal ok, err = pcall(step)\n\t\tif not ok then\n\t\t\twarnOnce("step", "Step failed: " .. tostring(err))\n\t\tend\n\tend)', '\tRunService.RenderStepped:Connect(PerfProbe.Wrap("UpdateListController", function()\n\t\tlocal ok, err = pcall(step)\n\t\tif not ok then\n\t\t\twarnOnce("step", "Step failed: " .. tostring(err))\n\t\tend\n\tend))'),
]
