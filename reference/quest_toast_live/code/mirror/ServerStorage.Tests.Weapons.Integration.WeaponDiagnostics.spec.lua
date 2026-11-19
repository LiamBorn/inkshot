--!strict
--[[
	Weapon diagnostics (playtest, Server datamodel, via the DevBridge): prints the LIVE WeaponService /
	ProjectileService counters (accepted / rejected by reason, projectiles, paint, damage requests) so
	playtest checks can read server-side acceptance, e.g. under simulated latency:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "WeaponDiagnostics" })
	Optional paint view for screenshots: set the ServerStorage attribute `WeaponPaintView` (a radius
	in studs) before the run; the gameplay paint cells around the first player's character are then
	drawn with DevTools/PaintDebug (debug parts in the playtest's Workspace, gone when it stops).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local PAINT_VIEW_ATTRIBUTE = "WeaponPaintView"

return function(t: TestKit.Context)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("weapon diagnostics (needs a playtest: Server datamodel via the DevBridge)", function() end)
		return
	end
	local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	local CharacterService = (require :: any)(Services:WaitForChild("CharacterService"))
	if not CharacterService:IsStarted() then
		t.skip("weapon diagnostics (services not booted in this VM: use the DevBridge)", function() end)
		return
	end

	t.it("reports the live weapon counters", function()
		local WeaponService = (require :: any)(Services:WaitForChild("WeaponService"))
		local ProjectileService = (require :: any)(Services:WaitForChild("ProjectileService"))
		local weapons = WeaponService:GetStats()
		local projectiles = ProjectileService:GetStats()
		local rejected: { string } = {}
		for reason, count in weapons.Rejected do
			table.insert(rejected, string.format("%s=%d", reason, count))
		end
		table.sort(rejected)
		print(
			string.format(
				"[WeaponDiagnostics] accepted=%d rejected={%s} shotFiredSent=%d | projectiles spawned=%d active=%d hitWorld=%d hitCombatant=%d expired=%d trailDrips=%d paintCalls=%d claimedCells=%d damageRequests=%d hitscans=%d",
				weapons.Accepted,
				table.concat(rejected, ", "),
				weapons.ShotFiredSent,
				projectiles.Spawned,
				ProjectileService:GetActiveCount(),
				projectiles.HitWorld,
				projectiles.HitCombatant,
				projectiles.Expired,
				projectiles.TrailDrips,
				projectiles.PaintCalls,
				projectiles.PaintClaimedCells,
				projectiles.DamageRequests,
				projectiles.Hitscans
			)
		)
		t.expect(weapons.Accepted).toBeGreaterThanOrEqual(0)
	end)

	t.it("draws the gameplay paint around the first player when asked (screenshots)", function()
		local radius = ServerStorage:GetAttribute(PAINT_VIEW_ATTRIBUTE)
		if type(radius) ~= "number" then
			return
		end
		ServerStorage:SetAttribute(PAINT_VIEW_ATTRIBUTE, nil)
		local player = Players:GetPlayers()[1]
		local character = if player ~= nil then player.Character else nil
		local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
		if root == nil or not root:IsA("BasePart") then
			return
		end
		local PaintDebug = (require :: any)(ServerStorage:WaitForChild("DevTools"):WaitForChild("PaintDebug"))
		local grid = PaintDebug.FindServerGrid()
		t.expect(grid).never.toBeNil()
		local _, cells = PaintDebug.Show(grid, root.Position, math.clamp(radius, 4, 60), { ShowNeutral = false, ShowDead = false })
		print(string.format("[WeaponDiagnostics] drew %d painted cells within %d studs of %s", cells, radius, player.Name))
	end)
end
