--!strict
--[[
	GamemodeSelectorLayout.spec (Gamemode Selector build, gs-specs, 2026-11-13; plan reference/gamemode_selector/PLAN.md
	§6, contract reference/gamemode_selector/build/CONTRACT.md §4 / §5, record build/specs/CHANGES.md):
	GamemodesController.GamemodesLayout, the selector's device layouts and board geometry (pure maths).
	Expected values: PLAN §6 and the preview that rendered the approved videos (preview/gamemode.js GS.layout: the board
	scales about the screen centre, so a board point lands at (W/2 + (x - 960) cs, H/2 + (y - 540) cs)). PC, console
	(TV x1.008 = 90 % title-safe x 1.12) and tablet match GS.layout exactly. Phones: Layout.fit takes the gui's SAFE
	AREA in pt (the notch and home indicator are outside it), so its margins are the lead's (70 pt X row, 8 pt edges),
	not GS.layout's canvas px (1.3 px per pt): the lead's numbers are pinned (2026-11-13, agreed) and the PLAN's phone
	sizes are checked through them (titles 17 pt, CTF 21 pt, header 14 pt, cards ~231 x 124 pt, X 46 pt; squares 58 pt).
	Board numbers: the Figma frame's own geometry (gs-import read it 2026-11-13 22:1xZ; CONTRACT §4 note, GamemodesLayout
	v2 / v3): cards top 454, squares 100 px 8 apart from y 854 (centres 906 / 1014), header lines 2 px (354..793 /
	1128..1566), stars 814.1 / 1107, titles at card y 71 / 78.5, subtitles 107.5; Roblox TextSize = the template's (TitleTextSize ...).
	Checks: the board constants against CONTRACT §4 (cards, header, chips, ring, squares, the Selected lean), the
	centred party row, detect (Force, TenFoot, touch phone / tablet at 500 pt), fit for PC 1920 x 1080, ultrawide
	2560 x 1080, PC 1024 x 768, TV 1920 x 1080, tablet 1024 x 768, phone 844 x 390, the UI Scale setting (PC / TV grow
	and shrink about the screen centre and stay on screen; touch layouts only shrink), toScreen, backdrop.
	Vector2 keeps float32 (about 7 digits), so screen / board px checks allow 1e-3.
	Skips while the module is not in this place.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers:FindFirstChild("GamemodesController")
local LayoutModule = if Folder ~= nil then Folder:FindFirstChild("GamemodesLayout") else nil

-- CONTRACT §4 (board px of the user's Figma frame, 1920 x 1080)
local CARDS = {
	CaptureTheFlagCard = { Order = 1, ModeId = "CaptureTheFlag", QueueId = "QuickCaptureTheFlag", X = 354, W = 393, Ink = Color3.fromRGB(174, 180, 194),
		Face = { Color3.fromRGB(242, 244, 248), Color3.fromRGB(174, 180, 194), Color3.fromRGB(74, 82, 98) }, Title = "Capture the Flag",
		TitleSize = 36.5, TitleY = 71, TitleStroke = 3.2, TitleTextSize = 45.3, Fixed = "Steal the enemy flag to score!", Figma = "Race to the final weapon to win!" },
	TeamDeathmatchCard = { Order = 2, ModeId = "TeamDeathmatch", QueueId = "QuickTeamDeathmatch", X = 763, W = 394, Ink = Color3.fromRGB(58, 58, 200),
		Face = { Color3.fromRGB(106, 122, 242), Color3.fromRGB(58, 58, 200), Color3.fromRGB(20, 20, 106) }, Title = "Team Deathmatch",
		TitleSize = 29.5, TitleY = 78.5, TitleStroke = 2.7, TitleTextSize = 36.8, Fixed = "The team with the most points wins!", Figma = "The team with the most points wins!" },
	FreeForAllCard = { Order = 3, ModeId = "FreeForAll", QueueId = "QuickFreeForAll", X = 1173, W = 393, Ink = Color3.fromRGB(46, 106, 216),
		Face = { Color3.fromRGB(122, 204, 255), Color3.fromRGB(46, 106, 216), Color3.fromRGB(14, 26, 90) }, Title = "Free For All",
		TitleSize = 29.5, TitleY = 78.5, TitleStroke = 2.7, TitleTextSize = 36.8, Fixed = "The player with the most points wins!", Figma = "The player with the points wins" },
}
local ORDER = { "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard" }

local Layout: any = nil

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 1.5 / 255 and math.abs(a.G - b.G) < 1.5 / 255 and math.abs(a.B - b.B) < 1.5 / 255
end

-- the preview's mapping (GS.toCanvas for PC / TV / tablet): board point -> screen px for a board scale cs about the
-- screen centre (PC, TV), or about the content centre landing on the screen centre (tablet)
local function previewPoint(W: number, H: number, cs: number, x: number, y: number, tablet: boolean): Vector2
	if tablet then
		return Vector2.new(W / 2 + (x - 960) * cs, H / 2 + (y - 685.5) * cs)
	end
	return Vector2.new(W / 2 + (x - 960) * cs, H / 2 + (y - 540) * cs)
end

-- the content block's screen rect (board x 354..1566, y 417.5..953.5) for a fit
local function contentRect(fit: any): (Vector2, Vector2)
	return Layout.toScreen(fit, 354, 417.5), Layout.toScreen(fit, 1566, 953.5)
end

return function(t: TestKit.Context)
	if LayoutModule == nil or not LayoutModule:IsA("ModuleScript") then
		t.skip("GamemodeSelectorLayout (GamemodesController.GamemodesLayout is not in this place yet)", function() end)
		return
	end
	Layout = require(LayoutModule :: ModuleScript) :: any

	t.describe("board geometry (CONTRACT §4)", function()
		t.it("is the 1920 x 1080 design board with a 1212 x 536 content block centred at (960, 685.5)", function()
			t.expect(Layout.BOARD.W).toBe(1920)
			t.expect(Layout.BOARD.H).toBe(1080)
			t.expect(Layout.CONTENT.CX).toBe(960)
			t.expect(Layout.CONTENT.CY).toBeCloseTo(685.5, 1e-9)
			t.expect(Layout.CONTENT.W).toBe(1212)
			t.expect(Layout.CONTENT.H).toBe(536)
			t.expect(Layout.PHONE_HEIGHT).toBe(500)
		end)

		t.it("places the three cards in order at board y 454..664, 16 px apart, the row centred on x 960", function()
			t.expect(Layout.CARD_ORDER).toEqual(ORDER)
			local right = nil :: number?
			for i, name in ORDER do
				local want = CARDS[name]
				local card = Layout.CARDS[name]
				t.expect(card ~= nil).toBe(true)
				t.expect(card.Order).toBe(i)
				t.expect(card.Order).toBe(want.Order)
				t.expect(card.X).toBe(want.X)
				t.expect(card.W).toBe(want.W)
				t.expect(card.Y).toBe(454)
				t.expect(card.H).toBe(210)
				if right ~= nil then
					t.expect(card.X - (right :: number)).toBe(16)
				end
				right = card.X + card.W
			end
			t.expect(Layout.CARDS.CaptureTheFlagCard.X + Layout.CARDS.FreeForAllCard.X + Layout.CARDS.FreeForAllCard.W).toBe(2 * 960)
			-- the content block holds the row (x 354..1566) and, within a pixel, the squares' bottom (954: Content is a
			-- container at (960, 685.5) 1212 x 536; its children sit at the Figma frame's board positions)
			t.expect(Layout.CARDS.CaptureTheFlagCard.X).toBe(960 - Layout.CONTENT.W / 2)
			t.expect(Layout.CARDS.FreeForAllCard.X + Layout.CARDS.FreeForAllCard.W).toBe(960 + Layout.CONTENT.W / 2)
			t.expect(Layout.SQUARES.Y + Layout.SQUARES.Size).toBeLessThanOrEqual(Layout.CONTENT.CY + Layout.CONTENT.H / 2 + 1)
			t.expect(Layout.CARDS.CaptureTheFlagCard.Y - 2).toBeGreaterThanOrEqual(Layout.CONTENT.CY - Layout.CONTENT.H / 2)
		end)

		t.it("gives each card its mode, queue, ink colour, face, title and both copies (D6, D7)", function()
			for _, name in ORDER do
				local want = CARDS[name]
				local card = Layout.CARDS[name]
				t.expect(card.ModeId).toBe(want.ModeId)
				t.expect(card.QueueId).toBe(want.QueueId)
				t.expect(near(card.Ink, want.Ink)).toBe(true)
				for i = 1, 3 do
					t.expect(near(card.Face[i], want.Face[i])).toBe(true)
				end
				t.expect(card.Title).toBe(want.Title)
				t.expect(card.TitleSize).toBeCloseTo(want.TitleSize, 1e-9)
				t.expect(card.TitleY).toBeCloseTo(want.TitleY, 1e-9)
				t.expect(card.TitleStroke).toBeCloseTo(want.TitleStroke, 1e-9)
				t.expect(card.TitleTextSize).toBeCloseTo(want.TitleTextSize, 1e-9) -- (Roblox's TextSize, the template's)
				t.expect(card.Subtitle.Fixed).toBe(want.Fixed)
				t.expect(card.Subtitle.Figma).toBe(want.Figma)
			end
			-- D7: Capture the Flag's title is drawn bigger than the other two
			t.expect(Layout.CARDS.CaptureTheFlagCard.TitleSize).toBeGreaterThan(Layout.CARDS.TeamDeathmatchCard.TitleSize)
		end)

		t.it("keeps the subtitle, chip, ring, header, squares and Selected numbers of CONTRACT §4", function()
			t.expect(Layout.SUBTITLE).toEqual({ Y = 107.5, Size = 14.6, Stroke = 1.5, TextSize = 17.8 })
			t.expect(Layout.CHIP).toEqual({ Top = 12, Right = 12, H = 22, Arcade = 84, Searching = 140, Found = 126, TextSize = 13.2, RobloxTextSize = 16 }) -- (v4: Found 126)
			t.expect(Layout.RING.Pad).toBe(6)
			t.expect(Layout.RING.Corner).toBe(13)
			t.expect(Layout.RING.Stroke).toBe(3)
			t.expect(near(Layout.RING.Color, Color3.fromRGB(178, 240, 44))).toBe(true) -- #B2F02C
			local H = Layout.HEADER
			t.expect(H.CY).toBeCloseTo(429.8, 1e-9)
			t.expect(H.LabelX).toBeCloseTo(960.3, 1e-9)
			t.expect(H.TextSize).toBeCloseTo(25.4, 1e-9)
			t.expect(H.StarY).toBe(430)
			t.expect(H.LineY).toBe(429)
			t.expect(H.LineYRight).toBe(428)
			t.expect(H.LineH).toBe(2)
			t.expect(H.Text).toBe(21)
			t.expect(H.Star).toBe(Vector2.new(22, 24)) -- (the star picture with its shadow)
			t.expect(H.LineLeft).toEqual({ 354, 793 })
			t.expect(H.LineRight).toEqual({ 1128, 1566 })
			t.expect(H.StarLeft).toBeCloseTo(814.1, 1e-9)
			t.expect(H.StarRight).toBe(1107)
			-- the lines' opacity, outer end bright: left 0.85 -> 0.12, right 0.12 -> 0.85 (left end -> right end)
			t.expect(H.LineAlpha).toEqual({ Left = { 0.85, 0.12 }, Right = { 0.12, 0.85 } })
			t.expect(Layout.SQUARES).toEqual({ Y = 854, Size = 100, Gap = 8, CX = 960, Max = 4 })
			t.expect(Layout.SELECTED).toEqual({ CardMargin = 16, SquareMargin = 10, Outline = 4, Ring = 2.5, SquareOutline = 3 })
		end)

		t.it("leans the Selected look as GameLoadout's plate (k = h / 175): (-4.2, 16.8) (394.2, 1.8) (388.8, 211.8) (7.8, 205.2)", function()
			local quad = Layout.leanQuad(393, 210)
			t.expect(#quad).toBe(4)
			t.expect(quad[1]).toBeCloseTo(Vector2.new(-4.2, 16.8), 1e-3)
			t.expect(quad[2]).toBeCloseTo(Vector2.new(394.2, 1.8), 1e-3)
			t.expect(quad[3]).toBeCloseTo(Vector2.new(388.8, 211.8), 1e-3)
			t.expect(quad[4]).toBeCloseTo(Vector2.new(7.8, 205.2), 1e-3)
			-- the squares wear the same lean at their size (100 px)
			local s = Layout.SQUARES.Size
			local square = Layout.leanQuad(s, s)
			local k = s / 175
			t.expect(square[1]).toBeCloseTo(Vector2.new(-3.5 * k, 14 * k), 1e-3)
			t.expect(square[3]).toBeCloseTo(Vector2.new(s - 3.5 * k, s + 1.5 * k), 1e-3)
			-- the Selected pictures: the card + 16 px a side (425 x 242), the square + 10 (120 x 120)
			t.expect(393 + 2 * Layout.SELECTED.CardMargin).toBe(425)
			t.expect(210 + 2 * Layout.SELECTED.CardMargin).toBe(242)
			t.expect(s + 2 * Layout.SELECTED.SquareMargin).toBe(120)
		end)

		t.it("keeps the party row centred on x 960 for 1-4 squares, 100 px squares 8 px apart (you + '+' centred at 906 / 1014)", function()
			t.expect(Layout.rowX(2, 0)).toBe(856)
			t.expect(Layout.rowX(2, 1)).toBe(964)
			t.expect(Layout.rowX(2, 0) + Layout.SQUARES.Size / 2).toBe(906)
			t.expect(Layout.rowX(2, 1) + Layout.SQUARES.Size / 2).toBe(1014)
			t.expect(Layout.rowX(1, 0)).toBe(910)
			for n = 1, 4 do
				local first = Layout.rowX(n, 0)
				local last = Layout.rowX(n, n - 1)
				t.expect(first + last + Layout.SQUARES.Size).toBeCloseTo(2 * 960, 1e-9)
				for j = 1, n - 1 do
					t.expect(Layout.rowX(n, j) - Layout.rowX(n, j - 1)).toBe(108)
				end
			end
		end)
	end)

	t.describe("detect (PLAN §6: the lobby's PhoneHeight 500)", function()
		t.it("keyboard / mouse = PC (a pad on a PC too); the ten-foot interface = Console", function()
			t.expect(Layout.detect({ Keyboard = true, Height = 1080 })).toBe("PC")
			t.expect(Layout.detect({ Keyboard = true, Gamepad = true, Height = 1080 })).toBe("PC")
			t.expect(Layout.detect({ Gamepad = true, Height = 1080 })).toBe("PC")
			t.expect(Layout.detect({ TenFoot = true, Gamepad = true, Height = 1080 })).toBe("Console")
			t.expect(Layout.detect({})).toBe("PC")
		end)

		t.it("touch without a keyboard = Phone under 500 pt tall, Tablet from 500 pt; touch + keyboard = PC", function()
			t.expect(Layout.detect({ Touch = true, Height = 390 })).toBe("Phone")
			t.expect(Layout.detect({ Touch = true, Height = 499 })).toBe("Phone")
			t.expect(Layout.detect({ Touch = true, Height = 500 })).toBe("Tablet")
			t.expect(Layout.detect({ Touch = true, Height = 768 })).toBe("Tablet")
			t.expect(Layout.detect({ Touch = true, Keyboard = true, Height = 390 })).toBe("PC")
		end)

		t.it("a forced device wins (gui ForceDevice / binder:SetDevice); an unknown one is ignored", function()
			t.expect(Layout.detect({ Force = "Phone", TenFoot = true, Height = 1080 })).toBe("Phone")
			t.expect(Layout.detect({ Force = "Console", Keyboard = true })).toBe("Console")
			t.expect(Layout.detect({ Force = "Tablet", Keyboard = true })).toBe("Tablet")
			t.expect(Layout.detect({ Force = "PC", Touch = true, Height = 390 })).toBe("PC")
			t.expect(Layout.detect({ Force = "Fridge", Touch = true, Height = 390 })).toBe("Phone")
		end)
	end)

	t.describe("fit (PLAN §6)", function()
		t.it("PC 16:9 1920 x 1080: the board at 100 %, content at (960, 685.5), subtitles on, no X row", function()
			local fit = Layout.fit(1920, 1080, "PC")
			t.expect(fit.Device).toBe("PC")
			t.expect(fit.Touch).toBe(false)
			t.expect(fit.Board).toBeCloseTo(1, 1e-9)
			t.expect(fit.Content).toBeCloseTo(1, 1e-9)
			t.expect(fit.Total).toBeCloseTo(1, 1e-9)
			t.expect(fit.ContentCenter).toBeCloseTo(Vector2.new(960, 685.5), 1e-3)
			t.expect(fit.Subtitles).toBe(true)
			t.expect(fit.SubtitleScale).toBe(1)
			t.expect(fit.HeaderScale).toBe(1)
			t.expect(fit.TopRow).toBe(0)
			t.expect(fit.Header.StarLeft).toBeCloseTo(814.1, 1e-9)
			t.expect(fit.Header.StarRight).toBe(1107)
			t.expect(fit.Header.LineLeft).toEqual({ 354, 793 })
			t.expect(fit.Header.LineRight).toEqual({ 1128, 1566 })
			t.expect(Layout.toScreen(fit, 550.5, 561)).toBeCloseTo(Vector2.new(550.5, 561), 1e-3) -- CTF's centre
		end)

		t.it("ultrawide 2560 x 1080: the board centred at 100 % (the backdrop fills the sides), nothing else moves", function()
			local fit = Layout.fit(2560, 1080, "PC")
			t.expect(fit.Board).toBeCloseTo(1, 1e-9)
			t.expect(fit.Total).toBeCloseTo(1, 1e-9)
			t.expect(fit.ContentCenter).toBeCloseTo(Vector2.new(960, 685.5), 1e-3)
			t.expect(Layout.toScreen(fit, 960, 685.5)).toBeCloseTo(Vector2.new(1280, 685.5), 1e-3)
			t.expect(Layout.toScreen(fit, 354, 456)).toBeCloseTo(Vector2.new(674, 456), 1e-3)
		end)

		t.it("PC 4:3 1024 x 768: the board fits the width (x0.5333) and everything shrinks with it", function()
			local fit = Layout.fit(1024, 768, "PC")
			t.expect(fit.Board).toBeCloseTo(1024 / 1920, 1e-9)
			t.expect(fit.Content).toBeCloseTo(1, 1e-9)
			t.expect(fit.Total).toBeCloseTo(1024 / 1920, 1e-9)
			for _, p in { { 960, 685.5 }, { 354, 417.5 }, { 1566, 953.5 }, { 1369.5, 561 } } do
				t.expect(Layout.toScreen(fit, p[1], p[2])).toBeCloseTo(previewPoint(1024, 768, 1024 / 1920, p[1], p[2], false), 1e-3)
			end
			t.expect(Layout.toScreen(fit, 960, 685.5)).toBeCloseTo(Vector2.new(512, 461.6), 1e-3)
		end)

		t.it("console / TV 1920 x 1080: 90 % title-safe x 1.12 = content x1.008 about the screen centre, subtitles x1.2 (D15)", function()
			local fit = Layout.fit(1920, 1080, "Console")
			t.expect(fit.Device).toBe("Console")
			t.expect(fit.Touch).toBe(false)
			t.expect(fit.Board).toBeCloseTo(1, 1e-9)
			t.expect(fit.Content).toBeCloseTo(1.008, 1e-9)
			t.expect(fit.Total).toBeCloseTo(1.008, 1e-9)
			t.expect(fit.ContentCenter).toBeCloseTo(Vector2.new(960, 540 + 145.5 * 1.008), 1e-3) -- (960, 686.664)
			t.expect(fit.Subtitles).toBe(true)
			t.expect(fit.SubtitleScale).toBeCloseTo(1.2, 1e-9)
			for _, p in { { 960, 685.5 }, { 354, 417.5 }, { 1566, 953.5 } } do
				t.expect(Layout.toScreen(fit, p[1], p[2])).toBeCloseTo(previewPoint(1920, 1080, 1.008, p[1], p[2], false), 1e-3)
			end
			-- the whole content block sits inside the 90 % title-safe area
			local topLeft, bottomRight = contentRect(fit)
			t.expect(topLeft.X).toBeGreaterThanOrEqual(0.05 * 1920)
			t.expect(topLeft.Y).toBeGreaterThanOrEqual(0.05 * 1080)
			t.expect(bottomRight.X).toBeLessThanOrEqual(0.95 * 1920)
			t.expect(bottomRight.Y).toBeLessThanOrEqual(0.95 * 1080)
		end)

		t.it("tablet 1024 x 768 (touch): content x1.43 of the board scale (90 % of the width), centred; subtitles ~14 pt; X 64 px", function()
			local fit = Layout.fit(1024, 768, "Tablet")
			t.expect(fit.Device).toBe("Tablet")
			t.expect(fit.Touch).toBe(true)
			t.expect(fit.Board).toBeCloseTo(1024 / 1920, 1e-9)
			t.expect(fit.Total).toBeCloseTo(0.9 * 1024 / 1212, 1e-9) -- 0.760396
			t.expect(fit.Content).toBeCloseTo(1.425743, 1e-5) -- PLAN §6: x1.43
			t.expect(fit.ContentCenter).toBeCloseTo(Vector2.new(960, 540), 1e-3)
			t.expect(Layout.toScreen(fit, 960, 685.5)).toBeCloseTo(Vector2.new(512, 384), 1e-3)
			for _, p in { { 354, 417.5 }, { 1566, 953.5 }, { 550.5, 561 } } do
				t.expect(Layout.toScreen(fit, p[1], p[2])).toBeCloseTo(previewPoint(1024, 768, fit.Total, p[1], p[2], true), 1e-3)
			end
			local topLeft, bottomRight = contentRect(fit)
			t.expect(bottomRight.X - topLeft.X).toBeCloseTo(0.9 * 1024, 1e-3) -- "<= 90 % width"
			t.expect(fit.Subtitles).toBe(true)
			t.expect(fit.SubtitleScale).toBeCloseTo(1.25, 1e-9)
			t.expect(14.6 * fit.SubtitleScale * fit.Total).toBeCloseTo(14, 0.25) -- "subtitles x1.25 (~14 pt)"
			t.expect(fit.CloseX).toEqual({ Size = 64, Right = 24, Top = 24 })
			t.expect(fit.TopRow).toBe(0)
		end)

		t.it("phone 844 x 390 (touch): content scaled up under a 70 pt X row, subtitles off, header x1.15, X 46 pt (D14)", function()
			local fit = Layout.fit(844, 390, "Phone")
			t.expect(fit.Device).toBe("Phone")
			t.expect(fit.Touch).toBe(true)
			t.expect(fit.Board).toBeCloseTo(390 / 1080, 1e-9)
			t.expect(fit.Total).toBeCloseTo((390 - 70 - 8) / 536, 1e-9) -- 0.582090: the height fills
			t.expect(fit.Content).toBeCloseTo(1.611940, 1e-5)
			t.expect(fit.ContentCenter).toBeCloseTo(Vector2.new(960, 625.8462), 1e-3)
			t.expect(fit.Subtitles).toBe(false)
			t.expect(fit.HeaderScale).toBeCloseTo(1.15, 1e-9)
			t.expect(fit.TopRow).toBe(70)
			t.expect(fit.CloseX).toEqual({ Size = 46, Right = 8, Top = 12 })
			t.expect(fit.CloseX.Top + fit.CloseX.Size).toBeLessThanOrEqual(fit.TopRow) -- the X sits in its row
			-- the content's top edge lands on the X row, its bottom 8 pt above the safe area's, centred across
			local topLeft, bottomRight = contentRect(fit)
			t.expect(topLeft.Y).toBeCloseTo(70, 1e-3)
			t.expect(bottomRight.Y).toBeCloseTo(390 - 8, 1e-3)
			t.expect((topLeft.X + bottomRight.X) / 2).toBeCloseTo(422, 1e-3)
			t.expect(topLeft.X).toBeGreaterThanOrEqual(8)
			-- PLAN §6's phone sizes (pt): titles 17 (CTF 21), header 14, cards ~231 x 124; squares 58 (PLAN said 56 for the
			-- screenshot's 96 px squares; Figma's are 100 px)
			t.expect(29.5 * fit.Total).toBeCloseTo(17, 0.5)
			t.expect(36.5 * fit.Total).toBeCloseTo(21, 0.5)
			t.expect(21 * fit.HeaderScale * fit.Total).toBeCloseTo(14, 0.5)
			t.expect(Layout.SQUARES.Size * fit.Total).toBeCloseTo(58.2, 1)
			t.expect(393 * fit.Total).toBeCloseTo(231, 3)
			t.expect(210 * fit.Total).toBeCloseTo(124, 3)
			-- the header label x1.15: the stars and the lines' inner ends move out with it, the drawn gaps kept (label ->
			-- star, star -> line: as in the frame)
			local H0 = Layout.HEADER
			local half0 = 6.024 * H0.Text
			local half = half0 * 1.15
			t.expect(fit.Header.StarLeft).toBeCloseTo(960 - half - (960 - half0 - H0.StarLeft), 1e-3)
			t.expect(fit.Header.StarRight).toBeCloseTo(960 + half + (H0.StarRight - 960 - half0), 1e-3)
			t.expect(fit.Header.LineLeft[1]).toBe(354)
			t.expect(fit.Header.LineLeft[2]).toBeCloseTo(fit.Header.StarLeft - (H0.StarLeft - H0.LineLeft[2]), 1e-3)
			t.expect(fit.Header.LineRight[1]).toBeCloseTo(fit.Header.StarRight + (H0.LineRight[1] - H0.StarRight), 1e-3)
			t.expect(fit.Header.LineRight[2]).toBe(1566)
			t.expect(fit.Header.StarLeft).toBeCloseTo(795.1244, 1e-3)
			t.expect(fit.Header.StarRight).toBeCloseTo(1125.9756, 1e-3)
		end)

		t.it("the UI Scale setting (0.8-1.2): PC / TV grow and shrink about the screen centre and stay on screen", function()
			local big = Layout.fit(1920, 1080, "PC", 1.2)
			t.expect(big.Total).toBeCloseTo(1.2, 1e-9)
			t.expect(big.ContentCenter).toBeCloseTo(Vector2.new(960, 540 + 145.5 * 1.2), 1e-3)
			local topLeft, bottomRight = contentRect(big)
			t.expect(topLeft).toBeCloseTo(previewPoint(1920, 1080, 1.2, 354, 417.5, false), 1e-3)
			t.expect(bottomRight.Y).toBeLessThanOrEqual(1080)
			t.expect(topLeft.Y).toBeGreaterThanOrEqual(0)
			local small = Layout.fit(1920, 1080, "PC", 0.8)
			t.expect(small.Total).toBeCloseTo(0.8, 1e-9)
			t.expect(Layout.toScreen(small, 960, 953.5)).toBeCloseTo(Vector2.new(960, 540 + 413.5 * 0.8), 1e-3)
			t.expect(Layout.fit(1920, 1080, "PC", 2).Total).toBeCloseTo(1.2, 1e-9) -- clamped to the setting's range
			t.expect(Layout.fit(1920, 1080, "PC", 0.1).Total).toBeCloseTo(0.8, 1e-9)
			t.expect(Layout.fit(1920, 1080, "Console", 1.2).Total).toBeCloseTo(1.008 * 1.2, 1e-9)
			-- a very short window with a big setting: the content still fits (8 px margin)
			local short = Layout.fit(1920, 150, "PC", 1.2)
			local a, b = contentRect(short)
			t.expect(a.Y).toBeGreaterThanOrEqual(0)
			t.expect(b.Y).toBeLessThanOrEqual(150 - 8 + 1e-3)
		end)

		t.it("the UI Scale setting can only shrink the touch layouts (they already fill the screen)", function()
			local phone = Layout.fit(844, 390, "Phone")
			t.expect(Layout.fit(844, 390, "Phone", 1.2).Total).toBeCloseTo(phone.Total, 1e-9)
			t.expect(Layout.fit(844, 390, "Phone", 0.8).Total).toBeCloseTo(0.8 * phone.Total, 1e-9)
			local tablet = Layout.fit(1024, 768, "Tablet")
			t.expect(Layout.fit(1024, 768, "Tablet", 1.2).Total).toBeCloseTo(tablet.Total, 1e-9)
			t.expect(Layout.fit(1024, 768, "Tablet", 0.8).Total).toBeCloseTo(0.8 * tablet.Total, 1e-9)
		end)

		t.it("the smallest phone (568 x 320 pt) still holds the whole content under the X row, titles >= 13 pt", function()
			local fit = Layout.fit(568, 320, "Phone")
			local topLeft, bottomRight = contentRect(fit)
			t.expect(topLeft.Y).toBeCloseTo(70, 1e-3)
			t.expect(bottomRight.Y).toBeLessThanOrEqual(320 - 8 + 1e-3)
			t.expect(topLeft.X).toBeGreaterThanOrEqual(8 - 1e-3)
			t.expect(bottomRight.X).toBeLessThanOrEqual(568 - 8 + 1e-3)
			t.expect(29.5 * fit.Total).toBeGreaterThanOrEqual(13)
		end)
	end)

	t.describe("backdrop (E1, E2; u = H / 1080)", function()
		t.it("1920 x 1080: glow centred at (960, 583.2), 1920 x 1188; splats 470 at (115, 985) -18 deg and 660 at (1690, 940) 12 deg", function()
			local b = Layout.backdrop(1920, 1080)
			t.expect(b.Glow.Center).toBeCloseTo(Vector2.new(960, 583.2), 1e-3)
			t.expect(b.Glow.Size).toBeCloseTo(Vector2.new(1920, 1188), 1e-3)
			t.expect(b.SplatBL.Center).toBeCloseTo(Vector2.new(115, 985), 1e-3)
			t.expect(b.SplatBL.Size).toBeCloseTo(470, 1e-3)
			t.expect(b.SplatBL.Rotation).toBe(-18)
			t.expect(b.SplatBR.Center).toBeCloseTo(Vector2.new(1690, 940), 1e-3)
			t.expect(b.SplatBR.Size).toBeCloseTo(660, 1e-3)
			t.expect(b.SplatBR.Rotation).toBe(12)
		end)

		t.it("follows the screen: the splats stay in the bottom corners on ultrawide, scaled by the height on a phone", function()
			local wide = Layout.backdrop(2560, 1080)
			t.expect(wide.Glow.Center).toBeCloseTo(Vector2.new(1280, 583.2), 1e-3)
			t.expect(wide.SplatBL.Center).toBeCloseTo(Vector2.new(115, 985), 1e-3)
			t.expect(wide.SplatBR.Center).toBeCloseTo(Vector2.new(2330, 940), 1e-3)
			local u = 390 / 1080
			local phone = Layout.backdrop(844, 390)
			t.expect(phone.Glow.Size).toBeCloseTo(Vector2.new(844, 1.1 * 390), 1e-3)
			t.expect(phone.SplatBL.Center).toBeCloseTo(Vector2.new(115 * u, 390 - 95 * u), 1e-3)
			t.expect(phone.SplatBL.Size).toBeCloseTo(470 * u, 1e-3)
			t.expect(phone.SplatBR.Center).toBeCloseTo(Vector2.new(844 - 230 * u, 390 - 140 * u), 1e-3)
			t.expect(phone.SplatBR.Size).toBeCloseTo(660 * u, 1e-3)
		end)
	end)
end
