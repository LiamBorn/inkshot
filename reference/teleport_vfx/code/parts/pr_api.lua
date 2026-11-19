-- (teleport, 2026-10-09) one ShotVfxConfig.Sets set at `position`, its +Y along `direction` (scale = bank size,
-- range = studs from the camera it still plays within; nil = the graphics tier's).
function ProjectileRenderer:PlayInkSet(position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?)
	if typeof(position) ~= "Vector3" or typeof(direction) ~= "Vector3" or typeof(color) ~= "Color3" or type(set) ~= "string" then
		error("ProjectileRenderer:PlayInkSet: expected (Vector3, Vector3, Color3, string, number?, number?)", 2)
	end
	getVfx():PlaySet(
		position,
		direction,
		color,
		set,
		if type(scale) == "number" then scale else nil,
		if type(range) == "number" then range else nil
	)
end

-- (teleport) an area of rising ink at `position` (call every frame while it shows; preset = ShotVfxConfig.Fields).
function ProjectileRenderer:FieldInk(key: string, position: Vector3, radius: number, color: Color3, preset: string)
	if type(key) ~= "string" or typeof(position) ~= "Vector3" or type(radius) ~= "number" or typeof(color) ~= "Color3" or type(preset) ~= "string" then
		error("ProjectileRenderer:FieldInk: expected (string, Vector3, number, Color3, string)", 2)
	end
	getVfx():Field(key, position, radius, color, preset)
end

