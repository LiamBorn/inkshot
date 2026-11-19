--!strict
--[[
	WeaponsMinModel — the minimal Weapons screen's pure logic (Lobby Minimal build, lm-weapons, 2026-10-30;
	reference/lobby_minimal/screens/weapons/NOTES.md, every ★ pick W1-W21; record
	reference/lobby_minimal/build/weapons/CHANGES.md). No instances: specs test it on plain tables. It reuses
	LoadoutModel (the list, search, skins order, the card rows, the buy states, the messages) and WeaponsModel (owning,
	passives) unchanged and adds what the one-page minimal screen shows. There is no Equip anywhere (the user,
	2026-10-29): "in your loadout" is shown, never set.

	  WeaponsMinModel.Tabs / TabLabels             { "Primary", "Secondary", "Utility", "Ability" } / their labels
	  WeaponsMinModel.slotKeyOf(tab)               the LoadoutModel slot key ("Ability" -> "Ability1")
	  WeaponsMinModel.tabOf(id, ctx)               the tab index (1-4) an item lives in, nil for unknown items
	  WeaponsMinModel.list(tab, query, data, ctx, loadout) -> { Row }   the list: this tab's items (owned first, shop
	                                               order); with a query, every tab's matches (other tabs flagged Hit)
	  WeaponsMinModel.status(entry) -> "InLoadout" | "Owned" | "Locked" | "Soon"
	  WeaponsMinModel.count(tab, rows, query) -> string       "4 WEAPONS · 2 OWNED" / "2 ABILITIES · 2 COMING SOON" / "1 FOUND"
	  WeaponsMinModel.meta(id, data, ctx) -> { Rarity?, Parts = { string } }  "Epic · Sniper · 38 kills" (kills when owned)
	  WeaponsMinModel.stats(id, data, loadout, ctx) -> Stats   (W4) 6 rows: label, text, bar 0..1, the loadout gun's
	                                               tick 0..1, delta "▲ 13" / "▼ 67" / "=", and the caption naming it
	  WeaponsMinModel.wornSkin(id, data, loadout, ctx) -> skinId   (W3) per gun: data.SkinByGun[id], else the loadout
	                                               slot's skin when the gun sits in it, else Default
	  WeaponsMinModel.skins(id, data, loadout, ctx) -> { Skin }    LoadoutModel.skinList order, Worn = wornSkin
	  WeaponsMinModel.passives(id, data, ctx) -> { Passive }       3 rows (tier, name, text, detail, unlock progress)
	  WeaponsMinModel.actions(id, view, ctx, viewName, shownSkin?) -> Actions   (W6-W8) the state line + buttons:
	                                               owned -> Preview; locked -> Preview · Gem (soon) · Buy (price,
	                                               Confirm, Buying…, or the short look); abilities / soon: none
	  WeaponsMinModel.notice(text, kind) -> (text, kind)   the controller's texts in this screen's words
	                                               ("<Item> unlocked! …" -> "<Item> unlocked · pick it at match join")
	  WeaponsMinModel.toast(kind, info) -> (text, "Ok" | "Error")
	  WeaponsMinModel.layout(mode) -> boxes       (§3) every part's design box for "Desktop" (1920 x 1080 canvas,
	                                               content 1792 x 832) and "Phone" (1097 x 507, content 983 x 411)
]]

