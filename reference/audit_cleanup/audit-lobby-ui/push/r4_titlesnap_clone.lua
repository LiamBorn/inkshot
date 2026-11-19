-- Round 4, meta#21 gate (execute_luau, Edit, under .studio_lock): a look-identity snapshot of player titles. Loads
-- UI.Titles.TitleRender FRESH (DevTools.FreshRequire: the live sources, not Edit's require cache), renders Inferno, Glitch
-- and TidalWave for two names on a detached Frame, steps each t = 0..6 s at 1/30 (Full, then Lite), and every 10th step
-- writes every GuiObject's / UIStroke's / UIGradient's drawn properties into a string; the result per render is the
-- (h*31 + byte) checksum of that string. Same code => same hashes (math.random is seeded per render). Runs in task.spawn;
-- results on ServerStorage.DevTools attribute "R4Snap_<TAG>" ("done ..." when finished).
local TAG = "afterclone"
local dev = game:GetService("ServerStorage").DevTools
dev:SetAttribute("R4Snap_" .. TAG, "running")
task.spawn(function()
	local ok, res = pcall(function()
		local F = loadstring(dev.FreshRequire.Source)()
		local loader = F.new()
		local liveTitles = game:GetService("StarterPlayer").StarterPlayerScripts.Client.UI.Titles
		-- a detached copy of UI.Titles with this round's hunks applied (nothing in the place changes)
		local clone = liveTitles:Clone()
		local function apply(mod: any, H: { { string } }, wantSum: number, wantLen: number)
			local src = mod.Source
			for i, h in H do
				local a, b = string.find(src, h[1], 1, true)
				assert(a ~= nil, "hunk " .. i .. " not found in " .. mod.Name)
				assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique in " .. mod.Name)
				src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
			end
			local h = 0
			for i = 1, #src do
				h = (h * 31 + string.byte(src, i)) % 4294967296
			end
			assert(h == wantSum and #src == wantLen, "after mismatch " .. mod.Name .. " " .. h .. " " .. #src)
			assert(loadstring(src) ~= nil, "compile " .. mod.Name)
			mod.Source = src
		end
		apply(clone.TitleText, {
			{ "-- ---------- layout ----------\nlocal LAYOUTS: { [string]: Layout } = {}\n", "-- ---------- layout ----------\nlocal LAYOUTS: { [string]: Layout } = {}\n-- (2026-11-13, round 4 perf, audit client_ui_meta#21) the cache is capped (a new key past LAYOUT_CAP entries clears it\n-- first: entries are measured again on demand) and a measure already running for a key is shared (MEASURING: the\n-- threads waiting for it)\nlocal LAYOUT_CAP = 512 -- ~0.7 KB an entry; a session rarely sees half of it (InventoryScreenPages pre-warms ~48)\nlocal layoutCount = 0\nlocal MEASURING: { [string]: { thread } } = {}\n" },
			{ "-- Yields (TextService). Never errors: a failed measure estimates 0.55 em per character.\nfunction TitleText.Measure(text: string, font: Font, size: number, tracking: number): Layout\n\tlocal key = layoutKey(text, font, size, tracking)\n\tlocal cached = LAYOUTS[key]\n\tif cached then\n\t\treturn cached\n\tend\n\tlocal chars = splitChars(text)\n", "-- The measuring itself (yields; a failed measure estimates 0.55 em per character and is not cached).\n-- (2026-11-13, round 4 perf, audit client_ui_meta#21) was TitleText.Measure's body, unchanged but for the cap below;\n-- TitleText.Measure looks in the cache and runs this once per key at a time\nlocal function measureLayout(key: string, text: string, font: Font, size: number, tracking: number): Layout\n\tlocal chars = splitChars(text)\n" },
			{ "\tlocal layout: Layout = { Width = total, Chars = chars, X0 = x0, W = w, CX = cx }\n\tif not failed then\n\t\tLAYOUTS[key] = layout\n\tend\n\treturn layout\nend\n", "\tlocal layout: Layout = { Width = total, Chars = chars, X0 = x0, W = w, CX = cx }\n\tif not failed then\n\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) capped: a new key past LAYOUT_CAP clears the cache first\n\t\tif LAYOUTS[key] == nil then\n\t\t\tif layoutCount >= LAYOUT_CAP then\n\t\t\t\ttable.clear(LAYOUTS)\n\t\t\t\tlayoutCount = 0\n\t\t\tend\n\t\t\tlayoutCount += 1\n\t\tend\n\t\tLAYOUTS[key] = layout\n\tend\n\treturn layout\nend\n\n-- Yields (TextService). Never errors: a failed measure estimates 0.55 em per character.\n-- (2026-11-13, round 4 perf, audit client_ui_meta#21) one measure per name / font / size / tracking at a time: a caller\n-- that finds the same measure running waits for it and gets its layout; when that one failed (and so cached\n-- nothing) the caller measures for itself, as before\nfunction TitleText.Measure(text: string, font: Font, size: number, tracking: number): Layout\n\tlocal key = layoutKey(text, font, size, tracking)\n\tlocal cached = LAYOUTS[key]\n\tif cached then\n\t\treturn cached\n\tend\n\tlocal waiting = MEASURING[key]\n\tif waiting ~= nil then\n\t\ttable.insert(waiting, coroutine.running())\n\t\tlocal shared: any = coroutine.yield()\n\t\tif shared ~= nil then\n\t\t\treturn shared\n\t\tend\n\t\treturn measureLayout(key, text, font, size, tracking)\n\tend\n\tlocal mine: { thread } = {}\n\tMEASURING[key] = mine\n\tlocal ok, layout = pcall(measureLayout, key, text, font, size, tracking)\n\tMEASURING[key] = nil\n\tlocal share = if ok and LAYOUTS[key] == layout then layout else nil\n\tfor _, waiter in mine do\n\t\tif coroutine.status(waiter) == \"suspended\" then\n\t\t\ttask.spawn(waiter, share)\n\t\tend\n\tend\n\tif not ok then\n\t\terror(layout, 0) -- whatever the measure raised, raised again for this caller\n\tend\n\treturn layout\nend\n" },
			{ "local function isHorizontal(rotation: number): boolean\n\treturn math.abs(math.cos(math.rad(rotation))) > 0.7\nend\n", "local function isHorizontal(rotation: number): boolean\n\treturn math.abs(math.cos(math.rad(rotation))) > 0.7\nend\n\n-- (2026-11-13, round 4 perf, audit client_ui_meta#21) one gradient per flush. From the first label of a Flush to the\n-- last no look code runs, and a layer's letters share one spec: its periodic stop list (TidalWave) and its unsplit\n-- sequence (vertical fills: Inferno, Glitch) come out the same for every letter, so the first letter builds them and\n-- the others reuse them (the same maths, the same values). Flush empties it before the labels.\nlocal gradMemo = {\n\tpStops = nil :: any, -- TitleMath.periodic(pStops, pShift) = pOut\n\tpShift = 0,\n\tpOut = nil :: any,\n\tfStops = nil :: any, -- flatSeq(fStops, fRotation, fOffset, fEm, fBase) = fColor, fMove\n\tfRotation = 0,\n\tfOffset = 0,\n\tfEm = 0,\n\tfBase = 0,\n\tfColor = nil :: ColorSequence?,\n\tfMove = Vector2.zero,\n}\n\nlocal function periodicOf(stops: any, shift: number): any\n\tlocal m = gradMemo\n\tif m.pOut == nil or m.pStops ~= stops or m.pShift ~= shift then\n\t\tm.pStops, m.pShift, m.pOut = stops, shift, TitleMath.periodic(stops, shift)\n\tend\n\treturn m.pOut\nend\n\n-- A gradient over the whole label (not a letter's share of a horizontal one): its colours and its offset.\nlocal function flatSeq(stops: any, rotation: number, offset: number, em: number, baseShift: number): (ColorSequence, Vector2)\n\tlocal m = gradMemo\n\tlocal memo = m.fColor\n\tif\n\t\tmemo ~= nil\n\t\tand m.fStops == stops\n\t\tand m.fRotation == rotation\n\t\tand m.fOffset == offset\n\t\tand m.fEm == em\n\t\tand m.fBase == baseShift\n\tthen\n\t\treturn memo, m.fMove\n\tend\n\tlocal r = math.rad(rotation)\n\t-- the label is `em` ems tall and its centre sits `shift` em above the canvas em middle, but the preview's\n\t-- gradient box is one em tall around that middle: map the stops along the vertical part of the axis\n\t-- (continuous in the rotation, so a spinning gradient doesn't jump)\n\tlocal sn = math.sin(r)\n\tlocal k = 1 + (em - 1) * sn * sn\n\tlocal d = baseShift * sn\n\tlocal list = stops\n\tif math.abs(k - 1) > 1e-3 or math.abs(d) > 1e-4 then\n\t\tlocal mapped = table.create(#stops)\n\t\tfor i, stop in stops do\n\t\t\tmapped[i] = { 0.5 + (stop[1] - 0.5 + d) / k, stop[2] }\n\t\tend\n\t\tlist = mapped\n\tend\n\tlocal color = colorSeq(list)\n\tlocal move = Vector2.new(math.cos(r) * offset / k, math.sin(r) * offset / k)\n\tm.fStops, m.fRotation, m.fOffset, m.fEm, m.fBase, m.fColor, m.fMove = stops, rotation, offset, em, baseShift, color, move\n\treturn color, move\nend\n" },
			{ "\t\towner[keyField] =\n\t\t\t{ spec = spec, rotation = rotation, offset = offset, shift = shift, periodic = periodic, p0 = p0, p1 = p1, base = baseShift }\n\t\tlocal stops = if periodic then TitleMath.periodic(spec.Stops, shift) else spec.Stops\n", "\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) the key table is refilled, not made again; the periodic\n\t\t-- stop list comes from the flush's memo (the same for every letter)\n\t\tif key == nil then\n\t\t\tkey = {}\n\t\t\towner[keyField] = key\n\t\tend\n\t\tkey.spec, key.rotation, key.offset, key.shift = spec, rotation, offset, shift\n\t\tkey.periodic, key.p0, key.p1, key.base = periodic, p0, p1, baseShift\n\t\tlocal stops = if periodic then periodicOf(spec.Stops, shift) else spec.Stops\n" },
			{ "\t\telse\n\t\t\tlocal r = math.rad(rotation)\n\t\t\t-- the label is `em` ems tall and its centre sits `shift` em above the canvas em middle, but the preview's\n\t\t\t-- gradient box is one em tall around that middle: map the stops along the vertical part of the axis\n\t\t\t-- (continuous in the rotation, so a spinning gradient doesn't jump)\n\t\t\tlocal sn = math.sin(r)\n\t\t\tlocal k = 1 + (em - 1) * sn * sn\n\t\t\tlocal d = baseShift * sn\n\t\t\tif math.abs(k - 1) > 1e-3 or math.abs(d) > 1e-4 then\n\t\t\t\tlocal mapped = table.create(#stops)\n\t\t\t\tfor i, stop in stops do\n\t\t\t\t\tmapped[i] = { 0.5 + (stop[1] - 0.5 + d) / k, stop[2] }\n\t\t\t\tend\n\t\t\t\tstops = mapped\n\t\t\tend\n\t\t\tg.Color = colorSeq(stops)\n\t\t\tg.Rotation = rotation\n\t\t\tg.Offset = Vector2.new(math.cos(r) * offset / k, math.sin(r) * offset / k)\n\t\tend\n", "\t\telse\n\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) built once per flush for the layer's letters (flatSeq: the\n\t\t\t-- em mapping that was here, the same maths)\n\t\t\tlocal color, move = flatSeq(stops, rotation, offset, em, baseShift)\n\t\t\tg.Color = color\n\t\t\tg.Rotation = rotation\n\t\t\tg.Offset = move\n\t\tend\n" },
			{ "\t\t_bandStyle = nil :: LayerStyle?,\n\t\t_constSpecs = {} :: { [Color3]: any },\n\t}, TitleText)\n", "\t\t_bandStyle = nil :: LayerStyle?,\n\t\t_constSpecs = {} :: { [Color3]: any },\n\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21)\n\t\t_rest = {} :: { [number]: Item }, -- per layer: its last per-letter pass with every letter at rest (restSame)\n\t\t_flushSerial = 0, -- flushes that reached the layers\n\t\tWordsOnly = false, -- word labels whatever the letters do (TitleRender.LiteSimple / RowWordLabels; false = today)\n\t\tPlain = false, -- the outline + fill only: no glow / shadow / split / shine / slices (TitleRender.LiteSimple)\n\t}, TitleText)\n" },
			{ "local IDENTITY: LetterState = {}\n", "local IDENTITY: LetterState = {}\n\n-- (2026-11-13, round 4 perf, audit client_ui_meta#21) A per-letter layer with every letter at rest (no letter state:\n-- Inferno and Glitch keep per-letter labels for their tracking) and what its last pass was written from: the style,\n-- the fill / stroke spec fields applySpec keys on and the name alpha (layout, chars, font, size and scale never change\n-- after Ready). The same again on the next flush that reaches the layers = every setter of the pass would compare\n-- equal and write nothing, so the pass is skipped. Any other pass on the layer (hidden, word labels, moving letters)\n-- leaves its serial behind, and the next pass is a full one.\nlocal function specField(spec: any, field: string): any\n\treturn if type(spec) == \"table\" then spec[field] else nil\nend\n\nlocal function restSame(rest: Item?, serial: number, style: LayerStyle, nameAlpha: number): boolean\n\tif rest == nil or rest.serial ~= serial - 1 then\n\t\treturn false\n\tend\n\tlocal fill, stroke = style.fill, style.strokeSpec\n\treturn rest.nameAlpha == nameAlpha\n\t\tand rest.color == style.color\n\t\tand rest.alpha == style.alpha\n\t\tand rest.dx == style.dx\n\t\tand rest.dy == style.dy\n\t\tand rest.strokePx == style.strokePx\n\t\tand rest.strokeAlpha == style.strokeAlpha\n\t\tand rest.fill == fill\n\t\tand rest.stroke == stroke\n\t\tand rest.fr == specField(fill, \"Rotation\")\n\t\tand rest.fo == specField(fill, \"Offset\")\n\t\tand rest.fs == specField(fill, \"Shift\")\n\t\tand rest.fp == specField(fill, \"Periodic\")\n\t\tand rest.sr == specField(stroke, \"Rotation\")\n\t\tand rest.so == specField(stroke, \"Offset\")\n\t\tand rest.ss == specField(stroke, \"Shift\")\n\t\tand rest.sp == specField(stroke, \"Periodic\")\nend\n\nlocal function restSave(self: TitleText, layer: number, serial: number, style: LayerStyle, nameAlpha: number)\n\tlocal rest = self._rest[layer]\n\tif rest == nil then\n\t\trest = {}\n\t\tself._rest[layer] = rest\n\tend\n\tlocal fill, stroke = style.fill, style.strokeSpec\n\trest.serial, rest.nameAlpha, rest.color, rest.alpha = serial, nameAlpha, style.color, style.alpha\n\trest.dx, rest.dy, rest.strokePx, rest.strokeAlpha = style.dx, style.dy, style.strokePx, style.strokeAlpha\n\trest.fill, rest.stroke = fill, stroke\n\trest.fr, rest.fo = specField(fill, \"Rotation\"), specField(fill, \"Offset\")\n\trest.fs, rest.fp = specField(fill, \"Shift\"), specField(fill, \"Periodic\")\n\trest.sr, rest.so = specField(stroke, \"Rotation\"), specField(stroke, \"Offset\")\n\trest.ss, rest.sp = specField(stroke, \"Shift\"), specField(stroke, \"Periodic\")\nend\n" },
			{ "\tlocal fn = self._letters\n\tfor i = 1, n do\n\t\tlocal st: LetterState? = nil\n\t\tif fn and self.PerLetter then\n\t\t\tst = fn(i)\n\t\tend\n\t\tstates[i] = st\n", "\tlocal fn = self._letters\n\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) resting: no letter has a state this flush; serial: this\n\t-- flush's number among those that reach the layers (restSame)\n\tlocal resting = true\n\tlocal serial = self._flushSerial + 1\n\tself._flushSerial = serial\n\tfor i = 1, n do\n\t\tlocal st: LetterState? = nil\n\t\tif fn and self.PerLetter then\n\t\t\tst = fn(i)\n\t\tend\n\t\tstates[i] = st\n\t\tif st then\n\t\t\tresting = false\n\t\tend\n" },
			{ "\tlocal useLetters = self.PerLetter and moved\n\n\t-- slices replace the shadow / split / stroke / fill / shine layers\n\tlocal sliced = self._slices ~= nil\n", "\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) WordsOnly / Plain: the look flags (both false = today's look)\n\tlocal plain = self.Plain == true\n\tlocal useLetters = self.PerLetter and moved and not self.WordsOnly\n\t-- (round 4) the gradient memo starts empty here: this flush's look code (Draw, the letter states) has run\n\tgradMemo.pStops, gradMemo.pOut, gradMemo.fStops, gradMemo.fColor = nil, nil, nil, nil\n\n\t-- slices replace the shadow / split / stroke / fill / shine layers\n\tlocal sliced = self._slices ~= nil and not plain\n" },
			{ "\t\tif not style.on or (sliced and layer >= SHADOW) then\n", "\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) Plain: the outline and the fill only\n\t\tif not style.on or (sliced and layer >= SHADOW) or (plain and layer ~= STROKE and layer ~= FILL) then\n" },
			{ "\t\t\tlocal list = letterItems(self, layer)\n\t\t\tfor i = 1, n do\n\t\t\t\tlocal item = list[i]\n", "\t\t\tlocal list = letterItems(self, layer)\n\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) every letter at rest and this layer's inputs as at its\n\t\t\t-- last resting pass (the flush before): the pass would write nothing, so it is skipped\n\t\t\tlocal still = resting and layer ~= SHINE\n\t\t\tif still and restSame(self._rest[layer], serial, style, nameAlpha) then\n\t\t\t\tself._rest[layer].serial = serial\n\t\t\t\tcontinue\n\t\t\tend\n\t\t\tfor i = 1, n do\n\t\t\t\tlocal item = list[i]\n" },
			{ "\t\t\t\twriteLabel(self, item, style, nameAlpha * math.min(1, a), p0, p1, if layer == FILL then st.fill else nil)\n\t\t\t\tsetVisible(item, true)\n\t\t\tend\n\t\tend\n\tend\nend\n", "\t\t\t\twriteLabel(self, item, style, nameAlpha * math.min(1, a), p0, p1, if layer == FILL then st.fill else nil)\n\t\t\t\tsetVisible(item, true)\n\t\t\tend\n\t\t\tif still then\n\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) what this resting pass was written from\n\t\t\t\trestSave(self, layer, serial, style, nameAlpha)\n\t\t\tend\n\t\tend\n\tend\nend\n" }
		}, 2634141672, 40657)
		apply(clone.TitleRender, {
			{ "local BOUNDS = {\n\tStandard = { 10, 4.375 }, -- 320 x 140 px at Size 32\n\tShowcase = { 13.75, 6.875 }, -- 440 x 220 px at Size 32\n}\n", "local BOUNDS = {\n\tStandard = { 10, 4.375 }, -- 320 x 140 px at Size 32\n\tShowcase = { 13.75, 6.875 }, -- 440 x 220 px at Size 32\n}\n\n-- (2026-11-13, round 4 perf, audit client_ui_meta#21) two LOOK switches for slow devices, both OFF = today's look:\n--   LiteSimple     at Lite LOD (graphics 1-3; overhead titles past the Full slots / range) the name shows as its\n--                  outline + fill word labels only: no glow / shadow / split / shine copies, no per-letter motion\n--                  (a 20-letter Inferno: ~100 labels + 80 strokes shown -> 2 labels + 1 stroke)\n--   RowWordLabels  TAB-row titles use word labels: no per-letter motion (Inferno / Glitch lose their tracking)\nTitleRender.LiteSimple = false\nTitleRender.RowWordLabels = false\n" },
			{ "\tctx.Lite = lod ~= \"Full\"\n\tlocal painter = ctx.P\n", "\tctx.Lite = lod ~= \"Full\"\n\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) the look switches above (both off: the name flags stay false)\n\tlocal simple = ctx.Lite and TitleRender.LiteSimple == true\n\tname.Plain = simple\n\tname.WordsOnly = simple or (ctx.S.row and TitleRender.RowWordLabels == true)\n\tlocal painter = ctx.P\n" }
		}, 4059064662, 12536)
		local Titles = clone
		local TitleRender = loader:Require(Titles.TitleRender) :: any
		local function sum(s: string): number
			local h = 0
			for i = 1, #s do
				h = (h * 31 + string.byte(s, i)) % 4294967296
			end
			return h
		end
		local function seq(cs: ColorSequence): string
			local t = {}
			for _, k in cs.Keypoints do
				table.insert(t, string.format("%.4f:%s", k.Time, k.Value:ToHex()))
			end
			return table.concat(t, ",")
		end
		local function nseq(ns: NumberSequence): string
			local t = {}
			for _, k in ns.Keypoints do
				table.insert(t, string.format("%.4f:%.4f", k.Time, k.Value))
			end
			return table.concat(t, ",")
		end
		local function shot(holder: Instance): string
			local parts = {}
			for _, d in holder:GetDescendants() do
				if d:IsA("GuiObject") then
					local line = string.format("%s|%s|%s|%s|%s|%.3f|%d", d.ClassName, d.Name, tostring(d.Visible),
						tostring(d.Position), tostring(d.Size), d.Rotation, d.ZIndex)
					if d:IsA("TextLabel") then
						line ..= string.format("|%s|%.4f|%s|%.4f", d.Text, d.TextTransparency, d.TextColor3:ToHex(), d.BackgroundTransparency)
					elseif d:IsA("ImageLabel") then
						line ..= string.format("|%.4f|%s", d.ImageTransparency, d.ImageColor3:ToHex())
					end
					table.insert(parts, line)
				elseif d:IsA("UIStroke") then
					table.insert(parts, string.format("S|%s|%.3f|%.4f|%s|%s", d.Parent and d.Parent.Name or "?", d.Thickness, d.Transparency,
						d.Color:ToHex(), tostring(d.Enabled)))
				elseif d:IsA("UIGradient") then
					table.insert(parts, string.format("G|%s|%s|%s|%s|%.3f|%s", d.Parent and d.Parent.Name or "?", seq(d.Color),
						nseq(d.Transparency), tostring(d.Offset), d.Rotation, tostring(d.Enabled)))
				end
			end
			return table.concat(parts, "\n")
		end
		local out = {}
		for _, id in { "Inferno", "Glitch", "TidalWave" } do
			for _, name in { "Liam", "SplatMaster2000" } do
				for _, lod in { "Full", "Lite" } do
					math.randomseed(12345)
					local holder = Instance.new("Frame")
					local r = TitleRender.new(holder, id, name, { Size = 32, Surface = "Preview" })
					local deadline = os.clock() + 6
					while not r.Ready and os.clock() < deadline do
						task.wait(0.03)
					end
					local all = {}
					for i = 0, 180 do
						r:Step(i / 30, 1 / 30, lod)
						if i % 10 == 0 then
							table.insert(all, shot(holder))
						end
					end
					local text = table.concat(all, "\n#\n")
					table.insert(out, string.format("%s/%s/%s=%d:%d", id, name, lod, sum(text), #text))
					pcall(function()
						r:Destroy()
					end)
					holder:Destroy()
					task.wait()
				end
			end
		end
		clone:Destroy() -- the detached copy
		return table.concat(out, ";")
	end)
	dev:SetAttribute("R4Snap_" .. TAG, (if ok then "done " else "ERROR ") .. tostring(res))
end)
return "R4Snap_" .. TAG
