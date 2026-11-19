-- (VFX audit, 2026-10-09) One `Ink` line of a recipe: the new ink look (the user's commSplats2 pack) through
-- ProjectileRenderer's ink VFX. Cosmetic: a failure is logged, never raised.
local function playInk(line: FXConfig.InkLine, origin: Vector3, direction: Vector3, options: PlayOptions, radius: number, isLocal: boolean)
	local color = options.Color
	local scale = (line.Scale or 1) * (options.Scale or 1)
	local kind = line.Kind
	local ok, err = pcall(function()
		if kind == "Set" and line.Set ~= nil then
			local range = if isLocal then math.huge else params.EffectDistance + 1
			ProjectileRenderer:PlayInkSet(origin, direction, color, line.Set :: string, scale, range)
		elseif kind == "Splat" then
			local size = ((line.Size or 0) + (line.SizePerRadius or 0) * radius) * (options.Scale or 1)
			ProjectileRenderer:PlayInkSplat(origin, direction, color, math.max(size, 0.5), line.Body)
		elseif kind == "Globs" then
			local total = Quality.scaleCount(line.Count or 1, params.CountScale * (options.Scale or 1))
			ProjectileRenderer:PlayInkGlobs(origin, direction, color, total, scale, line.Speed, line.Spread)
		elseif kind == "Ring" then
			ProjectileRenderer:PlayInkRing(origin, (line.Radius or 5) * scale, color)
		elseif kind == "Drip" then
			local speed = line.Speed or { 0, 0 }
			for _ = 1, Quality.scaleCount(line.Count or 1, params.CountScale) do
				local velocity = direction * (speed[1] + (speed[2] - speed[1]) * rng:NextNumber())
				ProjectileRenderer:DripInk(origin, velocity, color, (line.Width or 0.6) * scale, line.DripStyle)
			end
		end
	end)
	if not ok then
		log:Debug("ink line %s failed: %s", tostring(kind), tostring(err))
	end
end

