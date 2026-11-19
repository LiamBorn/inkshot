--!strict
--[[
	InventoryController.InventoryTabsMotion — every tween of the INVENTORY "Tabs" look as data (INVENTORY tabs build,
	2026-11-17; reference/inventory_v3/PLAN.md §5 M1–M17 and §5a E1–E13, the preview engine's numbers). Seconds;
	Style / Dir = Enum.EasingStyle / EasingDirection names. The binder InventoryScreenTabs runs them on its own clock
	(Step(dt)); nothing here yields. Pace (D2): every control tween <= 0.30 s, the open done ~0.6 s after the wipe.
	The look's switches are attributes on the template's Tabs frame (SelectPop, OutlineByRarity, AvatarStage, CountOnAll,
	Shine, Contents, Pages, InkFx; defaults in Switches below). InkFx stays false: no ink on this screen (D3).
	Owner: INVENTORY tabs build (2026-11-17).
]]

local InventoryTabsMotion = {}

-- stylua: ignore
InventoryTabsMotion.Switches = table.freeze({
	SelectPop = true, OutlineByRarity = false, AvatarStage = true, CountOnAll = true, Shine = true, Contents = true,
	Pages = false, InkFx = false,
})

local function s(time: number, style: string, dir: string, extra: { [string]: any }?): any
	local t: { [string]: any } = { Time = time, Style = style, Dir = dir }
	for k, v in extra or {} do
		t[k] = v
	end
	return table.freeze(t)
end

-- stylua: ignore
InventoryTabsMotion.T = table.freeze({
	Open = table.freeze({                       -- M1 (at the wipe's OnReveal + Lead)
		Lead = 0.05,
		Blur = s(0.22, "Quad", "Out", { To = 12 }),
		Title = s(0.15, "Cubic", "Out", { Delay = 0.05, From = -14 }),
		Underline = s(0.18, "Cubic", "Out", { Delay = 0.08, From = 0.6 }),
		Close = s(0.18, "Back", "Out", { Delay = 0.10, From = 0.6 }),
		Tabs = s(0.15, "Cubic", "Out", { Delay = 0.08, Stagger = 0.04, From = -12 }),
		Cards = s(0.15, "Cubic", "Out", { Delay = 0.18, Stagger = 0.035, From = 16 }),
		SelGrow = s(0.18, "Back", "Out", { Delay = 0.06, From = 0.7 }),
		Check = s(0.24, "Back", "Out", { Delay = 0.12 }),
		Dividers = s(0.20, "Cubic", "Out", { Delay = 0.20, Stagger = 0.06, From = 0.4 }),
		Info = s(0.18, "Cubic", "Out", { Delay = 0.20, From = 30 }),
		Button = s(0.18, "Back", "Out", { Delay = 0.34, From = 0.8 }),
		Pills = s(0.18, "Back", "Out", { Delay = 0.36, From = 0.8 }),
		Wallet = s(0.16, "Cubic", "Out", { Delay = 0.10, Stagger = 0.04, From = 18 }),
		Stage = s(0.24, "Back", "Out", { Delay = 0.15, From = 0.9 }),
	}),
	Tab = table.freeze({                        -- M2
		Plate = s(0.12, "Quad", "Out"),
		FoldOut = s(0.09, "Quad", "In", { Stagger = 0.015, To = 10 }),
		Rise = s(0.15, "Cubic", "Out", { Stagger = 0.035, From = 16 }),
		Check = s(0.24, "Back", "Out", { Delay = 0.12 }),
	}),
	Hover = table.freeze({                      -- M3 (+ the 11-11 SelectPop)
		Card = s(0.10, "Quad", "Out", { To = 1.05 }),
		Pop = s(0.22, "Back", "Out", { To = 0.4 }),
		Leave = s(0.10, "Quad", "Out"),
		Tab = 1.06, Button = 1.05, Pill = 1.06, Close = 1.07,
	}),
	Press = table.freeze({ Down = s(0.06, "Quad", "In", { To = 0.94 }), Up = s(0.14, "Back", "Out") }),   -- M4
	Select = table.freeze({                     -- M5
		Back = s(0.14, "Cubic", "Out"),
		Grow = s(0.18, "Back", "Out"),
		RollOut = s(0.09, "Quad", "In"), RollIn = s(0.14, "Cubic", "Out"),
		Line = s(0.12, "Quad", "Out", { Delay = 0.06 }),
		Bump = s(0.16, "Quad", "Out", { To = 0.08 }),
		Hide = s(0.12, "Quad", "In", { To = 0.8 }),
		PopIn = s(0.28, "Back", "Out", { Delay = 0.12, Stagger = 0.04 }),
		StageOut = s(0.12, "Quad", "In"),
		StageIn = s(0.24, "Back", "Out", { Delay = 0.06, From = 0.85 }),
	}),
	Equip = table.freeze({ Check = s(0.24, "Back", "Out", { Delay = 0.08 }), CheckOff = s(0.12, "Cubic", "In"),
		Tag = s(0.24, "Back", "Out", { From = 0.6 }), TagOff = s(0.12, "Quad", "In") }),          -- M6 / M7
	Count = table.freeze({ Bump = s(0.20, "Quad", "Out", { To = 0.08 }), Delay = 0.12 }),        -- M9 / M10
	Toast = table.freeze({ In = s(0.18, "Quad", "Out"), Hold = 2.4, Out = s(0.16, "Quad", "In") }), -- M10 / E8
	Close = table.freeze({ Cards = s(0.09, "Quad", "In", { Stagger = 0.02, To = -10 }), Fade = 0.20 }), -- M11
	Ring = s(0.12, "Cubic", "Out"),             -- M12
	Contents = table.freeze({                   -- M14
		PicOut = s(0.12, "Quad", "In"),
		Panel = s(0.20, "Back", "Out", { Delay = 0.06, From = 0.92 }),
		Rows = s(0.15, "Cubic", "Out", { Delay = 0.12, Stagger = 0.035, From = -10 }),
		Bars = s(0.30, "Quad", "Out", { Delay = 0.16, Stagger = 0.035 }),
		Fold = s(0.12, "Quad", "In", { To = 0.95 }),
	}),
	Chip = s(0.28, "Back", "Out", { Stagger = 0.04 }),   -- M15
	Inspect = table.freeze({ Delay = 0.15 }),            -- M16 (the wipe is UiScreens' own)
	Burst = table.freeze({ In = s(0.26, "Back", "Out", { From = 0.2 }), Out = s(0.22, "Quad", "In", { Delay = 0.70 }) }),
	Deny = 0.25,                                         -- a refusal's shake (s)
})

-- stylua: ignore
InventoryTabsMotion.C = table.freeze({
	White = Color3.new(1, 1, 1),
	Navy = Color3.fromHex("#080B4A"),        -- the selected tab's label
	Owned = Color3.fromHex("#2B3352"),       -- a card's art and name
	Locked = Color3.fromHex("#8D909C"),
	ChipOn = Color3.fromHex("#04FF98"),      -- the chosen amount's ring
	Dark = Color3.fromHex("#06061A"),
	Teal = Color3.fromHex("#058A62"),
	Burst = Color3.fromHex("#9BE22D"),       -- GOO BURST's preview ink (the lobby has no team)
	Gold = Color3.fromHex("#C58C3C"),
	-- the five rarities (one set for every card in the game): face / outline
	Face = table.freeze({ Common = Color3.fromHex("#E9E9E9"), Uncommon = Color3.fromHex("#01F511"), Rare = Color3.fromHex("#0192F5"),
		Epic = Color3.fromHex("#BC01F5"), Legendary = Color3.fromHex("#F58F01") }),
})

InventoryTabsMotion.Shine = table.freeze({ Period = 2, Pass = 0.8 }) -- M17 (CardShine's own numbers)

return table.freeze(InventoryTabsMotion)