local LobbyController = script.Parent
local WeaponsModel = require(LobbyController.WeaponsModel) :: any
local LoadoutModel = require(LobbyController.LoadoutModel) :: any
-- (2026-11-13, audit Modular client_ui_lobby#46) the rules these texts tell, from their one owner
local SpecialConfig = require(game:GetService("ReplicatedStorage").Shared.Config.SpecialConfig) :: any
local PassiveConfig = require(game:GetService("ReplicatedStorage").Shared.Config.PassiveConfig) :: any

local WeaponsMinModel = {}

local DOT = "·"
WeaponsMinModel.Tabs = table.freeze({ "Primary", "Secondary", "Utility", "Ability" })
WeaponsMinModel.TabLabels = table.freeze({ "Primary", "Secondary", "Utility", "Abilities" })
WeaponsMinModel.DefaultSkin = LoadoutModel.DefaultSkin
WeaponsMinModel.ConfirmText = "Confirm"
WeaponsMinModel.Roman = table.freeze({ "I", "II", "III" })

-- (W4) the stat labels per card kind (LoadoutModel.RowLabels order, shorter words)
WeaponsMinModel.Labels = table.freeze({
	Gun = table.freeze({ "DPS", "Damage", "Headshot", "Fire rate", "Range", "Fire mode" }),
	Utility = table.freeze({ "Damage", "Blast radius", "Ink cost", "Throw speed", "Fuse", "Type" }),
	Ability = table.freeze({ "Effect", "Damage", "Area", "Lasts", "Lock after use", "Key" }),
	Soon = table.freeze({ "Effect", "Damage", "Area", "Lasts", "Lock after use", "Key" }),
} :: { [string]: { string } })
-- (W11) abilities lock 10 s after a use (SpecialConfig.Lock; today's card read the 5 s spawn lock); (2026-11-13, audit
-- Modular client_ui_lobby#46) read from SpecialConfig.Lock: UseSeconds, else Seconds (as SpecialService)
WeaponsMinModel.AbilityLock = tostring(if type(SpecialConfig.Lock.UseSeconds) == "number" then SpecialConfig.Lock.UseSeconds else SpecialConfig.Lock.Seconds) .. " s"

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

local function fmt(n: number): string
	return WeaponsModel.formatCoins(math.abs(n))
end

local function trim(s: any): string
	return if type(s) == "string" then (string.gsub(s, "^%s*(.-)%s*$", "%1")) else ""
end

-- "600 RPM" -> "600 rpm", "64 STUDS" -> "64 studs", "AUTO" -> "Auto", "LEAP + SLAM" -> "Leap + slam"
local function sentence(text: string): string
	if text == "" or text == LoadoutModel.None then
		return text
	end
	local lower = string.lower(text)
	if string.match(lower, "^%d") then
		return (string.gsub(lower, " x(%d)", " ×%1"))
	end
	return string.upper(string.sub(lower, 1, 1)) .. string.sub(lower, 2)
end

-- the number a card value shows ("16 x8" -> 128, "600 RPM" -> 600, "1,500" -> 1500); nil for words
local function valueNumber(text: any): number?
	if type(text) ~= "string" then
		return nil
	end
	local lead = string.match(text, "^%s*([%d,%.]+)")
	if lead == nil then
		return nil
	end
	local n = tonumber((string.gsub(lead, ",", "")))
	if n == nil then
		return nil
	end
	local times = tonumber(string.match(text, "[x×](%d+)") or "")
	return if times ~= nil then n * times else n
end
WeaponsMinModel.valueNumber = valueNumber

------------------------------------------------------------------------------------------------
-- Tabs, list, status
------------------------------------------------------------------------------------------------

function WeaponsMinModel.slotKeyOf(tab: number | string): string
	local key = if type(tab) == "number" then WeaponsMinModel.Tabs[tab] else tab
	return if key == "Ability" then "Ability1" else (key or "Primary")
end

function WeaponsMinModel.tabOf(id: string, ctx: any): number?
	local category = LoadoutModel.categoryOf(id, ctx)
	if category == nil and WeaponsModel.isSoon(id) then
		category = "Ability"
	end
	return if category ~= nil then table.find(WeaponsMinModel.Tabs, category) else nil
end

export type Row = {
	Id: string,
	Name: string,
	Rarity: string?,
	Class: string,
	Status: string,
	Price: number,
	Affordable: boolean,
	Hit: boolean, -- a search hit from another tab (its row names the tab)
	Tab: number,
	New: boolean,
}

function WeaponsMinModel.status(entry: any): string
	if entry.Soon then
		return "Soon"
	elseif entry.Equipped then
		return "InLoadout"
	elseif entry.Owned then
		return "Owned"
	end
	return "Locked"
end

local function className(id: string): string
	if WeaponsModel.isSoon(id) then
		return "Coming soon"
	end
	local c = WeaponsModel.Classes[id]
	if c == "Special" then
		return "Ability"
	end
	return if type(c) == "string" then sentence(c) else ""
end

-- the lobby's red "!" reasons inside the screen (W15): something new on this weapon (WeaponsModel.newKeys)
local function isNew(id: string, data: any, ctx: any): boolean
	local ok, keys = pcall(WeaponsModel.newKeys, id, data, ctx)
	return ok and type(keys) == "table" and #keys > 0
end

function WeaponsMinModel.list(tab: number, query: string?, data: any, ctx: any, loadout: any?): { Row }
	local entries = LoadoutModel.list(WeaponsMinModel.slotKeyOf(tab), query, data, ctx, loadout)
	local here = WeaponsMinModel.Tabs[tab]
	local rows: { Row } = {}
	local q = trim(query)
	for _, e in entries do
		if q ~= "" and e.Soon then
			continue
		end
		local t = table.find(WeaponsMinModel.Tabs, e.Category) or tab
		table.insert(rows, {
			Id = e.Id,
			Name = e.Name,
			Rarity = if e.Soon then nil else e.Tier,
			Class = className(e.Id),
			Status = WeaponsMinModel.status(e),
			Price = num(e.Price) or 0,
			Affordable = e.Affordable == true,
			Hit = q ~= "" and e.Category ~= here,
			Tab = t,
			New = not e.Soon and e.Owned and isNew(e.Id, data, ctx),
		})
	end
	return rows
end

function WeaponsMinModel.count(tab: number, rows: { Row }, query: string?): string
	if trim(query) ~= "" then
		return string.format("%d FOUND", #rows)
	end
	if WeaponsMinModel.Tabs[tab] == "Ability" then
		local soon = 0
		for _, r in rows do
			if r.Status == "Soon" then
				soon += 1
			end
		end
		return string.format("%d %s %s %d COMING SOON", #rows - soon, if #rows - soon == 1 then "ABILITY" else "ABILITIES", DOT, soon)
	end
	local owned = 0
	for _, r in rows do
		if r.Status == "InLoadout" or r.Status == "Owned" then
			owned += 1
		end
	end
	return string.format("%d %s %s %d OWNED", #rows, if #rows == 1 then "WEAPON" else "WEAPONS", DOT, owned)
end

function WeaponsMinModel.meta(id: string, data: any, ctx: any): { [string]: any }
	if WeaponsModel.isSoon(id) then
		return { Rarity = nil, Parts = { "Coming soon" } }
	end
	local parts = {}
	local rarity = LoadoutModel.tierOf(id, ctx)
	table.insert(parts, rarity)
	table.insert(parts, className(id))
	local kind = LoadoutModel.kindOf(id, ctx)
	if kind == "Ability" then
		table.insert(parts, "Owned from level 1")
	elseif WeaponsModel.owns(id, data, ctx) then
		table.insert(parts, fmt(WeaponsModel.kills(data, id)) .. " kills")
	end
	return { Rarity = rarity, Parts = parts }
end

------------------------------------------------------------------------------------------------
-- Stats (W4): bars + numbers against the gun in your loadout for that slot
------------------------------------------------------------------------------------------------

export type StatRow = { Label: string, Text: string, Bar: number?, Tick: number?, Delta: string?, Better: number? }
export type Stats = { Kind: string, Caption: string, CaptionDot: boolean, Base: string?, Rows: { StatRow } }

-- the arsenal's best per gun row (base numbers, no passives), cached per ctx
local maximaCache: { [any]: { number } } = setmetatable({}, { __mode = "k" }) :: any
local function maxima(ctx: any): { number }
	local cached = maximaCache[ctx]
	if cached ~= nil then
		return cached
	end
	local best = { 0, 0, 0, 0, 0, 0 }
	local empty = { Coins = 0, Owned = {}, Loadouts = {}, Selected = 1, Passives = {}, Seen = {} }
	for _, category in { "Primary", "Secondary", "Utility" } do
		local ok, ids = pcall(WeaponsModel.items, category, empty, ctx)
		if ok and type(ids) == "table" then
			for _, id in ids do
				if LoadoutModel.kindOf(id, ctx) == "Gun" then
					local okCard, card = pcall(LoadoutModel.card, id, nil, empty, {}, ctx)
					if okCard and type(card) == "table" then
						for i = 1, 5 do
							local n = valueNumber(card.Rows[i] and card.Rows[i].Value)
							if n ~= nil and n > best[i] then
								best[i] = n
							end
						end
					end
				end
			end
		end
	end
	if type(ctx) == "table" then
		maximaCache[ctx] = best
	end
	return best
end
WeaponsMinModel.maxima = maxima

local function loadoutItemOf(category: string?, loadout: any): string?
	if type(loadout) ~= "table" or category == nil then
		return nil
	end
	local v = if category == "Ability" then loadout.Special else loadout[category]
	return if type(v) == "string" then v else nil
end

function WeaponsMinModel.stats(id: string, data: any, loadout: any, ctx: any): Stats
	local kind = LoadoutModel.kindOf(id, ctx)
	local labels = WeaponsMinModel.Labels[kind] or WeaponsMinModel.Labels.Soon
	local card = LoadoutModel.card(id, nil, data, loadout, ctx)
	local rows: { StatRow } = {}
	local category = LoadoutModel.categoryOf(id, ctx)
	local theirs = loadoutItemOf(category, loadout)
	local base: string? = nil
	if kind == "Gun" and theirs ~= nil and theirs ~= id and LoadoutModel.kindOf(theirs, ctx) == "Gun" then
		base = theirs
	end
	local baseCard = if base ~= nil then LoadoutModel.card(base, nil, data, loadout, ctx) else nil
	local best = if kind == "Gun" then maxima(ctx) else nil
	for i = 1, 6 do
		local r = card.Rows[i] or { Value = LoadoutModel.None }
		local text = sentence(tostring(r.Value or LoadoutModel.None))
		if kind == "Ability" and i == 5 and text ~= LoadoutModel.None then
			text = WeaponsMinModel.AbilityLock
		end
		local row: StatRow = { Label = labels[i] or "", Text = text }
		if best ~= nil and i <= 5 then
			local n = valueNumber(r.Value)
			local m = best[i]
			if n ~= nil and m > 0 then
				row.Bar = math.clamp(n / m, 0, 1)
				if baseCard ~= nil then
					local b = valueNumber(baseCard.Rows[i] and baseCard.Rows[i].Value)
					if b ~= nil then
						row.Tick = math.clamp(b / m, 0, 1)
						local d = math.round(n - b)
						row.Better = if d > 0 then 1 elseif d < 0 then -1 else 0
						row.Delta = if d == 0 then "=" else (if d > 0 then "▲ " else "▼ ") .. fmt(d)
					end
				end
			end
		end
		rows[i] = row
	end
	local caption = ""
	local dot = true
	local theirName = if theirs ~= nil then LoadoutModel.name(theirs, ctx) else nil
	if WeaponsModel.isSoon(id) then
		caption, dot = "", false
	elseif kind == "Ability" then
		caption = if theirName ~= nil then "In your loadout: " .. theirName else ""
	elseif theirs == id then
		caption = "This is the one in your loadout"
	elseif base ~= nil and theirName ~= nil then
		caption = "Compared with your " .. theirName .. " (in your loadout)"
	elseif theirName ~= nil then
		caption = "Your " .. theirName .. " is a different kind " .. DOT .. " nothing to compare"
	else
		dot = false
	end
	return { Kind = kind, Caption = caption, CaptionDot = dot and caption ~= "", Base = base, Rows = rows }
end

------------------------------------------------------------------------------------------------
-- Skins (W3: worn per gun) and passives (W12)
------------------------------------------------------------------------------------------------

local function ownsSkin(data: any, id: string, skinId: string): boolean
	if skinId == WeaponsMinModel.DefaultSkin then
		return true
	end
	local owned = type(data.Owned) == "table" and data.Owned[id] or nil
	return type(owned) == "table" and owned[skinId] == true
end

function WeaponsMinModel.wornSkin(id: string, data: any, loadout: any, ctx: any): string
	local byGun = type(data.SkinByGun) == "table" and data.SkinByGun[id] or nil
	if type(byGun) == "string" and ownsSkin(data, id, byGun) then
		return byGun
	end
	local slot = WeaponsModel.slotOf(id, ctx)
	if slot ~= nil and type(loadout) == "table" and loadout[slot] == id and type(loadout.Skins) == "table" then
		local s = loadout.Skins[slot]
		if type(s) == "string" and ownsSkin(data, id, s) then
			return s
		end
	end
	return WeaponsMinModel.DefaultSkin
end

export type Skin = { SkinId: string, Name: string, Rarity: string, Owned: boolean, Worn: boolean, Source: any, New: boolean }

function WeaponsMinModel.skins(id: string, data: any, loadout: any, ctx: any): { Skin }
	if LoadoutModel.kindOf(id, ctx) ~= "Gun" and LoadoutModel.kindOf(id, ctx) ~= "Utility" then
		return {}
	end
	local worn = WeaponsMinModel.wornSkin(id, data, loadout, ctx)
	local out: { Skin } = {}
	local ok, list = pcall(LoadoutModel.skinList, id, "", data, loadout, ctx)
	if not ok or type(list) ~= "table" then
		return out
	end
	if #list == 1 and list[1].SkinId == WeaponsMinModel.DefaultSkin then
		return out -- only the default look: "No skins for the … yet"
	end
	for _, s in list do
		table.insert(out, {
			SkinId = s.SkinId,
			Name = s.Name,
			Rarity = s.Tier or "Common",
			Owned = s.Owned == true,
			Worn = s.SkinId == worn,
			Source = s.Source,
			New = s.New == true,
		})
	end
	return out
end

export type Passive = { Id: string, Tier: number, Roman: string, Name: string, Text: string, Detail: string, Unlocked: boolean,
	On: boolean, Have: number, Need: number, New: boolean }

function WeaponsMinModel.passives(id: string, data: any, ctx: any): { Passive }
	local out: { Passive } = {}
	local ok, tiles = pcall(WeaponsModel.passives, id, data, ctx)
	if not ok or type(tiles) ~= "table" then
		return out
	end
	for _, tile in tiles do
		local p = tile.Passive or {}
		table.insert(out, {
			Id = tostring(p.Id or ""),
			Tier = tile.Tier,
			Roman = WeaponsMinModel.Roman[tile.Tier] or tostring(tile.Tier),
			Name = tostring(p.Name or ""),
			Text = tostring(p.Text or ""),
			Detail = (string.gsub(tostring(p.Detail or ""), " %-> ", " → ")),
			Unlocked = tile.Unlocked == true,
			On = tile.Equipped == true,
			Have = num(tile.Have) or 0,
			Need = num(tile.Need) or 0,
			New = tile.New == true,
		})
	end
	return out
end

function WeaponsMinModel.passiveCount(id: string, data: any): number
	return #WeaponsModel.equippedPassives(id, data)
end

------------------------------------------------------------------------------------------------
-- The action row (W6-W8, W11): the state line and the buttons, no Equip
------------------------------------------------------------------------------------------------

export type Button = { Role: string, Kind: string, Text: string, Coin: boolean, Price: number?, Busy: boolean?, Need: number?,
	Armed: boolean? }
export type Actions = { Line: string, Danger: boolean, Buttons: { Button } }

local function sourceLine(name: string, source: any): string
	local kind = if type(source) == "table" then source.Kind else nil
	local from = if type(source) == "table" and type(source.Name) == "string" then source.Name else ""
	if kind == "Crate" then
		return name .. " " .. DOT .. " drops from the " .. from
	elseif kind == "Bundle" then
		return name .. " " .. DOT .. " comes with the " .. from .. (if string.find(string.lower(from), "bundle", 1, true) then "" else " bundle")
	end
	return name .. " " .. DOT .. " not owned"
end

function WeaponsMinModel.actions(id: string, view: any, ctx: any, viewName: string?, shownSkin: string?, phone: boolean?): Actions
	local data = view.Data
	local loadout = view.Loadout
	local kind = LoadoutModel.kindOf(id, ctx)
	local name = LoadoutModel.name(id, ctx)
	if WeaponsModel.isSoon(id) then
		return { Line = "More abilities are on the way", Danger = false, Buttons = {} }
	end
	local owned = WeaponsModel.owns(id, data, ctx)
	local inLoadout = owned and WeaponsModel.equipped(id, loadout, ctx)
	local out: Actions = { Line = "", Danger = false, Buttons = {} }
	if kind == "Ability" then
		out.Line = if inLoadout then "In your loadout " .. DOT .. " change it when you join a match" else "Owned " .. DOT .. " pick it when you join a match"
		if phone then
			out.Line = if inLoadout then "In your loadout" else "Owned"
		end
		return out
	end
	local preview: Button = { Role = "Preview", Kind = "Secondary", Text = "Preview", Coin = false }
	if owned then
		out.Line = if inLoadout then "In your loadout " .. DOT .. " change it when you join a match" else "Owned " .. DOT .. " pick it when you join a match"
		if phone then
			out.Line = if inLoadout then "In your loadout" else "Owned"
		end
		table.insert(out.Buttons, preview)
	else
		local buy: Button = { Role = "Buy", Kind = "Primary", Text = "Buy", Coin = true, Price = WeaponsModel.price(id, ctx) }
		local ok, list = pcall(LoadoutModel.buttons, id, nil, view, ctx)
		local model = nil
		if ok and type(list) == "table" then
			for _, b in list do
				if b.Role == "Buy" then
					model = b
				end
			end
		end
		out.Line = if phone then "" else "Buy it once, keep it for good"
		if model ~= nil and model.Kind == "Pending" then
			buy.Kind, buy.Text, buy.Coin, buy.Busy = "Disabled", "Buying…", false, true
			out.Line = "Buying…"
		elseif model ~= nil and model.Kind == "Soon" then
			buy.Kind, buy.Text, buy.Coin = "Disabled", "Soon", false
			out.Line = "Not for sale yet"
		elseif model ~= nil and model.Armed and (num(model.Need) or 0) <= 0 then
			buy.Text, buy.Armed = WeaponsMinModel.ConfirmText, true
			out.Line = "Press again to buy"
		else
			local need = if model ~= nil then num(model.Need) or 0 else math.max(0, (buy.Price or 0) - (num(data.Coins) or 0))
			buy.Need = need
			if need > 0 then
				buy.Kind = "Secondary"
				out.Line = if phone then "Need " .. fmt(need) .. " more" else "You need " .. fmt(need) .. " more coins"
				out.Danger = true
			end
		end
		table.insert(out.Buttons, preview)
		table.insert(out.Buttons, { Role = "Gem", Kind = "Disabled", Text = "Soon", Coin = false })
		table.insert(out.Buttons, buy)
	end
	if viewName == "Skins" and kind == "Gun" then
		out.Danger = false
		local list = WeaponsMinModel.skins(id, data, loadout, ctx)
		local shown: Skin? = nil
		for _, s in list do
			if s.SkinId == shownSkin then
				shown = s
			end
		end
		if shown ~= nil and not shown.Owned then
			out.Line = sourceLine(shown.Name, shown.Source)
		elseif #list > 0 and owned then
			local worn = WeaponsMinModel.wornSkin(id, data, loadout, ctx)
			local wornName = "Default"
			for _, s in list do
				if s.SkinId == worn then
					wornName = s.Name
				end
			end
			out.Line = "Wearing " .. wornName .. (if phone then "" else " " .. DOT .. " press a skin you own to wear it")
		elseif #list > 0 then
			out.Line = "Buy the " .. name .. " to wear its skins"
		end
	elseif viewName == "Passives" then
		out.Danger = false
		-- (2026-11-13, audit Modular client_ui_lobby#46) how many can be on: PassiveConfig.Slots
		out.Line = if owned then string.format("%d of %d on %s they unlock with kills", WeaponsMinModel.passiveCount(id, data), PassiveConfig.Slots, DOT)
			else "Buy the " .. name .. " to unlock its passives"
		if phone and owned then
			out.Line = string.format("%d of %d on", WeaponsMinModel.passiveCount(id, data), PassiveConfig.Slots)
		end
	end
	return out
end

------------------------------------------------------------------------------------------------
-- Messages
------------------------------------------------------------------------------------------------

-- the controller's Notice texts, reworded where this screen says it differently (no Equip here)
function WeaponsMinModel.notice(text: string, kind: string?): (string, string)
	local name = string.match(text, "^(.-) unlocked!")
	if name ~= nil and name ~= "" then
		return name .. " unlocked " .. DOT .. " pick it at match join", "Ok"
	end
	return text, if kind == "Error" then "Error" else "Ok"
end

--[[
	kind -> info:
	  "Worn"      { SkinName, Name }   "Rice Paper on the Ink AK" / "Default look on the Ink AK"
	  "Source"    { Source }           LoadoutModel's "Drops from the Koi Crate" / "Comes with the … (Shop)"
	  "BuyFirst"  { Name }             "Buy the Ink Sniper first to wear its skins"                 Error
	  "Poor"      { Need }             "Not enough coins · you need 400 more"                       Error
	  "Gems"                           "Gems - coming soon"
	  "Soon"                           "More abilities are on the way"
	  "PassiveOn" / "PassiveOff" { Name, Detail }   "Quick Mag on · Reload 1.6 s → 1.36 s" / "Quick Mag off"
	  "PassiveLocked" { Name, Need }   "Steady Grip unlocks at 50 kills with this gun"
	  "PassiveFull"                    "Two passives at a time: turn one off first"                  Error
	  "PickFirst" { Name }             (W3 B) "Pick the Ink Sniper when you join a match to wear its skins"
	  "NoSkins"   { Name }             "No skins for the Ink Grenade yet"
]]
function WeaponsMinModel.toast(kind: string, info: any?): (string, string)
	local i: any = if type(info) == "table" then info else {}
	if kind == "Worn" then
		if i.SkinId == WeaponsMinModel.DefaultSkin or i.SkinName == nil or i.SkinName == "Default" then
			return "Default look on the " .. tostring(i.Name or "gun"), "Ok"
		end
		return tostring(i.SkinName) .. " on the " .. tostring(i.Name or "gun"), "Ok"
	elseif kind == "Source" then
		local text = LoadoutModel.toast("Source", { Source = i.Source })
		return text, "Ok"
	elseif kind == "BuyFirst" then
		return "Buy the " .. tostring(i.Name or "gun") .. " first to wear its skins", "Error"
	elseif kind == "Poor" then
		local text = LoadoutModel.toast("Poor", { Need = i.Need })
		return text, "Error"
	elseif kind == "Gems" then
		return "Gems - coming soon", "Ok"
	elseif kind == "Soon" then
		return "More abilities are on the way", "Ok"
	elseif kind == "PassiveOn" then
		return tostring(i.Name or "Passive") .. " on " .. DOT .. " " .. tostring(i.Detail or ""), "Ok"
	elseif kind == "PassiveOff" then
		return tostring(i.Name or "Passive") .. " off", "Ok"
	elseif kind == "PassiveLocked" then
		return string.format("%s unlocks at %d kills with this gun", tostring(i.Name or "It"), num(i.Need) or 0), "Ok"
	elseif kind == "PassiveFull" then
		return "Two passives at a time: turn one off first", "Error"
	elseif kind == "PickFirst" then
		return "Pick the " .. tostring(i.Name or "gun") .. " when you join a match to wear its skins", "Ok"
	elseif kind == "NoSkins" then
		return "No skins for the " .. tostring(i.Name or "gun") .. " yet", "Ok"
	end
	return (if type(i.Text) == "string" then i.Text else ""), "Ok"
end

------------------------------------------------------------------------------------------------
-- Layout (§3): design boxes per mode, relative to the shell's Content (x, y, w, h)
------------------------------------------------------------------------------------------------

local DESKTOP = table.freeze({
	Content = { 1792, 832 },
	List = { 0, 0, 560, 832 },
	Search = { 24, 24, 512, 48 },
	Count = { 24, 88, 512, 18 },
	Rows = { 16, 120, 528, 640 }, -- the rows' scroll window inside the list
	Row = { W = 528, H = 104, Step = 112, Pic = { 16, 16, 144, 72 }, Name = { 176, 18, 250, 30 }, Meta = { 176, 54, 250, 22 },
		Status = { 300, 0, 212, 104 }, StatusBelow = false },
	Note = { 24, 776, 512, 40 },
	Empty = { 24, 160, 512, 120 },
	Details = { 584, 0, 1208, 832 },
	Name = { 40, 26, 800, 40 },
	Meta = { 40, 68, 800, 22 },
	Chip = { 40, 34 }, -- right-aligned: (right inset, y)
	Stage = { 40, 108, 1128, 324 },
	Spin = { 1168 - 160, 108 + 324 - 22, 160, 22 },
	ViewTabs = { 40, 444, 168 },
	Line = { 40, 492, 1128, 1 },
	View = { 40, 512, 1128, 216 },
	Stat = { Cols = 2, Gap = 40, Y0 = 36, Step = 60, H = 52, Bar = 30, BarH = 6, Delta = true, Caption = true, LabelSize = 13 },
	Skin = { Cols = 7, W = 152, H = 100, Gx = 10, Gy = 16, PicH = 62, Name = true },
	Passive = { H = 64, Step = 76, Tier = 40, Text = true },
	Action = { 40, 744, 1128, 56 },
	LineW = 560,
	Phone = false,
})

local PHONE = table.freeze({
	Content = { 983, 411 },
	List = { 0, 0, 316, 411 },
	Search = nil,
	Count = nil,
	Rows = { 8, 8, 300, 395 },
	Row = { W = 300, H = 72, Step = 80, Pic = { 10, 16, 80, 40 }, Name = { 100, 10, 190, 26 }, Meta = nil,
		Status = { 100, 38, 190, 26 }, StatusBelow = true },
	Note = nil,
	Empty = { 8, 40, 300, 120 },
	Details = { 332, 0, 651, 411 },
	Name = { 20, 10, 600, 30 },
	Meta = nil,
	Chip = nil,
	Stage = { 20, 46, 611, 116 },
	Spin = nil,
	ViewTabs = { 20, 166, 132 },
	Line = { 20, 206, 611, 1 },
	View = { 20, 216, 611, 128 },
	Stat = { Cols = 2, Gap = 25, Y0 = 4, Step = 40, H = 36, Bar = 28, BarH = 4, Delta = false, Caption = false, LabelSize = 18 },
	Skin = { Cols = 5, W = 113, H = 58, Gx = 11, Gy = 10, PicH = 40, Name = false },
	Passive = { H = 58, Step = 64, Tier = 34, Text = false },
	Action = { 20, 352, 611, 52 },
	LineW = 250,
	Phone = true,
})

function WeaponsMinModel.layout(mode: string?): any
	return if mode == "Phone" then PHONE else DESKTOP
end

return table.freeze(WeaponsMinModel)
