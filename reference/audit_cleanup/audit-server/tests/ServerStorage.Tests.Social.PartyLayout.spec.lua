--!strict
-- Social/PartyLayout (2026-11-08, PartyUI round 2; plan reference/party_ui/PLAN.md §6, build/r2/CONTRACT.md): which layout
-- each device gets, and the touch layouts' geometry at real screen sizes: everything on screen, nothing overlapping, every
-- touch target big enough, four members always fit, the phone's and the tablet's differences.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PartyLayout = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyLayout)

-- safe-area sizes in points (the ScreenGui uses DeviceSafeInsets): iPhone SE, iPhone 14, a wide Android, a Pro Max
local PHONES = { { 667, 375 }, { 750, 369 }, { 800, 360 }, { 814, 410 } }
-- iPad 10.2, iPad Air, iPad Pro 12.9
local TABLETS = { { 1080, 790 }, { 1180, 800 }, { 1366, 1004 } }

type Rect = { x: number, y: number, w: number, h: number }

local function inside(r: Rect, W: number, H: number): boolean
	return r.x >= -1e-6 and r.y >= -1e-6 and r.x + r.w <= W + 1e-6 and r.y + r.h <= H + 1e-6
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function member(g: any, i: number): Rect
	local M = g.Member
	return { x = M.x, y = M.y + (i - 1) * M.pitch, w = M.w, h = M.h }
end

local function eachLayout(fn: (g: any, kind: string, W: number, H: number) -> ())
	for _, size in PHONES do
		fn(PartyLayout.touch("Phone", size[1], size[2]), "Phone", size[1], size[2])
	end
	for _, size in TABLETS do
		fn(PartyLayout.touch("Tablet", size[1], size[2]), "Tablet", size[1], size[2])
	end
end

return function(t: TestKit.Context)
	t.describe("which layout", function()
		t.it("touch by height, a ten-foot pad is the TV, everything else the board", function()
			t.expect(PartyLayout.kind("Touch", 390, false)).toBe("Phone")
			t.expect(PartyLayout.kind("Touch", 499, false)).toBe("Phone")
			t.expect(PartyLayout.kind("Touch", 500, false)).toBe("Tablet")
			t.expect(PartyLayout.kind("Touch", 768, false)).toBe("Tablet")
			t.expect(PartyLayout.kind("Pad", 1080, true)).toBe("TV")
			t.expect(PartyLayout.kind("Pad", 1080, false)).toBe("Board")
			t.expect(PartyLayout.kind("PC", 1080, false)).toBe("Board")
			t.expect(PartyLayout.TvScale).toBe(0.92)
		end)
	end)

	t.describe("touch geometry at real screen sizes", function()
		t.it("keeps everything on screen", function()
			eachLayout(function(g: any, _kind: string, W: number, H: number)
				for _, r in { g.Header, g.Title, g.Count, g.Back, g.Tabs.All, g.Tabs.Friends, g.Search, g.Grid, g.Empty } do
					t.expect(inside(r, W, H)).toBe(true)
				end
				for i = 1, 4 do
					t.expect(inside(member(g, i), W, H)).toBe(true)
				end
				t.expect(g.Scroll.x + g.Scroll.w <= W).toBe(true)
			end)
		end)

		t.it("gives every touch target at least 44 pt of height", function()
			eachLayout(function(g: any)
				for _, r in { g.Back, g.Tabs.All, g.Tabs.Friends, g.Search } do
					t.expect(r.h >= 44).toBe(true)
				end
				t.expect(g.Member.h >= 44).toBe(true)
				t.expect(g.Grid.CardH >= 44).toBe(true)
			end)
		end)

		t.it("never overlaps: the party column, the list, the tabs and the search", function()
			eachLayout(function(g: any)
				local left: Rect = { x = g.Header.x, y = g.Header.y, w = g.Header.w, h = g.Back.y + g.Back.h - g.Header.y }
				t.expect(overlaps(left, g.Grid)).toBe(false)
				t.expect(overlaps(left, g.Tabs.All)).toBe(false)
				t.expect(overlaps(g.Tabs.All, g.Tabs.Friends)).toBe(false)
				t.expect(overlaps(g.Tabs.Friends, g.Search)).toBe(false)
				t.expect(overlaps(g.Search, g.Grid)).toBe(false)
				t.expect(g.Search.w >= 120).toBe(true)
			end)
		end)

		t.it("fits a full party above BACK", function()
			eachLayout(function(g: any)
				local last = member(g, 4)
				t.expect(last.y + last.h <= g.Back.y).toBe(true)
			end)
		end)

		t.it("lays the cards out in the list's width", function()
			eachLayout(function(g: any, kind: string)
				local G = g.Grid
				t.expect(G.Cols * G.CardW + (G.Cols - 1) * (G.PitchX - G.CardW)).toBeCloseTo(G.w, 1e-6)
				t.expect(G.Cols >= 2).toBe(true)
				t.expect(G.CardW >= (if kind == "Phone" then 210 else 250)).toBe(true)
				t.expect(G.Tag.y + G.Tag.h).toBeCloseTo(G.CardH, 1e-6)
				t.expect(G.Tag.w <= G.CardW).toBe(true)
			end)
		end)
	end)

	t.describe("the phone and the tablet differ as the plan says", function()
		t.it("a phone: LEAVE beside BACK, no INVITE PLAYERS label, the list fades at its edges", function()
			for _, size in PHONES do
				local g = PartyLayout.touch("Phone", size[1], size[2])
				t.expect(g.Label).toBeNil()
				t.expect(g.Leave.x).never.toBeNil()
				t.expect(overlaps(g.Leave, g.Back)).toBe(false)
				t.expect(g.Leave.h >= 44).toBe(true)
				t.expect(inside(g.Leave, size[1], size[2])).toBe(true)
				t.expect(g.FadeTop).toBe(16)
				t.expect(g.FadeBottom).toBe(27)
			end
		end)

		t.it("a tablet: the INVITE PLAYERS label stays, LEAVE goes under the last member, no fades", function()
			for _, size in TABLETS do
				local g = PartyLayout.touch("Tablet", size[1], size[2])
				t.expect(g.Label).never.toBeNil()
				t.expect(overlaps(g.Label, g.Tabs.All)).toBe(false)
				t.expect(g.Leave.x).toBeNil()
				t.expect(g.FadeTop).toBe(0)
				t.expect(g.FadeBottom).toBe(0)
			end
		end)
	end)
end
