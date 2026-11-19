# Round 4 (2026-11-13), perf pass, step 1: the step gets a PerfProbe label ("LobbyView") so a perf capture
# (DiagnosticsController DevBridge Begin / Finish) times it before and after the perf changes. Off by default:
# while no capture runs, Wrap costs one call and one boolean check. Nothing else changes.
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyView'
HUNKS = [
    ('local RunService = game:GetService("RunService")\n', 'local RunService = game:GetService("RunService")\nlocal PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n'),
    ('\t\tif suspended then\n\t\t\treturn -- (weapon showroom) Resume binds the camera\n\t\tend\n\t\tif not bound then\n\t\t\tRunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, step)', '\t\tif suspended then\n\t\t\treturn -- (weapon showroom) Resume binds the camera\n\t\tend\n\t\tif not bound then\n\t\t\tRunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap("LobbyView", step))'),
    ('\t\tlastStep = os.clock() -- no turning catch-up for the suspended time\n\t\tif not bound then\n\t\t\tRunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, step)', '\t\tlastStep = os.clock() -- no turning catch-up for the suspended time\n\t\tif not bound then\n\t\t\tRunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap("LobbyView", step))'),
]
