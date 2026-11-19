-- (teleport) an area of rising ink (a Super Jump landing marker): a pooled invisible part with rate emitters at
-- points around a ring and in the middle, and an ink column (beams), refreshed every frame while it shows.
type Field = {
	Part: BasePart,
	Preset: string,
	Points: { Attachment }, -- [1] = the middle, then the ring
	Emitters: { ParticleEmitter },
	Rates: { number }, -- each emitter's particles per second at full strength
	Base: Attachment,
	Top: Attachment,
	Beams: { Beam },
	Color: Color3?,
	Radius: number,
	Frame: number, -- Step count of its last Field call
	Phase: number,
	Age: number, -- seconds since it stopped (fading)
	Hold: number, -- seconds to fade before it pools (its particles' longest life)
}

