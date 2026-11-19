-- (VFX audit, 2026-10-09) FXController's recipes: an ink impact (the pack's splat, or its burst with `body`), unless
-- the same big splash was just drawn there.
function ProjectileRenderer:PlayInkSplat(position: Vector3, normal: Vector3, color: Color3, size: number, body: boolean?)
	if typeof(position) ~= "Vector3" or typeof(normal) ~= "Vector3" or typeof(color) ~= "Color3" or type(size) ~= "number" then
		error("ProjectileRenderer:PlayInkSplat: expected (Vector3, Vector3, Color3, number, boolean?)", 2)
	end
	local drawn = math.max(size, 0.5)
	if repeatsBigImpact(position, drawn, color) then
		return
	end
	getVfx():Impact(position, normal, color, drawn, body == true)
end

-- (VFX audit) `count` ink-mesh globs thrown from `position` around `direction` (death bursts).
function ProjectileRenderer:PlayInkGlobs(position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?)
	if typeof(position) ~= "Vector3" or typeof(direction) ~= "Vector3" or typeof(color) ~= "Color3" or type(count) ~= "number" then
		error("ProjectileRenderer:PlayInkGlobs: expected (Vector3, Vector3, Color3, number, number?, {number}?, number?)", 2)
	end
	getVfx():Globs(position, direction, color, count, scale, speed, spread)
end

