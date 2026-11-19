	-- (teleport, 2026-10-09) the Super Jump's ink (flight trail and goo, launch, landing marker, landing splash)
	-- through ProjectileRenderer's ink VFX
	local inkEffects: JumpMarkers.Effects = {
		Carry = function(key: string, position: Vector3, color: Color3, preset: string)
			ProjectileRenderer:CarryInk(key, position, color, preset)
		end,
		Drop = function(key: string)
			ProjectileRenderer:DropInk(key)
		end,
		Drip = function(position: Vector3, velocity: Vector3, color: Color3, width: number, style: string)
			ProjectileRenderer:DripInk(position, velocity, color, width, style)
		end,
		Splat = function(position: Vector3, normal: Vector3, color: Color3, size: number)
			ProjectileRenderer:PlayImpact(position, normal, color, size)
		end,
		Ring = function(center: Vector3, radius: number, color: Color3)
			ProjectileRenderer:PlayInkRing(center, radius, color)
		end,
		Spray = function(position: Vector3, direction: Vector3, color: Color3, set: string, scale: number, range: number?)
			ProjectileRenderer:PlayInkSet(position, direction, color, set, scale, range)
		end,
		Field = function(key: string, position: Vector3, radius: number, color: Color3, preset: string)
			ProjectileRenderer:FieldInk(key, position, radius, color, preset)
		end,
		Muzzle = function(position: Vector3, direction: Vector3, color: Color3, scale: number)
			ProjectileRenderer:PlayMuzzle(position, direction, color, 1, scale)
		end,
	}
	-- (Chat 28) charge markers follow the teammate
	markers = JumpMarkers.new(feetOf, inkEffects, function(): number?
		return CharacterController:GetCombatantId()
	end)
