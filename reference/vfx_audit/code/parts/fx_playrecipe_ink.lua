	-- (VFX audit, 2026-10-09) the recipe's new ink look
	local inkLines = recipe.Ink
	if inkLines ~= nil then
		for _, line in inkLines do
			if Quality.lineAllowed(line.MinQuality, params) then
				local direction = lineDirection(line.Direction, options)
				local origin = position
				if line.Ground then
					if not groundChecked then
						groundChecked = true
						ground = groundBelow(position)
					end
					origin = ground or position
				end
				if line.Offset then
					origin += direction * line.Offset
				end
				playInk(line, origin, direction, options, radius, isLocal)
			end
		end
	end
