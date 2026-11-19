--!strict
-- Compositing rules on a CPU-only canvas: newest on top, max coverage, halo only on bare surface, erase, drying.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local rendering = StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer
local SurfaceCanvas = require(rendering.SurfaceCanvas)

local ALPHA = 1048576
local HALO = 268435456
local WIDTH = 64

local function entries(list: { { number } }): buffer
	local b = buffer.create(#list * 4)
	for i, item in list do
		local index, alpha, halo = item[1], item[2], item[3] == 1
		buffer.writeu32(b, (i - 1) * 4, index + alpha * ALPHA + (if halo then HALO else 0))
	end
	return b
end

local function color(r: number, g: number, b: number): SurfaceCanvas.InkColor
	return { R = r, G = g, B = b, HaloR = 40, HaloG = 40, HaloB = 40 }
end

local function texel(canvas: SurfaceCanvas.SurfaceCanvas, index: number): (number, number, number, number)
	local mirror = canvas.Pages[1].Mirror
	local o = index * 4
	return buffer.readu8(mirror, o), buffer.readu8(mirror, o + 1), buffer.readu8(mirror, o + 2), buffer.readu8(mirror, o + 3)
end

local function newCanvas(): SurfaceCanvas.SurfaceCanvas
	local canvas = SurfaceCanvas.new({ { Width = WIDTH, Height = 32 } }, false)
	assert(canvas, "canvas")
	return canvas
end

return function(t: TestKit.Context)
	local LIME = color(180, 238, 30)
	local MAGENTA = color(226, 38, 196)

	t.it("writes full coverage in the ink colour and tags the texel with the splat", function()
		local canvas = newCanvas()
		canvas:Composite(1, entries({ { 5, 255 } }), 0, 1, LIME, 17, false)
		local r, g, b, a = texel(canvas, 5)
		t.expect({ r, g, b, a }).toEqual({ 180, 238, 30, 255 })
		t.expect(buffer.readu8(canvas.Pages[1].Stamps, 5)).toBe(17)
	end)

	t.it("keeps the ink colour with partial alpha over bare surface (no dark fringe)", function()
		local canvas = newCanvas()
		canvas:Composite(1, entries({ { 6, 100 } }), 0, 1, LIME, 1, false)
		local r, g, b, a = texel(canvas, 6)
		t.expect({ r, g, b, a }).toEqual({ 180, 238, 30, 100 })
	end)

	t.it("puts the newest ink on top and keeps the union coverage", function()
		local canvas = newCanvas()
		canvas:Composite(1, entries({ { 7, 255 }, { 8, 255 } }), 0, 2, LIME, 1, false)
		canvas:Composite(1, entries({ { 7, 255 }, { 8, 128 } }), 0, 2, MAGENTA, 2, false)
		local r7, g7, b7, a7 = texel(canvas, 7)
		t.expect({ r7, g7, b7, a7 }).toEqual({ 226, 38, 196, 255 })
		-- an anti-aliased magenta edge over lime: blended colour, still fully opaque
		local r8, _, _, a8 = texel(canvas, 8)
		t.expect(a8).toBe(255)
		t.expect(r8 > 180 and r8 < 226).toBe(true)
	end)

	t.it("ends with the last owner after repeated overwrites", function()
		local canvas = newCanvas()
		local sequence = { LIME, MAGENTA, LIME, MAGENTA, LIME }
		for index, ink in sequence do
			canvas:Composite(1, entries({ { 9, 255 }, { 10, 200 } }), 0, 2, ink, index, false)
		end
		local r, g, b = texel(canvas, 9)
		t.expect({ r, g, b }).toEqual({ 180, 238, 30 })
		t.expect(buffer.readu8(canvas.Pages[1].Stamps, 9)).toBe(5)
	end)

	t.it("lays the halo on bare surface only, and lets ink cover it", function()
		local canvas = newCanvas()
		canvas:Composite(1, entries({ { 11, 255 } }), 0, 1, LIME, 1, false)
		canvas:Composite(1, entries({ { 11, 50, 1 }, { 12, 50, 1 } }), 0, 2, MAGENTA, 2, false)
		local r11, _, _, a11 = texel(canvas, 11)
		t.expect(r11).toBe(180) -- the ink was not touched
		t.expect(a11).toBe(255)
		local r12, _, _, a12 = texel(canvas, 12)
		t.expect({ r12, a12 }).toEqual({ 40, 50 })
		t.expect(buffer.readu8(canvas.Pages[1].Stamps, 12)).toBe(0) -- halo never dries
		canvas:Composite(1, entries({ { 12, 255 } }), 0, 1, LIME, 3, false)
		local r, _, _, a = texel(canvas, 12)
		t.expect({ r, a }).toEqual({ 180, 255 })
	end)

	t.it("erases with owner 0", function()
		local canvas = newCanvas()
		canvas:Composite(1, entries({ { 13, 255 } }), 0, 1, LIME, 1, false)
		canvas:Composite(1, entries({ { 13, 255 } }), 0, 1, LIME, 1, true)
		local _, _, _, a = texel(canvas, 13)
		t.expect(a).toBe(0)
	end)

	t.it("dries only the texels a splat still owns, exactly once", function()
		local canvas = newCanvas()
		local list = entries({ { 14, 255 }, { 15, 255 } })
		canvas:Composite(1, list, 0, 2, LIME, 21, false)
		canvas:Composite(1, entries({ { 15, 255 } }), 0, 1, MAGENTA, 22, false) -- newer splat takes texel 15
		t.expect(canvas:Dry(1, list, 0, 2, 21, 0.9)).toBe(1)
		local r14 = texel(canvas, 14)
		t.expect(r14).toBe(162) -- 180 x 0.9
		local r15 = texel(canvas, 15)
		t.expect(r15).toBe(226) -- still fresh magenta
		t.expect(canvas:Dry(1, list, 0, 2, 21, 0.9)).toBe(0) -- idempotent
	end)

	t.it("merges nearby dirty rects and clears them on flush", function()
		local canvas = newCanvas()
		canvas:MarkDirty(1, 0, 0, 10, 10)
		canvas:MarkDirty(1, 5, 5, 15, 12)
		canvas:MarkDirty(1, 50, 20, 60, 30)
		t.expect(#canvas.Pages[1].Dirty).toBe(2)
		t.expect(canvas:HasDirty()).toBe(true)
		local uploaded = canvas:Flush(1e9)
		t.expect(uploaded).toBeGreaterThan(0)
		t.expect(canvas:HasDirty()).toBe(false)
	end)

	t.it("uploads in bounded chunks: per call, per frame, and at least one call past the deadline", function()
		local canvas = newCanvas()
		canvas:MarkDirty(1, 0, 0, WIDTH, 32) -- 2048 texels
		local calls = canvas.FlushCalls
		t.expect(canvas:Flush(1e9, nil, 512)).toBe(2048)
		t.expect(canvas.FlushCalls - calls).toBe(4) -- 8 rows of 64 per call
		t.expect(canvas:HasDirty()).toBe(false)
		-- a frame cap leaves the rest dirty for the next frame
		canvas:MarkDirty(1, 0, 0, WIDTH, 32)
		t.expect(canvas:Flush(1024, nil, 512)).toBe(1024)
		t.expect(canvas:HasDirty()).toBe(true)
		-- past the deadline one chunk still goes up (progress), then it stops
		t.expect(canvas:Flush(1e9, os.clock() - 1, 256)).toBe(256)
		t.expect(canvas:HasDirty()).toBe(true)
		t.expect(canvas:Flush(1e9)).toBe(768)
		t.expect(canvas:HasDirty()).toBe(false)
	end)

	t.it("clears everything", function()
		local canvas = newCanvas()
		canvas:Composite(1, entries({ { 3, 255 } }), 0, 1, LIME, 1, false)
		canvas:Clear()
		local _, _, _, a = texel(canvas, 3)
		t.expect(a).toBe(0)
		t.expect(canvas:HasDirty()).toBe(true) -- the image must be cleared too
	end)
end
