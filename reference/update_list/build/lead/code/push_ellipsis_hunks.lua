local OLD, NEW = {}, {}
OLD[1] = [===[		shrink = math.max(CARD.MinShrink, shrink * CARD.ShrinkStep)
	end
	return size, lh, lines, shrink
end
]===]
NEW[1] = [===[		shrink = math.max(CARD.MinShrink, shrink * CARD.ShrinkStep)
	end
	return size, lh, lines, shrink
end

-- D4's "…" (lead fix 2026-11-12): Roblox's TextTruncate.AtEnd leaves the "…" out when the cut falls at the end of a full
-- line, and under a UIScale (the hover grow), so a card cuts its description itself: the most whole words that fit in
-- maxLines lines at this size and width, trailing punctuation dropped, then "…" (AtEnd stays on as a backstop).
local ELLIPSIS = "\u{2026}"
local function clipText(text: string, size: number, widthPx: number, maxLines: number): string
	local w = math.max(1, math.floor(widthPx) - 1)
	local room = maxLines * lineHeight(size) + 0.5
	local function fits(s: string): boolean
		return measure(s, size, w).Y <= room
	end
	if text == "" or fits(text) then
		return text
	end
	local words = string.split(text, " ")
	local lo, hi, best = 1, #words - 1, ""
	while lo <= hi do
		local mid = (lo + hi) // 2
		local cand = string.gsub(table.concat(words, " ", 1, mid), "[%s%.,;:!%?%-]+$", "") .. ELLIPSIS
		if fits(cand) then
			best, lo = cand, mid + 1
		else
			hi = mid - 1
		end
	end
	return if best ~= "" then best else ELLIPSIS
end
]===]
OLD[2] = [===[			c.Desc.TextSize = bsize
			rect(c.Desc, CARD.Body.X, CARD.PanelY + top, CARD.Body.W, maxLines * blh + 1, CARD.W, CARD.H)
]===]
NEW[2] = [===[			c.Desc.TextSize = bsize
			c.Desc.Text = clipText(tostring(c.Entry.Description or ""), bsize, CARD.Body.W * px, maxLines)
			rect(c.Desc, CARD.Body.X, CARD.PanelY + top, CARD.Body.W, maxLines * blh + 1, CARD.W, CARD.H)
]===]
OLD[3] = [===[		full.Text = c.Desc.Text
]===]
NEW[3] = [===[		full.Text = tostring(c.Entry.Description or "") -- the whole text (the card's own may end in "…")
]===]
OLD[4] = [===[				t.expect(descTop).toBeLessThanOrEqual(nameBottom + 1)
			end
			destroy(w)
		end)
	end)
]===]
NEW[4] = [===[				t.expect(descTop).toBeLessThanOrEqual(nameBottom + 1)
			end
			destroy(w)
		end)

		t.it("a description too long for its lines is cut at a whole word and ends in an ellipsis; the opened card keeps it whole", function()
			local w = world()
			open(w)
			local text = card(w, 2).Inner.Description.Text -- PARTIES ARE HERE!: 5+ lines at 1080p, 4 fit
			t.expect(string.sub(text, -3)).toBe("\u{2026}")
			local cut = string.sub(text, 1, #text - 3)
			t.expect(#cut > 40 and #cut < #LOG[2][3]).toBe(true)
			t.expect(string.sub(LOG[2][3], 1, #cut)).toBe(cut) -- whole words of the original, in order
			t.expect(string.match(cut, "[%s%.,;:!%?%-]$")).toBeNil()
			t.expect(card(w, 3).Inner.Description.Text).toBe(LOG[3][3]) -- a short one stays whole
			w.Binder:OpenCard(1)
			step(w, 0.9)
			t.expect(state(w).Detail.Full).toBe(LOG[2][3])
			destroy(w)
		end)
	end)
]===]
