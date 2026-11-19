-- (VFX audit, 2026-10-09) A line of the new ink look (the user's commSplats2 pack), played through
-- ProjectileRenderer's ink VFX (ShotVfx) instead of FXController's particles. Placement as EmitLine.
export type InkLine = {
	Kind: string, -- "Set" (a ShotVfxConfig.Sets set), "Splat" (an impact), "Globs", "Ring", "Drip"
	Set: string?, -- Kind "Set"
	Scale: number?, -- bank scale of a set / size scale of globs and rings (x data.Scale)
	Size: number?, -- Kind "Splat": the PlayImpact size (paint radius, studs) ...
	SizePerRadius: number?, -- ... + this x data.Radius
	Body: boolean?, -- Kind "Splat": the burst instead of the surface splat
	Count: number?, -- Kind "Globs" / "Drip" (x the tier's CountScale)
	Speed: { number }?, -- Kind "Globs" / "Drip": studs/s
	Spread: number?, -- Kind "Globs": degrees around the direction
	Radius: number?, -- Kind "Ring": studs (x Scale)
	Width: number?, -- Kind "Drip"
	DripStyle: string?, -- Kind "Drip": ShotVfxConfig.DripStyles
	Direction: string?,
	Offset: number?,
	Ground: boolean?,
	MinQuality: number?,
}

