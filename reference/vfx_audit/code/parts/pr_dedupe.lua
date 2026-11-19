-- (VFX audit, 2026-10-09) Big ink impacts drawn lately. A bomb's or special's own splat and the PaintImpactBig of the
-- paint it lays (FXController) are one splash: a big impact of the same ink within Impact.Dedupe.Radius x its size of
-- one drawn in the last Dedupe.Window seconds is not drawn again (either may arrive first).
type RecentImpact = { Position: Vector3, Size: number, Color: Color3, At: number }
local recentImpacts: { RecentImpact } = {}

local function repeatsBigImpact(position: Vector3, size: number, color: Color3): boolean
	local dedupe = ShotVfxConfig.Impact.Dedupe
	if size < dedupe.MinSize then
		return false
	end
	local now = os.clock()
	for index = #recentImpacts, 1, -1 do
		local entry = recentImpacts[index]
		if now - entry.At > dedupe.Window then
			table.remove(recentImpacts, index)
		elseif entry.Color == color and (entry.Position - position).Magnitude <= math.max(entry.Size, size) * dedupe.Radius then
			return true
		end
	end
	table.insert(recentImpacts, { Position = position, Size = size, Color = color, At = now })
	return false
end

