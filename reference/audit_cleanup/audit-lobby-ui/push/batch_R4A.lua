local out = {}
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController", 3824092679, 145348, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\t\ttable.insert(connections, RunService.RenderStepped:Connect(step))", "\t\ttable.insert(connections, RunService.RenderStepped:Connect(PerfProbe.Wrap(\"LobbyController\", step)))" }
}, 2152711346, 145540))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController", 4105396933, 44825, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\tstepConnection = RunService.RenderStepped:Connect(function(dt: number)\n\t\tMatchmakingController:Step(dt)\n\tend)", "\tstepConnection = RunService.RenderStepped:Connect(PerfProbe.Wrap(\"MatchmakingController\", function(dt: number)\n\t\tMatchmakingController:Step(dt)\n\tend))" }
}, 1131421136, 45023))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController", 3109356763, 47529, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\tstepConnection = RunService.Heartbeat:Connect(function(dt: number)\n\t\tPassController:Step(dt)\n\tend)", "\tstepConnection = RunService.Heartbeat:Connect(PerfProbe.Wrap(\"PassController\", function(dt: number)\n\t\tPassController:Step(dt)\n\tend))" }
}, 4034644779, 47720))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController", 926390376, 66368, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\t\ttable.insert(connections, RunService.Heartbeat:Connect(onStep))", "\t\ttable.insert(connections, RunService.Heartbeat:Connect(PerfProbe.Wrap(\"EquipController\", onStep)))" }
}, 3403118935, 66560))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController", 1686231608, 69767, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\t\ttable.insert(connections, RunService.RenderStepped:Connect(function(dt: number)\n\t\t\tInventoryController:Step(dt)\n\t\tend))", "\t\ttable.insert(connections, RunService.RenderStepped:Connect(PerfProbe.Wrap(\"InventoryController\", function(dt: number)\n\t\t\tInventoryController:Step(dt)\n\t\tend)))" }
}, 1772393615, 69963))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController", 3570797958, 76956, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\t\ttable.insert(connections, RunService.Heartbeat:Connect(function(dt: number)\n\t\t\tguard(\"Step\", ShopController.Step, ShopController, dt)\n\t\tend))", "\t\ttable.insert(connections, RunService.Heartbeat:Connect(PerfProbe.Wrap(\"ShopController\", function(dt: number)\n\t\t\tguard(\"Step\", ShopController.Step, ShopController, dt)\n\t\tend)))" }
}, 1755841541, 77147))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController", 2984489573, 46104, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\tstepConnection = RunService.RenderStepped:Connect(function(dt: number)\n\t\tGamemodesController:Step(dt)\n\tend)", "\tstepConnection = RunService.RenderStepped:Connect(PerfProbe.Wrap(\"GamemodesController\", function(dt: number)\n\t\tGamemodesController:Step(dt)\n\tend))" }
}, 1846114106, 46300))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyView", 1491552757, 22845, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\t\tif suspended then\n\t\t\treturn -- (weapon showroom) Resume binds the camera\n\t\tend\n\t\tif not bound then\n\t\t\tRunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, step)", "\t\tif suspended then\n\t\t\treturn -- (weapon showroom) Resume binds the camera\n\t\tend\n\t\tif not bound then\n\t\t\tRunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap(\"LobbyView\", step))" },
	{ "\t\tlastStep = os.clock() -- no turning catch-up for the suspended time\n\t\tif not bound then\n\t\t\tRunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, step)", "\t\tlastStep = os.clock() -- no turning catch-up for the suspended time\n\t\tif not bound then\n\t\t\tRunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap(\"LobbyView\", step))" }
}, 541001106, 23060))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom", 4254872187, 45262, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\t\tRunService:BindToRenderStep(Camera.RenderName, Enum.RenderPriority.Camera.Value + 2, step)", "\t\tRunService:BindToRenderStep(Camera.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap(\"Showroom\", step))" }
}, 1081294904, 45447))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range", 1826865586, 53847, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\t\t\tRunService:BindToRenderStep(Range.RenderName, Enum.RenderPriority.Camera.Value + 2, function(dt: number)\n\t\t\t\tstep(dt)\n\t\t\tend)", "\t\t\tRunService:BindToRenderStep(Range.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap(\"Showroom.Range\", function(dt: number)\n\t\t\t\tstep(dt)\n\t\t\tend))" }
}, 2722054186, 54038))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController", 1100401365, 30612, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\tRunService.RenderStepped:Connect(function()\n\t\tif not enabled() then return end\n", "\tRunService.RenderStepped:Connect(PerfProbe.Wrap(\"PartyController\", function()\n\t\tif not enabled() then return end\n" },
	{ "\t\tstepToast()\n\tend)\n", "\t\tstepToast()\n\tend))\n" },
	{ "\t\t\t\tlocal okF, isFriend = pcall(function() return player:IsFriendsWith(p.UserId) end)\n", "\t\t\t\t-- (2026-11-13, round 4: audit-server's Low) IsFriendsWithAsync, the current name; the deprecated one only if it fails\n\t\t\t\tlocal okF, isFriend = pcall(function() return (player :: any):IsFriendsWithAsync(p.UserId) end)\n\t\t\t\tif not okF then\n\t\t\t\t\tokF, isFriend = pcall(function() return player:IsFriendsWith(p.UserId) end)\n\t\t\t\tend\n" }
}, 2612422567, 31050))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.QuestController", 1621885477, 14527, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\t\ttable.insert(connections, RunService.Heartbeat:Connect(onStep))", "\t\ttable.insert(connections, RunService.Heartbeat:Connect(PerfProbe.Wrap(\"QuestController\", onStep)))" }
}, 1288602542, 14719))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.UpdateListController", 1917833846, 26081, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\tRunService.RenderStepped:Connect(function()\n\t\tlocal ok, err = pcall(step)\n\t\tif not ok then\n\t\t\twarnOnce(\"step\", \"Step failed: \" .. tostring(err))\n\t\tend\n\tend)", "\tRunService.RenderStepped:Connect(PerfProbe.Wrap(\"UpdateListController\", function()\n\t\tlocal ok, err = pcall(step)\n\t\tif not ok then\n\t\t\twarnOnce(\"step\", \"Step failed: \" .. tostring(err))\n\t\tend\n\tend))" }
}, 2878105986, 26278))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController", 2741696658, 16921, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\ttable.insert(connections, RunService.Heartbeat:Connect(step))", "\ttable.insert(connections, RunService.Heartbeat:Connect(PerfProbe.Wrap(\"AdminDashboardController\", step)))" }
}, 930296612, 17122))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.TitleController", 3146628421, 15618, {
	{ "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" },
	{ "\tconnection = RunService.RenderStepped:Connect(function(dt: number)\n\t\tTitleController:Step(dt)\n\tend)", "\tconnection = RunService.RenderStepped:Connect(PerfProbe.Wrap(\"TitleController\", function(dt: number)\n\t\tTitleController:Step(dt)\n\tend))" }
}, 3359938720, 15810))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyModel", 4134162449, 10646, {
	{ "\tTargetFriendsOnly = \"%s only takes party invites from friends\",\n})", "\tTargetFriendsOnly = \"%s only takes party invites from friends\",\n\t-- (2026-11-13, round 4) audit-server: an invite to a player whose profile is still loading (PartyCore, L6)\n\tTargetLoading = \"%s is still loading in: invite again in a moment\",\n})" }
}, 2076338749, 10824))
return table.concat(out, "\n")
