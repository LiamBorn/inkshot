--!strict
-- Audit/Server (2026-11-13, round 5: server_match#43), Edit mode: ProjectileService caps the live projectiles of one owner
-- (ValidationConfig.Weapon.MaxActiveProjectilesPerOwner, 128: far above normal play). Past the cap a Spawn returns 0 and
-- spawns nothing (GetStats().Capped); other owners are not affected; a projectile that ends frees its slot.

local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local ValidationConfig = require(ServerScriptService.Server.Services.SecurityService.ValidationConfig)

local OWNER_A, OWNER_B = 987801, 987802

local function spec(owner: number): any
	return {
		OwnerId = owner,
		PaintOwnerId = 0,
		Origin = Vector3.new(0, 5000, 0),
		Velocity = Vector3.new(0, 0, -50),
		Params = { StraightTime = 0, Gravity = 0, Drag = 0, Lifetime = 0.05 },
		HitCombatants = false,
		HitWorld = false,
	}
end

return function(t: TestKit.Context)
	t.describe("the cap (server_match#43)", function()
		t.it("is 128 per owner: about four times the busiest weapon's live rounds", function()
			t.expect(ValidationConfig.Weapon.MaxActiveProjectilesPerOwner).toBe(128)
		end)
	end)

	if RunService:IsRunning() then
		t.skip("ProjectileService cap (Edit mode only: the live service is never patched)", function() end)
		return
	end
	local ProjectileService = (require :: any)(ServerScriptService.Server.Services.ProjectileService)

	t.afterEach(function()
		ProjectileService:_SetMaxActivePerOwner(nil)
		ProjectileService:_StepForSpec(Workspace:GetServerTimeNow() + 5) -- every spec round ends and is removed
	end)

	t.describe("ProjectileService per-owner cap", function()
		t.it("refuses an owner's spawn past the cap (0, counted); another owner still spawns", function()
			ProjectileService:_SetMaxActivePerOwner(3)
			local before = ProjectileService:GetStats().Capped
			for _ = 1, 3 do
				t.expect(ProjectileService:Spawn(spec(OWNER_A)) > 0).toBe(true)
			end
			t.expect(ProjectileService:GetActiveCountFor(OWNER_A)).toBe(3)
			t.expect(ProjectileService:Spawn(spec(OWNER_A))).toBe(0)
			t.expect(ProjectileService:GetStats().Capped).toBe(before + 1)
			t.expect(ProjectileService:GetActiveCountFor(OWNER_A)).toBe(3)
			t.expect(ProjectileService:Spawn(spec(OWNER_B)) > 0).toBe(true)
		end)

		t.it("a projectile that ends frees its owner's slot", function()
			ProjectileService:_SetMaxActivePerOwner(2)
			t.expect(ProjectileService:Spawn(spec(OWNER_A)) > 0).toBe(true)
			t.expect(ProjectileService:Spawn(spec(OWNER_A)) > 0).toBe(true)
			t.expect(ProjectileService:Spawn(spec(OWNER_A))).toBe(0)
			ProjectileService:_StepForSpec(Workspace:GetServerTimeNow() + 1) -- past their 0.05 s lifetime
			t.expect(ProjectileService:GetActiveCountFor(OWNER_A)).toBe(0)
			t.expect(ProjectileService:Spawn(spec(OWNER_A)) > 0).toBe(true)
		end)
	end)
end
