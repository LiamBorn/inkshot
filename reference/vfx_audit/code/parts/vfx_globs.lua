------------------------------------------------------------------------------------------------
-- (VFX audit, 2026-10-09) glob sprays for FXController's recipes (death bursts)
------------------------------------------------------------------------------------------------

-- `count` ink-mesh globs thrown from `position` in a cone around `direction`; `scale` sizes them (speed x sqrt).
function Methods.Globs(self: Self, position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?): number
	if self._destroyed or not finite(position) or type(count) ~= "number" or count ~= count then
		return 0
	end
	if cameraDistance(self, position) > self._tier.MaxDistance then
		return 0
	end
	local axis = if finite(direction) and direction.Magnitude > 1e-3 then direction.Unit else Vector3.yAxis
	local total = math.max(0, math.floor(count + 0.5))
	local look: GlobLook = { Speed = speed, Spread = spread }
	for _ = 1, total do
		spawnBlob(self, position, axis, color, scale or 1, nil, look)
	end
	return total
end

