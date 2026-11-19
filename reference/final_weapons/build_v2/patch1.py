import sys, os, json
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'code'))
P = {}
P['WeaponsMotion.lua'] = [
(r'''	Size = Vector2.new(175, 198),
	Rest = table.freeze({
		Plate = { 0, 0, 175, 198 },
		Face = { 2.6, 2.4, 169.8, 193.3 },
		Art = { 2, 19, 170, 160 },
		Tag = { 12.3, 10, 91.9, 29.2 },
	}),
	Sel = table.freeze({
		Plate = { -11, 0, 200, 217 },
		Face = { -8, 2.6, 194.1, 211.8 },
		Art = { -8, 17, 194, 183 },
		Tag = { 3, 11, 105, 32 },
		Name = { 46, 180, 172.4, 76.7 },
	}),
''', r'''	-- (2026-11-08) the reworked frame's cards: 175 x 175; the Selected look = the same box, its own tilted pictures + a white edge
	Size = Vector2.new(175, 175),
	Rest = table.freeze({
		Plate = { 0, 0, 175, 175 },
		Face = { 5, 5, 165, 165 },
		Art = { 12.5, 22, 150, 100 },
		Tag = { 10, 10, 92, 29 },
	}),
	Sel = table.freeze({
		Plate = { 0, 0, 175, 175 },
		Face = { 5, 5, 165, 166 },
		Art = { 12.5, 22, 150, 100 },
		Tag = { 10, 10, 92, 29 },
		Name = { 46, 180, 172.4, 76.7 },
	}),
'''),
]
P['WeaponsFinalModel.lua'] = [
(r'''function Model.side(id: string, data: any, ctx: any, view: string?): { Buy: boolean, Skins: boolean, Passives: boolean }
	if view == "Skins" then
		return { Buy = false, Skins = true, Passives = false } -- SKINS reads ALL GUNS there
	end
	if Model.isSoon(id) then
		return { Buy = false, Skins = false, Passives = false }
	end
	local d = norm(data)
	local owned = safe(WeaponsModel.owns, false, id, d, ctx) == true
	local kind = Model.kindOf(id, ctx)
	local weapon = kind == "Gun" or kind == "Utility"
	return {
		Buy = not owned and Model.price(id, ctx) > 0,
		Skins = owned and weapon and #Model.skins(id, d, ctx) > 0,
		Passives = owned and weapon and #Model.passives(id, d, ctx) > 0,
	}
end
''', r'''-- (2026-11-08, the reworked frame) the bottom row: FAVORITE | EDIT (SKINS' button, also for a gun with only passives) | PREVIEW,
-- the coin pill (BUY) on a locked item; in the skins view EDIT reads ALL GUNS and PASSIVES takes FAVORITE's place
function Model.side(id: string, data: any, ctx: any, view: string?): { Buy: boolean, Skins: boolean, Passives: boolean, Favorite: boolean }
	local d = norm(data)
	if view == "Skins" then
		return { Buy = false, Skins = true, Passives = #Model.passives(id, d, ctx) > 0, Favorite = false }
	end
	if Model.isSoon(id) then
		return { Buy = false, Skins = false, Passives = false, Favorite = false }
	end
	local owned = safe(WeaponsModel.owns, false, id, d, ctx) == true
	local kind = Model.kindOf(id, ctx)
	local weapon = kind == "Gun" or kind == "Utility"
	return {
		Buy = not owned and Model.price(id, ctx) > 0,
		Skins = owned and weapon and (#Model.skins(id, d, ctx) > 0 or #Model.passives(id, d, ctx) > 0),
		Passives = false,
		Favorite = owned and weapon,
	}
end

-- (2026-11-08) a locked card's line: "Ink Sniper" -> "SNIPER"
function Model.shortName(name: string?): string
	return (string.gsub(string.upper(name or ""), "^INK%s+", ""))
end

-- (2026-11-08) FAVORITE: LobbyData.Favorites = { [itemId] = true } (ProfileAdapter)
function Model.isFavorite(id: string, data: any): boolean
	local favorites = if type(data) == "table" then data.Favorites else nil
	return type(favorites) == "table" and favorites[id] == true
end
'''),
]
P['WeaponsFinalLayout.lua'] = [
(r'''	slots = {
		{ 72, 287 }, { 272, 287 }, { 478, 290 },
		{ 72, 509 }, { 273, 508 }, { 477, 508 },
		{ 72, 727 }, { 274, 727 }, { 477, 727 },
	},
	rowStep = 220,
	view = { 40, 268, 687, 690 }, -- the preview's gridClip (40, 268, 640, 690), widened to x 727 for the Selected name tag
''', r'''	-- (2026-11-08) your reworked grid: 175 x 175 cards at x 72 / 272 / 478, rows 203 apart from y 287
	slots = {
		{ 72, 287 }, { 272, 287 }, { 478, 287 },
		{ 72, 490 }, { 272, 490 }, { 478, 490 },
		{ 72, 693 }, { 272, 693 }, { 478, 693 },
	},
	rowStep = 203,
	view = { 40, 268, 687, 690 }, -- the preview's gridClip (40, 268, 640, 690), widened to x 727 for the corner splats
'''),
(r'''	name = { 817, 58, 448, 91 },
	kills = { 916, 150, 250, 50 },
	art = { 791, 327, 500, 472 },
	test = { 908, 843.8, 254, 81 },
	testSplat = { 870.3, 885.2, 194, 5.2 },
	side = { 1178, 838, 172, 92 }, -- SKINS / PASSIVES (172 x 42, 8 apart) or BUY (172 x 92)
''', r'''	name = { 736, 74, 448, 91 }, -- (2026-11-08) the centre column is centred on the board now
	kills = { 835, 166, 250, 50 },
	art = { 710, 330, 500, 472 },
	test = { 1083, 970, 225, 80 }, -- PREVIEW
	testSplat = { 1045.3, 1010, 150, 5.2 }, -- behind the row: EDIT covers the part over it
	side = { 613, 970, 460, 80 }, -- FAVORITE | EDIT; the coin pill sits 105 px above EDIT, outside this box
'''),
(r'''	toast = { 660, 970, 760, 64 },
''', r'''	toast = { 620, 796, 680, 58 }, -- (2026-11-08) above the pill: the new bottom row took the old spot
'''),
(r'''	behind = { { 110, 110, 12, 15, 8 }, { 159, 150, 10, 3, -4 }, { 130, 130, -18, 16, -20 } },
''', r'''	behind = { { 110, 110, 12, 15, 11 }, { 159, 150, 10, -22, 38 }, { 130, 130, -18, 16, 22 } },
'''),
(r'''		Y = { 1136, 825.8, 40 },
		X = { 1158, 822, 34 },
''', r'''		Y = { 1282, 952, 40 },
		X = { 828, 954, 34 },
'''),
(r'''local TOUCH_BEHIND = { { 70, 70, 12, -4, 5 }, { 92, 87, 10, 2, -3 }, { 80, 80, -18, 10, -12 } }
''', r'''local TOUCH_BEHIND = { { 70, 70, 12, -4, 5 }, { 92, 87, 10, -22, 30 }, { 80, 80, -18, 10, 14 } }
'''),
(r'''		Card = Vector2.new(175, 198),
		Selected = { Offset = Vector2.new(-11, 0), Size = Vector2.new(200, 217) },
''', r'''		Card = Vector2.new(175, 175),
		Selected = { Offset = Vector2.new(0, 0), Size = Vector2.new(175, 175) },
'''),
(r'''		SkinsBtn = R(0, 0, 172, 42),
		PassivesBtn = R(0, 50, 172, 42),
		BuyBtn = R(0, 0, 172, 92),
		Message = R(-20, 98, 212, 26),
''', r'''		FavoriteBtn = R(0, 0, 225, 80),
		SkinsBtn = R(235, 0, 225, 80), -- EDIT
		PassivesBtn = R(0, 0, 225, 80), -- in FAVORITE's place in the skins view
		BuyBtn = R(235, -105, 225, 80), -- the coin pill, above EDIT
		Message = R(215, -137, 265, 26),
'''),
(r'''	local cw, ch = 175 * k, 198 * k
''', r'''	local cw, ch = 175 * k, 175 * k
'''),
(r'''		spots[i] = Vector2.new(x0 + c * (cw + gx) + 11 * k, y0 + r * rowStep + 4)
''', r'''		spots[i] = Vector2.new(x0 + c * (cw + gx), y0 + r * rowStep + 4)
'''),
(r'''	local reach = slot3x + Layout.TagReach * k
''', r'''	local reach = slot3x + cw -- (2026-11-08) no name tag past the card any more
'''),
(r'''	-- the side buttons in a row right of TEST (SKINS | PASSIVES, or BUY across both), "Not enough coins" under them
	local total = 2 * sideW + 10
	local side = R(W - 14 - total - 10, testY + 4, total + 20, sideH + 6 + 26)
''', r'''	-- (2026-11-08) the row as on PC: FAVORITE | EDIT under the gun (the coin pill across both on a locked item), PREVIEW at the right
	-- edge; "Not enough coins" under them
	local total = 2 * sideW + 10
	local side = R(cx - 105 - 10, testY + 4, total + 20, sideH + 6 + 26)
'''),
(r'''		TestBtn = R(cx - 105, testY, 210, testH),
		Side = side,
		SkinsBtn = R(10, 0, sideW, sideH),
		PassivesBtn = R(20 + sideW, 0, sideW, sideH),
		BuyBtn = R(10, 0, total, sideH),
''', r'''		TestBtn = R(W - 14 - 210, testY, 210, testH),
		Side = side,
		FavoriteBtn = R(10, 0, sideW, sideH),
		SkinsBtn = R(20 + sideW, 0, sideW, sideH),
		PassivesBtn = R(10, 0, sideW, sideH),
		BuyBtn = R(10, 0, total, sideH),
'''),
(r'''		Selected = { Offset = Vector2.new(-11 * k, 0), Size = Vector2.new(200 * k, 217 * k) },
''', r'''		Selected = { Offset = Vector2.new(0, 0), Size = Vector2.new(175 * k, 175 * k) },
'''),
(r'''	local br = Layout.spot(grid, count)
''', r'''	local br = Layout.spot(grid, per * math.floor((count - 1) / per) + 2) -- (2026-11-08) your BR splat: under the last row's 2nd column
'''),
(r'''		Center = Vector2.new(br.X + cw + O[2][4] * k, br.Y + ch + O[2][5] * k),
''', r'''		Center = Vector2.new(br.X + O[2][4] * k, br.Y + ch + O[2][5] * k),
'''),
(r'''	p.Skins, p.Passives, p.Buy, p.Message =
		child(p.Side, "SkinsBtn"), child(p.Side, "PassivesBtn"), child(p.Side, "BuyBtn"), child(p.Side, "Message")
''', r'''	p.Skins, p.Passives, p.Buy, p.Message, p.Favorite =
		child(p.Side, "SkinsBtn"), child(p.Side, "PassivesBtn"), child(p.Side, "BuyBtn"), child(p.Side, "Message"), child(p.Side, "FavoriteBtn")
'''),
(r'''	add(p.Passives)
	add(child(p.Passives, "Label"))
''', r'''	add(p.Passives)
	add(child(p.Passives, "Label"))
	add(p.Favorite)
	add(child(p.Favorite, "Label"))
'''),
(r'''	sideButton(p.Passives, X.PassivesBtn)
''', r'''	sideButton(p.Passives, X.PassivesBtn)
	sideButton(p.Favorite, X.FavoriteBtn)
'''),
]
P['WeaponsScreenFinal.lua'] = [
(r'''	r.PassivesLabel = labelOf(r.Passives)
''', r'''	r.PassivesLabel = labelOf(r.Passives)
	r.Favorite = first(r.Side, "FavoriteBtn") -- (2026-11-08) the reworked frame's FAVORITE; its splat shows while it's on
	r.FavoriteLabel = if r.Favorite ~= nil then labelOf(r.Favorite) else nil
	r.FavoriteSplat = if r.Favorite ~= nil then first(r.Favorite, "Splat") else nil
'''),
(r'''	local wornOverlay: { [string]: { Skin: string, Until: number } } = {}
''', r'''	local wornOverlay: { [string]: { Skin: string, Until: number } } = {}
	local favOverlay: { [string]: { On: boolean, Until: number } } = {} -- (2026-11-08) FAVORITE, until the profile agrees
'''),
(r'''	local PART_NAMES = { "Edge", "Plate", "Face", "Shade", "Texture", "Render", "Tag", "NameTag" }
''', r'''	local PART_NAMES = { "Edge", "Plate", "Face", "Shade", "Texture", "Render", "Tag", "NameTag", "SelPlate", "SelFace", "SelShade", "SelTexture" }
'''),
(r'''		local z = { Edge = 1, Plate = 2, Shadow = 2, Face = 3, Shade = 4, Texture = 5, Render = 6, Sheen = 7, Lock = 8, Tag = 9, NameTag = 10 }
		for _, name in { "Plate", "Edge", "Shadow", "Face", "Shade", "Texture", "Render", "Lock", "Tag", "NameTag" } do
''', r'''		-- (2026-11-08) Sel* = the Selected look's own tilted pictures (the reworked frame), over the rest card's
		local z = { Edge = 1, Plate = 2, SelPlate = 2, Shadow = 2, Face = 3, SelFace = 3, Shade = 4, SelShade = 4, Texture = 5, SelTexture = 5, Render = 6, Sheen = 7, Lock = 8, Tag = 9, NameTag = 10 }
		for _, name in { "Plate", "Edge", "SelPlate", "Shadow", "Face", "SelFace", "Shade", "SelShade", "Texture", "SelTexture", "Render", "Lock", "Tag", "NameTag" } do
'''),
(r'''			parts.LockPrice = first(lock, "Price", "Title", "Label")
			if parts.LockPrice == nil then
''', r'''			parts.LockName = first(lock, "LockName") -- (2026-11-08) the reworked card: the item's name under the lock
			parts.LockPrice = first(lock, "Price", "Title", "Label")
			if parts.LockPrice == nil and parts.LockName == nil then
'''),
(r'''		for _, name in { "Plate", "Face", "Shade", "Shadow", "Edge", "Texture", "Render", "Tag", "NameTag", "Lock", "Sheen" } do
''', r'''		for _, name in { "Plate", "Face", "Shade", "Shadow", "Edge", "Texture", "Render", "Tag", "NameTag", "Lock", "Sheen", "SelPlate", "SelFace", "SelShade", "SelTexture" } do
'''),
(r'''		if p.Face ~= nil and (p.Face:IsA("ImageLabel") or p.Face:IsA("ImageButton")) then
			p.Face.ImageColor3 = face
		end
''', r'''		if p.Face ~= nil and (p.Face:IsA("ImageLabel") or p.Face:IsA("ImageButton")) then
			p.Face.ImageColor3 = face
		end
		if p.SelPlate ~= nil then
			p.SelPlate.ImageColor3 = plate
		end
		if p.SelFace ~= nil then
			p.SelFace.ImageColor3 = face
		end
'''),
(r'''		if p.Stars ~= nil then
			p.Stars.Text = string.rep("★", stars)
			p.Stars.Visible = stars > 0
		end
''', r'''		if p.Stars ~= nil then
			p.Stars.Text = string.rep("★", stars)
			p.Stars.Visible = stars > 0
		end
		if p.Tag ~= nil then
			p.Tag.Visible = isSkin or e.Soon == true -- (2026-11-08) guns carry no tag in the reworked frame
		end
'''),
(r'''		c.PriceText = priceText
''', r'''		c.PriceText = priceText
		if p.LockName ~= nil and locked then
			setText(p.LockName, if isSkin then priceText else Model.shortName(e.Name or e.Id))
		end
'''),
(r'''		for _, name in { "Edge", "Plate", "Face", "Shade", "Texture" } do
			local b = at(name)
''', r'''		for _, name in { "Edge", "Plate", "Face", "Shade", "Texture", "SelPlate", "SelFace", "SelShade", "SelTexture" } do
			local b = at(name)
'''),
(r'''		local texOn = if Motion.Textures ~= false then CARD.TextureAlpha / 0.25 else 0
''', r'''		local texOn = if Motion.Textures ~= false then CARD.TextureAlpha / 0.25 else 0
		-- (2026-11-08) the Selected look's own pictures come in over the rest card, which then goes (never see-through)
		local selIn = math.clamp(s / 0.6, 0, 1)
		local restIn = 1 - math.clamp((s - 0.6) / 0.4, 0, 1)
'''),
(r'''			if name == "Edge" then
				a *= math.clamp(s, 0, 1)
			elseif name == "Texture" then
				a *= math.clamp(s, 0, 1) * texOn
			elseif name == "Lock" then
''', r'''			if name == "Edge" or name == "SelPlate" or name == "SelFace" or name == "SelShade" then
				a *= selIn
			elseif name == "SelTexture" then
				a *= selIn * texOn
			elseif name == "Plate" or name == "Face" or name == "Shade" then
				a *= restIn
			elseif name == "Texture" then
				a *= restIn * texOn
			elseif name == "Lock" then
'''),
(r'''		if on then
			c.Sel:spec(1, T.Select.Grow, 0)
''', r'''		if on then
			c.Sel:spec(1, T.Select.Grow, 0)
			-- (2026-11-08) the Selected look has the rest card's size now: M5's grow is a quick pop of the card
			c.S:set(1)
			c.S:to(1.06, T.Select.Grow.Time * 0.5, "outQuad")
			c.S:to(1, T.Select.Grow.Time, "outBack", T.Select.Grow.Time * 0.5)
'''),
(r'''	N.Buy = node(P.Buy, { Grow = 0.05, Visibility = true })
''', r'''	N.Buy = node(P.Buy, { Grow = 0.05, Visibility = true })
	N.Favorite = if P.Favorite ~= nil then node(P.Favorite, { Grow = 0.05, Visibility = true }) else nil
	if N.Favorite ~= nil then
		N.Favorite.On = m:val(0) -- white while it's on (the design's two looks)
	end
'''),
(r'''	local buySplat = pressSplatFor(P.Buy, C.Green)
''', r'''	local buySplat = pressSplatFor(P.Buy, C.Tab)
'''),
(r'''	-- M6: the side buttons that apply now pop in (+0.16 + 0.035 j, 0.28 Back Out), the others shrink out
	local sideShown = { Buy = false, Skins = false, Passives = false }
	local function layoutSide(now: boolean)
		local item = itemShown()
		local want = { Buy = false, Skins = false, Passives = false }
		if item ~= nil then
			want = Model.side(item.Id, data(), ctx, viewName)
		end
		if openState == "Closing" or openState == "Closed" then
			want = { Buy = false, Skins = false, Passives = false }
		end
		setText(P.SkinsLabel, if viewName == "Skins" then "ALL GUNS" else "SKINS")
''', r'''	-- (2026-11-08) FAVORITE: saved per gun (actions.Favorite -> RequestSetFavorite); white + its splat while on
	local sideShown = { Buy = false, Skins = false, Passives = false, Favorite = false }
	local favSplat: ImageLabel? = nil
	do
		local template = P.FavoriteSplat
		if template ~= nil and template:IsA("ImageLabel") then
			local copy = cloneOf(template, "WFFavoriteSplat")
			for _, child in copy:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			copy.Visible = false
			copy.ZIndex = math.max(0, (P.Favorite :: GuiObject).ZIndex - 1)
			copy.Parent = P.Side
			favSplat = copy
			local was = template.Visible
			template.Visible = false
			fadeSkip[template] = true
			table.insert(restore, function()
				template.Visible = was
			end)
		end
	end
	local favLit: boolean? = nil
	local function favoriteOn(id: string): boolean
		local o = favOverlay[id]
		if o ~= nil then
			if o.Until > m.T then
				return o.On
			end
			favOverlay[id] = nil
		end
		return Model.isFavorite(id, data())
	end
	local function refreshFavorite(now: boolean)
		local n = N.Favorite
		if n == nil then
			return
		end
		local item = itemShown()
		local on = sideShown.Favorite and item ~= nil and not item.Soon and favoriteOn(item.Id)
		if on == favLit and not now then
			return
		end
		local instant = now or favLit == nil
		favLit = on
		if instant then
			n.On:set(if on then 1 else 0)
		else
			n.On:to(if on then 1 else 0, 0.16, "outQuad")
		end
		local splat = favSplat
		if splat ~= nil then
			local x, y, w, h = designBox(P.FavoriteSplat)
			placeIn(splat, P.Side, x, y, w, h)
			splat.Rotation = (P.FavoriteSplat :: GuiObject).Rotation
			ink:Track(splat, splat.Size, splat.Rotation)
			if on then
				if instant then
					ink:Show(splat)
				else
					ink:Land(splat, C.White, 0)
				end
			elseif instant then
				ink:Hide(splat)
			else
				ink:Dry(splat, Motion.Ink.Dry)
			end
		end
	end

	-- M6: the side buttons that apply now pop in (+0.16 + 0.035 j, 0.28 Back Out), the others shrink out
	local function layoutSide(now: boolean)
		local item = itemShown()
		local want = { Buy = false, Skins = false, Passives = false, Favorite = false }
		if item ~= nil then
			want = Model.side(item.Id, data(), ctx, viewName)
		end
		if openState == "Closing" or openState == "Closed" then
			want = { Buy = false, Skins = false, Passives = false, Favorite = false }
		end
		setText(P.SkinsLabel, if viewName == "Skins" then "ALL GUNS" else "EDIT")
'''),
(r'''		local order = { { "Skins", N.Skins }, { "Passives", N.Passives }, { "Buy", N.Buy } }
		local j = 0
		for _, pair in order do
			local key, n = pair[1], pair[2]
''', r'''		local order = { { "Favorite", N.Favorite }, { "Skins", N.Skins }, { "Passives", N.Passives }, { "Buy", N.Buy } }
		local j = 0
		for _, pair in order do
			local key, n = pair[1], pair[2]
			if n == nil then
				continue
			end
'''),
(r'''		if not want.Passives and passivesOpen then
			self:_passives(false)
		end
		linkGraph()
''', r'''		-- (2026-11-08) the pop-up stays while its gun has passives (EDIT opens it for a gun with no skins)
		if passivesOpen and (item == nil or #Model.passives(item.Id, data(), ctx) == 0) then
			self:_passives(false)
		end
		refreshFavorite(now)
		linkGraph()
'''),
(r'''			copy.ZIndex = math.max(0, (P.Test :: GuiObject).ZIndex - 1)
''', r'''			copy.ZIndex = math.max(0, math.min((P.Test :: GuiObject).ZIndex, (P.Side :: GuiObject).ZIndex) - 1) -- behind the whole bottom row
'''),
(r'''	pressers.Skins = function()
		if not sideShown.Skins then
			return
		end
		self:_skins(viewName ~= "Skins")
	end
''', r'''	pressers.Skins = function()
		if not sideShown.Skins then
			return
		end
		-- (2026-11-08) EDIT: the gun's skins; a gun with passives but no skins goes straight to its passives
		local item = itemShown()
		if viewName ~= "Skins" and item ~= nil and #Model.skins(item.Id, data(), ctx) == 0 then
			pressButton(N.Skins, skinsSplat)
			self:_passives(not passivesOpen)
			return
		end
		self:_skins(viewName ~= "Skins")
	end
	pressers.Favorite = function()
		if not sideShown.Favorite or N.Favorite == nil then
			return
		end
		local item = itemShown()
		if item == nil or item.Soon then
			return
		end
		local on = not favoriteOn(item.Id)
		favOverlay[item.Id] = { On = on, Until = m.T + 3 }
		tap(N.Favorite)
		refreshFavorite(false)
		if actions.Favorite ~= nil then
			safe(actions.Favorite, item.Id, on)
		end
	end
'''),
(r'''	wire(P.Passives, pressers.Passives, "UiClick", hoverNode(N.Passives))
''', r'''	wire(P.Passives, pressers.Passives, "UiClick", hoverNode(N.Passives))
	if P.Favorite ~= nil then
		wire(P.Favorite, pressers.Favorite, "UiClick", hoverNode(N.Favorite))
	end
'''),
(r'''		for _, pair in { { "Skins", P.Skins }, { "Passives", P.Passives }, { "Buy", P.Buy } } do
			if sideShown[pair[1]] then
				table.insert(sideButtons, pair[2])
			end
		end
''', r'''		-- (2026-11-08) the bottom row left to right: FAVORITE / PASSIVES, EDIT (the coin pill above it), then PREVIEW
		for _, pair in { { "Favorite", P.Favorite }, { "Passives", P.Passives }, { "Skins", P.Skins }, { "Buy", P.Buy } } do
			if sideShown[pair[1]] and pair[2] ~= nil then
				table.insert(sideButtons, pair[2])
			end
		end
'''),
(r'''		P.Test.NextSelectionLeft = selectedFrame
		P.Test.NextSelectionRight = sideButtons[1]
		P.Test.NextSelectionDown = P.Back
		P.Test.NextSelectionUp = selectedFrame
		for k, b in sideButtons do
			b.NextSelectionLeft = P.Test
			b.NextSelectionUp = sideButtons[k - 1]
			b.NextSelectionDown = sideButtons[k + 1] or P.Back
			b.NextSelectionRight = nil
		end
''', r'''		P.Test.NextSelectionLeft = sideButtons[#sideButtons] or selectedFrame
		P.Test.NextSelectionRight = nil
		P.Test.NextSelectionDown = P.Back
		P.Test.NextSelectionUp = selectedFrame
		for k, b in sideButtons do
			b.NextSelectionLeft = sideButtons[k - 1] or selectedFrame
			b.NextSelectionRight = sideButtons[k + 1] or P.Test
			b.NextSelectionUp = selectedFrame
			b.NextSelectionDown = P.Back
		end
'''),
(r'''		P.Back.NextSelectionRight = P.Test
''', r'''		P.Back.NextSelectionRight = sideButtons[1] or P.Test
'''),
(r'''			Passives = not sideShown.Passives,
			Passive1 = not passivesOpen,
''', r'''			Passives = not sideShown.Passives,
			Favorite = not sideShown.Favorite,
			Passive1 = not passivesOpen,
'''),
(r'''			Side = { Buy = sideShown.Buy, Skins = sideShown.Skins, Passives = sideShown.Passives },
''', r'''			Side = { Buy = sideShown.Buy, Skins = sideShown.Skins, Passives = sideShown.Passives, Favorite = sideShown.Favorite },
			FavoriteOn = favLit == true,
'''),
(r'''		followFocus()
		local force = m.T < forceUntil
''', r'''		-- (2026-11-08) a FAVORITE the server didn't confirm: the profile wins again
		for id, o in favOverlay do
			if o.Until <= m.T then
				favOverlay[id] = nil
				refreshFavorite(false)
			end
		end
		followFocus()
		local force = m.T < forceUntil
'''),
(r'''	function self.Select(_self: any, itemId: string, skinId: string?)
''', r'''	-- (2026-11-08) FiringRangeUI's EDIT comes back here on that gun's skins
	function self.ShowSkins(_self: any, itemId: string)
		self:Select(itemId)
		layoutSide(true)
		pressers.Skins()
	end

	function self.Select(_self: any, itemId: string, skinId: string?)
'''),
]
ok = True
out = {}
for name, edits in P.items():
    s = open(name, encoding='utf-8').read()
    for i, (a, b) in enumerate(edits):
        n = s.count(a)
        if n != 1:
            print('NOT UNIQUE/FOUND', name, i, n, repr(a[:70])); ok = False; continue
        s = s.replace(a, b)
    out[name] = s
if ok:
    for name, s in out.items():
        open(name, 'w', encoding='utf-8').write(s)
    json.dump(P, open('../patch1.json', 'w'))
    for name, s in out.items():
        h = 0
        b = s.encode('utf-8')
        for x in b: h = (h * 31 + x) % 4294967296
        print(name, len(b), h)
