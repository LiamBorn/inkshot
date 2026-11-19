# Round 4 (2026-11-13), perf pass, step 1: the step gets a PerfProbe label ("InventoryController") so a perf capture
# (DiagnosticsController DevBridge Begin / Finish) times it before and after the perf changes. Off by default:
# while no capture runs, Wrap costs one call and one boolean check. Nothing else changes.
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController'
HUNKS = [
    ('local RunService = game:GetService("RunService")\n', 'local RunService = game:GetService("RunService")\nlocal PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n'),
    ('\t\ttable.insert(connections, RunService.RenderStepped:Connect(function(dt: number)\n\t\t\tInventoryController:Step(dt)\n\t\tend))', '\t\ttable.insert(connections, RunService.RenderStepped:Connect(PerfProbe.Wrap("InventoryController", function(dt: number)\n\t\t\tInventoryController:Step(dt)\n\t\tend)))'),
]
