local H = {
	{ [=[
	"Cancel" } (the stand-in's buttons), "Inspect" { Key }, "Reset" (fakes off).
	Nothing yields in require, Init or Start.
]=], [=[
	"Cancel" } (the stand-in's buttons), "Inspect" { Key }, "Reset" (fakes off).

	Shop v2 page (lead, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.6, §5; PLAN.md D30-D49; user: "Build it"). When
	the bound binder says Design = "Page" (LobbyController.Screens.ShopPage, the template Version "ShopPage") the view is
	ShopView.buildPage (sections Deals / Offers / GemPacks / CoinPacks, keys Deal1-3, Offer1-3, GemPack1-5, CoinPack1-5) and:
	  * Gem offers (D31, D36, D39, D40): OnBuy -> enough gems? binder:ConfirmGems(key, ShopView.confirmOf) :
	    binder:NotEnough(key, need); OnConfirm(key, true) -> RequestStorePurchase { Kind = "Offer", OfferId } -> StoreResult
	    -> Purchase(key, "Granted", { Gems = -n, Balance }) + binder:Toast(ShopView.toastOf) (OPEN / USE -> the Inventory);
	    a "NotEnough" answer -> NotEnough(key, Need). The gem counter holds its old total until the spend lands.
	  * Coin packs (D45): the Pack path; Granted { Coins = n } (E15) and a coin counter hold like the gems' (CoinsHold s).
	  * Gifts (D34, D37, D41): OnGift -> RequestGiftCheck { Kind, Id } (who here owns it) + binder:OpenGiftPicker(key,
	    { Rows = the players in this server + a username search's result, Owned from Notify "GiftCheck" }) -> OnGiftPick ->
	    RequestStorePurchase { Kind = "Gift", RecipientUserId, BundleId | DealId | PackId } -> Roblox's prompt for the gift
	    product (Studio: the stand-in) -> StoreResult Kind "Gift" -> binder:GiftSent(key, { Name }).
	  * "+" (D44): OnPlus("Coins") -> PointAt("CoinPacks"), "Gems" -> PointAt("GemPacks"); :OpenAtPacks(which?) too.
	  * D48 NEW: ShopView.seenDays(the profile's Seen) feeds buildPage.
	The 11-05 path (ShopFinal, the rollback) is unchanged: every page branch checks pageMode().
	DevBridge (page): "Confirm" { Key, Ok }, "Gift" { Key }, "GiftSearch" { Key, Text }, "GiftPick" { Key, UserId },
	"Point" { Section }, "ToastAction" { ActionKey }.
	Nothing yields in require, Init or Start.
]=] },
	{ [=[
	Motion: () -> any, -- ShopFinal.ShopMotion (nil without it)
}
]=], [=[
	Motion: () -> any, -- ShopFinal.ShopMotion (nil without it)
	-- Shop v2 page (2026-11-11)
	Config: (name: string) -> any, -- ReplicatedStorage.Shared.Config.<name> (ItemCatalog, CrateConfig, ConsumableConfig)
	CrateIcons: () -> any, -- InventoryController.InventoryModel.CrateIcons
	Others: () -> { { [string]: any } }, -- the other players in this server { UserId, Name, DisplayName }
	FindUser: (text: string) -> (number?, string?), -- a username search (YIELDS: called from env.Spawn)
	Spawn: (fn: () -> ()) -> (),
	GiftCheckReady: () -> boolean, -- RequestGiftCheck exists
	OpenInventory: () -> boolean, -- the toast's OPEN / USE
}
]=] },
	{ [=[
	GemsBefore: number,
}

type Point = { Deadline: number }

]=], [=[
	GemsBefore: number,
	-- Shop v2 page (2026-11-11)
	CoinsBefore: number?,
	Gift: boolean?, -- a gift purchase (StoreResult Kind "Gift")
	Request: { [string]: any }?, -- the payload sent instead of Target.Request (a gift's)
	Recipient: { UserId: number, Name: string }?,
}

type Point = { Deadline: number, Section: string? }

type GiftState = {
	Key: string,
	Target: any,
	Search: string?,
	Found: { { [string]: any } },
	Status: string?,
	Seq: number,
}

]=] },
	{ [=[
ShopController.PersistVisit = true -- (D18) the Shop visit goes to the profile's Seen ("Shop:<day>"); false = this session only

]=], [=[
ShopController.PersistVisit = true -- (D18) the Shop visit goes to the profile's Seen ("Shop:<day>"); false = this session only
-- Shop v2 page (2026-11-11)
ShopController.PageVersion = "ShopPage" -- the page template's Version attribute
ShopController.CoinsHold = 10 -- s a granted coin pack's coins show before the profile has them
ShopController.SpendTimeout = 12 -- s a gem purchase waits for the server's answer
ShopController.GiftSearchMin = 3 -- characters before a username search
ShopController.Gifts = true -- false: every gift button hidden (D34's switch)

]=] },
	{ [=[
local standIn: StandInHandle? = nil

]=], [=[
local standIn: StandInHandle? = nil
-- Shop v2 page (2026-11-11)
local coinsHold: { Base: number, Add: number, Until: number }? = nil
local confirm: { Key: string, Id: string }? = nil -- the BUY WITH GEMS confirm that is open
local gift: GiftState? = nil -- the gift picker that is open
local giftOwned: { [string]: { [string]: boolean } } = {} -- "Kind:Id" -> { ["<userId>"] = true } (Notify GiftCheck, D41)

]=] },
	{ [=[

local function shopGui(): ScreenGui?
]=], [=[

-- (Shop v2 page) ReplicatedStorage.Shared.Config.<name>, required once (nil when it can't be).
local configModules: { [string]: any } = {}
local function configModule(name: string): any
	local cached = configModules[name]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local ok, result = pcall(function(): any
		local module = ReplicatedStorage.Shared.Config:FindFirstChild(name)
		return if module ~= nil and module:IsA("ModuleScript") then require(module) else nil
	end)
	configModules[name] = if ok and result ~= nil then result else false
	return if ok then result else nil
end

local function shopGui(): ScreenGui?
]=] },
	{ [=[
		local gui = shopGui()
		return gui ~= nil and gui:GetAttribute("Version") == ShopController.FinalVersion
	end,
]=], [=[
		local gui = shopGui()
		local version = if gui ~= nil then gui:GetAttribute("Version") else nil
		return version == ShopController.FinalVersion or version == ShopController.PageVersion
	end,
]=] },
	{ [=[
	Motion = shopMotion,
}
]=], [=[
	Motion = shopMotion,
	-- Shop v2 page (2026-11-11)
	Config = function(name: string): any
		return configModule(name)
	end,
	CrateIcons = function(): any
		local ok, icons = pcall(function(): any
			local inventory = script.Parent:FindFirstChild("InventoryController")
			local model = if inventory ~= nil then inventory:FindFirstChild("InventoryModel") else nil
			return if model ~= nil and model:IsA("ModuleScript") then (require(model) :: any).CrateIcons else nil
		end)
		return if ok then icons else nil
	end,
	Others = function(): { { [string]: any } }
		local out = {}
		local me = Players.LocalPlayer
		for _, player in Players:GetPlayers() do
			if player ~= me and player.UserId ~= 0 then
				table.insert(out, { UserId = player.UserId, Name = player.Name, DisplayName = player.DisplayName })
			end
		end
		table.sort(out, function(a: any, b: any): boolean
			return string.lower(a.Name) < string.lower(b.Name)
		end)
		return out
	end,
	FindUser = function(text: string): (number?, string?)
		local ok, userId = pcall(function(): number
			return Players:GetUserIdFromNameAsync(text)
		end)
		if not ok or type(userId) ~= "number" or userId <= 0 then
			return nil, nil
		end
		local named, name = pcall(function(): string
			return Players:GetNameFromUserIdAsync(userId)
		end)
		return userId, if named and type(name) == "string" then name else text
	end,
	Spawn = function(fn: () -> ())
		task.spawn(fn)
	end,
	GiftCheckReady = function(): boolean
		return (Remotes :: any).RequestGiftCheck ~= nil
	end,
	OpenInventory = function(): boolean
		local ok, opened = pcall(function(): any
			local module = script.Parent:FindFirstChild("InventoryController")
			local controller = if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
			return if controller ~= nil and type(controller.Open) == "function" then controller:Open() else false
		end)
		return ok and opened ~= false
	end,
}
]=] },
	{ [=[
-- at once and the landing gems (E6 / E7) counted again (570 -> 1,070 -> 1,385 -> 1,070). The binder counts them in.
local function gemsShown(data: any, clock: number): number?
	local p = pending
	if p ~= nil and readGems(data) > p.GemsBefore then
		return p.GemsBefore
	end
]=], [=[
-- at once and the landing gems (E6 / E7) counted again (570 -> 1,070 -> 1,385 -> 1,070). The binder counts them in.
-- (Shop v2 page) the bound binder draws the two-screen page (ShopPage, Design "Page").
local function pageMode(): boolean
	local target = binder
	return target ~= nil and type(target) == "table" and target.Design == "Page"
end

local function gemsShown(data: any, clock: number): number?
	local p = pending
	if p ~= nil and (readGems(data) > p.GemsBefore or (pageMode() and readGems(data) ~= p.GemsBefore)) then
		return p.GemsBefore -- (page) a spend too: the counter counts down when the gems fly, not before
	end
]=] },
	{ [=[
	local total = hold.Base + hold.Add
	if readGems(data) >= total or clock > hold.Until then
		gemsHold = nil
		return nil
]=], [=[
	local total = hold.Base + hold.Add
	local gems = readGems(data)
	if (hold.Add >= 0 and gems >= total) or (hold.Add < 0 and gems <= total) or clock > hold.Until then
		gemsHold = nil
		return nil
	end
	return total
end

local function readCoins(data: any): number
	local value = if type(data) == "table" then data.Coins else nil
	return if type(value) == "number" and value == value then math.max(0, math.floor(value)) else 0
end

-- (Shop v2 page, E15) the coin counter: the 11-05 gem rule for coins (held while a coin pack is pending, then the
-- granted total until the profile has it, CoinsHold s at most).
local function coinsShown(data: any, clock: number): number?
	local p = pending
	local before = if p ~= nil then p.CoinsBefore else nil
	if before ~= nil and readCoins(data) ~= before then
		return before
	end
	local hold = coinsHold
	if hold == nil then
		return nil
	end
	local total = hold.Base + hold.Add
	if readCoins(data) >= total or clock > hold.Until then
		coinsHold = nil
		return nil
]=] },
	{ [=[
	}
	local built, keyed = ShopView.build(input)
	targets = keyed
]=], [=[
	}
	local page = pageMode()
	local built, keyed
	if page then
		local pageInput = input :: any
		pageInput.Items = env.Config("ItemCatalog")
		pageInput.Crates = env.Config("CrateConfig")
		pageInput.Consumables = env.Config("ConsumableConfig")
		pageInput.CrateIcons = env.CrateIcons()
		pageInput.SeenDays = ShopView.seenDays(if type(data) == "table" then data.Seen else nil)
		pageInput.CoinsShown = coinsShown(data, clock)
		pageInput.Gifts = ShopController.Gifts
		built, keyed = ShopView.buildPage(pageInput)
	else
		built, keyed = ShopView.build(input)
	end
	targets = keyed
]=] },
	{ [=[
	end
	local signature = ShopView.signature(built)
	if force or signature ~= lastSignature then
]=], [=[
	end
	local signature = if page then ShopView.pageSignature(built) else ShopView.signature(built)
	if force or signature ~= lastSignature then
]=] },
	{ [=[

local function resolve(p: Pending, phase: ShopView.Phase, info: { [string]: any })
	if pending ~= p then
		return
]=], [=[

-- (Shop v2 page, M15) a gift purchase ends: sent -> the binder's GiftSent (its own toast, E18); a refusal -> a notice;
-- a cancel says nothing. The price button never took part, so no Purchase phases.
local function resolveGift(p: Pending, phase: ShopView.Phase, info: { [string]: any })
	pending = nil
	closeStandIn()
	local recipient = p.Recipient
	lastResult = { Key = p.Key, Phase = phase, Reason = info.Reason, Studio = p.Studio, Gift = true }
	note("Gift" .. phase .. ":" .. p.Key .. (if info.Reason ~= nil then ":" .. tostring(info.Reason) else ""))
	if phase == "Granted" then
		call("GiftSent", p.Key, { Name = info.Name or (if recipient ~= nil then recipient.Name else "them") })
	elseif phase ~= "Cancelled" then
		local text = info.Text or ShopView.pageReasonText(info.Reason)
		if text ~= nil then
			notice(text, "Error")
		end
	end
	rebuild(false)
end

local function resolve(p: Pending, phase: ShopView.Phase, info: { [string]: any })
	if pending ~= p then
		return
	end
	if p.Gift then
		resolveGift(p, phase, info)
		return
]=] },
	{ [=[

-- A StoreResult that answers `p`.
local function finish(p: Pending, result: ShopView.Result)
	local phase = ShopView.phaseOf(result)
]=], [=[

-- (Shop v2 page) a StoreResult that answers `p`: gem offers, coin packs and gifts; everything else as 11-05.
local function finishPage(p: Pending, result: ShopView.Result): boolean
	local target = p.Target :: any
	local phase = ShopView.phaseOf(result)
	if p.Gift then
		resolve(p, phase, {
			Reason = result.Reason,
			Name = result.RecipientName or (if p.Recipient ~= nil then p.Recipient.Name else nil),
			Text = if phase == "Failed" then ShopView.pageReasonText(result.Reason) else nil,
		})
		return true
	end
	if target.Kind == "Offer" then
		if phase == "Granted" then
			local spent = math.floor(math.abs(result.Gems or target.Gems or 0))
			local balance = if result.Balance ~= nil then math.floor(result.Balance) else math.max(0, p.GemsBefore - spent)
			gemsHold = { Base = p.GemsBefore, Add = balance - p.GemsBefore, Until = env.Clock() + ShopController.GemsHold }
			resolve(p, "Granted", { Kind = "Offer", Currency = "Gems", Gems = -spent, Balance = balance, Granted = result.Granted })
			call("Toast", ShopView.toastOf(target, result)) -- the binder holds it until the gems have landed (M16)
		elseif result.Reason == "NotEnough" then
			-- (D40) the server's count wins: shake + "Need N more gems" + the page scrolls to GEM PACKS
			pending = nil
			lastResult = { Key = p.Key, Phase = "Failed", Reason = "NotEnough" }
			note("NotEnough:" .. p.Key)
			call("NotEnough", p.Key, math.max(1, math.floor(result.Need or (target.Gems or 0) - p.GemsBefore)))
			rebuild(false)
		else
			resolve(p, phase, { Kind = "Offer", Currency = "Gems", Reason = result.Reason, Text = ShopView.pageReasonText(result.Reason) })
		end
		return true
	end
	if target.Kind == "Pack" and target.Currency == "Coins" then
		if phase == "Granted" then
			local added = math.max(0, math.floor(result.Coins or target.Coins or 0))
			local before = p.CoinsBefore or 0
			local total = if result.CoinBalance ~= nil then math.floor(result.CoinBalance) else before + added
			if total > before then
				coinsHold = { Base = before, Add = total - before, Until = env.Clock() + ShopController.CoinsHold }
			end
			resolve(p, "Granted", { Kind = "Pack", Currency = "Coins", Coins = added, Simulated = result.Simulated })
		else
			resolve(p, phase, {
				Kind = "Pack",
				Currency = "Coins",
				Reason = result.Reason,
				Text = if phase == "Failed" then ShopView.pageReasonText(result.Reason) elseif phase == "Soon" then ShopView.reasonText("NoProduct") else nil,
			})
		end
		return true
	end
	return false
end

-- A StoreResult that answers `p`.
local function finish(p: Pending, result: ShopView.Result)
	if pageMode() and finishPage(p, result) then
		return
	end
	local phase = ShopView.phaseOf(result)
]=] },
	{ [=[
	lastSendAt = env.Clock()
	local ok, why = env.Fire("RequestStorePurchase", table.clone(p.Target.Request))
	note("Sent:" .. p.Key)
	if not ok then
]=], [=[
	lastSendAt = env.Clock()
	local ok, why = env.Fire("RequestStorePurchase", table.clone(p.Request or p.Target.Request))
	note("Sent:" .. p.Key .. (if p.Gift then ":Gift" else ""))
	if not ok then
]=] },
	{ [=[
	p.Phase = "StandIn"
	local handle = env.StandIn({
		Key = p.Key,
		Name = p.Target.Name,
		PriceText = p.Target.Price.Text,
]=], [=[
	p.Phase = "StandIn"
	local recipient = p.Recipient
	local handle = env.StandIn({
		Key = p.Key,
		Name = if p.Gift and recipient ~= nil then "GIFT: " .. p.Target.Name .. " to @" .. recipient.Name else p.Target.Name,
		PriceText = p.Target.Price.Text,
]=] },
	{ [=[

-- binder actions.OnBuy / DevBridge "Buy". Returns (sent or opened, why not).
]=], [=[

-- (Shop v2 page) the gems the counter shows now (the view's, else the profile's).
local function gemsNow(data: any): number
	local shown = if view ~= nil then (view :: any).Gems else nil
	return if type(shown) == "number" then shown else readGems(data)
end

local function coinsNow(data: any): number
	local shown = if view ~= nil then (view :: any).Coins else nil
	return if type(shown) == "number" then shown else readCoins(data)
end

-- (Shop v2 page, M16 / M17) a gem price pressed: our BUY WITH GEMS confirm (D36, odds for crates), or "Need N more gems"
-- and the page scrolls to GEM PACKS (D40). Nothing reaches the server until BUY (ShopController:Confirm).
local function buyWithGems(key: string, target: any): (boolean, string?)
	if pending ~= nil then
		call("Purchase", key, "Failed", { Kind = "Offer", Reason = "Busy", Text = ShopView.reasonText("Open") })
		note("Busy:" .. key)
		return false, "Busy"
	end
	if target.Price.State == "Soon" or target.Placeholder then
		note("Soon:" .. key)
		call("Purchase", key, "Soon", { Kind = "Offer", Text = ShopView.reasonText("NoProduct") })
		return false, "Soon"
	end
	local data = env.Data()
	if type(data) ~= "table" or data.Source == "None" then
		call("Purchase", key, "Failed", { Kind = "Offer", Reason = "NotLoaded", Text = ShopView.reasonText("NotLoaded") })
		return false, "NotLoaded"
	end
	local gems = gemsNow(data)
	local price = math.max(0, math.floor(target.Gems or 0))
	if gems < price then
		note("NotEnough:" .. key)
		confirm = nil
		call("NotEnough", key, price - gems)
		return false, "NotEnough"
	end
	confirm = { Key = key, Id = target.Id }
	note("Confirm:" .. key)
	call("ConfirmGems", key, ShopView.confirmOf(target, gems, env.Config("CrateConfig")))
	return true, nil
end

-- (Shop v2 page) the confirm's answer (binder actions.OnConfirm): BUY spends (RequestStorePurchase Kind "Offer"),
-- CANCEL lets the price go flat. Returns whether the request went out.
function ShopController:Confirm(key: string, ok: boolean): boolean
	local open = confirm
	if open == nil or open.Key ~= key then
		return false
	end
	confirm = nil
	local target = targets[key] :: any
	if target == nil or target.Id ~= open.Id then
		call("Purchase", key, "Cancelled", { Kind = "Offer", Reason = "Cancelled" })
		return false
	end
	if not ok then
		note("ConfirmCancel:" .. key)
		call("Purchase", key, "Cancelled", { Kind = "Offer", Reason = "Cancelled" })
		return false
	end
	if pending ~= nil then
		call("Purchase", key, "Failed", { Kind = "Offer", Reason = "Busy", Text = ShopView.reasonText("Open") })
		return false
	end
	local data = env.Data()
	local gems = gemsNow(data)
	local price = math.max(0, math.floor(target.Gems or 0))
	if gems < price then
		note("NotEnough:" .. key)
		call("NotEnough", key, price - gems)
		return false
	end
	local clock = env.Clock()
	if clock - lastSendAt < ShopController.Spacing then
		call("Purchase", key, "Failed", { Kind = "Offer", Reason = "Busy", Text = ShopView.reasonText("Busy") })
		note("Spacing:" .. key)
		return false
	end
	local p: Pending = {
		Key = key,
		Target = target,
		Studio = false,
		Phase = "Sent",
		StartedAt = clock,
		ShowAt = clock,
		Deadline = clock + ShopController.SpendTimeout,
		ProductId = 0,
		GemsBefore = gems,
		CoinsBefore = coinsNow(data),
	}
	pending = p
	note("Spend:" .. key)
	call("Purchase", key, "Prompt", { Kind = "Offer", Currency = "Gems" })
	rebuild(false) -- the price reads "Wait"
	send(p)
	return true
end

-- binder actions.OnBuy / DevBridge "Buy". Returns (sent or opened, why not).
]=] },
	{ [=[
		return false, "Unknown"
	end
]=], [=[
		return false, "Unknown"
	end
	if pageMode() and (target :: any).Kind == "Offer" then
		return buyWithGems(key, target)
	end
]=] },
	{ [=[
		GemsBefore = if view ~= nil then (view :: any).Gems else readGems(data),
	}
]=], [=[
		GemsBefore = if view ~= nil then (view :: any).Gems else readGems(data),
		CoinsBefore = if pageMode() and (target :: any).Currency == "Coins" then coinsNow(data) else nil,
	}
]=] },
	{ [=[
		rebuild(false)
	elseif payload.Kind == "StoreResult" then
]=], [=[
		rebuild(false)
	elseif payload.Kind == "GiftCheck" then
		-- (Shop v2 page, D41) who in this server owns the item: their picker rows read OWNED
		local kind = if type(data.Kind) == "string" then data.Kind else nil
		local id = if type(data.Id) == "string" then data.Id else nil
		if kind ~= nil and id ~= nil then
			local set: { [string]: boolean } = {}
			if type(data.Owned) == "table" then
				for userId, owns in data.Owned do
					if owns == true then
						set[tostring(userId)] = true
					elseif type(owns) == "number" or type(owns) == "string" then
						set[tostring(owns)] = true -- a list of user ids
					end
				end
			end
			giftOwned[kind .. ":" .. id] = set
			local open = gift
			if open ~= nil and open.Target.GiftKind == kind and open.Target.Id == id then
				call("UpdateGiftPicker", ShopController:GiftPicker())
			end
		end
	elseif payload.Kind == "StoreResult" then
]=] },
	{ [=[
		local p = pending
		if p ~= nil and (p.Phase == "Sent" or p.Phase == "Paid") and ShopView.matches(p.Target, result) then
			finish(p, result)
			return
		end
		if result.Ok and result.Action ~= "Gift" then
			-- bought elsewhere (the bundle card, the room's HUD) or after a timeout: owned at once, gems from the sync
]=], [=[
		local p = pending
		if p ~= nil and (p.Phase == "Sent" or p.Phase == "Paid") then
			local answers = if pageMode() then ShopView.matchesPage(p.Target, result, p.Gift == true) else ShopView.matches(p.Target, result)
			if answers then
				finish(p, result)
				return
			end
		end
		if result.Ok and result.Action ~= "Gift" and result.Kind ~= "Gift" and result.Kind ~= "Offer" then
			-- bought elsewhere (the bundle card, the room's HUD) or after a timeout: owned at once, gems from the sync
]=] },
	{ [=[
-- D11: the lobby's (and the Inventory's) "+": the Shop at CURRENCY PACKS. false = the live Shop isn't the Final design.
function ShopController:OpenAtPacks(): boolean
	if not ShopController:IsLive() then
]=], [=[
-- D11: the lobby's (and the Inventory's) "+": the Shop at CURRENCY PACKS. false = the live Shop isn't the Final design.
-- (Shop v2 page, D44) `which` = "Coins" points at COIN PACKS, anything else at GEM PACKS.
function ShopController:OpenAtPacks(which: string?): boolean
	if not ShopController:IsLive() then
]=] },
	{ [=[
	end
	pendingPoint = { Deadline = env.Clock() + ShopController.PointTimeout }
	ShopController:Step(0) -- at once when the Shop has been in view long enough
]=], [=[
	end
	pendingPoint = {
		Deadline = env.Clock() + ShopController.PointTimeout,
		Section = if which == "Coins" then "CoinPacks" else "GemPacks",
	}
	ShopController:Step(0) -- at once when the Shop has been in view long enough
]=] },
	{ [=[
	if binder ~= nil and shown and since ~= nil and clock - since >= ShopController.PointDelay then
		ShopController:PointAtPacks()
	end
]=], [=[
	if binder ~= nil and shown and since ~= nil and clock - since >= ShopController.PointDelay then
		if pageMode() then
			ShopController:PointAt(point.Section or "GemPacks")
		else
			ShopController:PointAtPacks()
		end
	end
]=] },
	{ [=[
------------------------------------------------------------------------------------------------
-- The screen
]=], [=[
------------------------------------------------------------------------------------------------
-- Shop v2 page: gifts (D34, D37, D41; M15), the "+" rows (D44) and the toast's button (D39)
------------------------------------------------------------------------------------------------

local function headshot(userId: number): string
	return string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId)
end

-- The open picker's rows: the players in this server (OWNED when the server said they own it), then a username
-- search's result (owned unknown: the server refuses it on send).
function ShopController:GiftPicker(): { [string]: any }
	local open = gift
	if open == nil then
		return { Rows = {}, Status = nil }
	end
	local owned = giftOwned[tostring(open.Target.GiftKind) .. ":" .. tostring(open.Target.Id)] or {}
	local rows = {}
	local listed: { [number]: boolean } = {}
	for _, other in env.Others() do
		local userId = other.UserId
		if type(userId) == "number" and not listed[userId] then
			listed[userId] = true
			table.insert(rows, {
				UserId = userId,
				Name = other.Name,
				DisplayName = other.DisplayName or other.Name,
				Headshot = headshot(userId),
				Owned = owned[tostring(userId)] == true,
			})
		end
	end
	for _, found in open.Found do
		local userId = found.UserId
		if type(userId) == "number" and not listed[userId] then
			listed[userId] = true
			table.insert(rows, {
				UserId = userId,
				Name = found.Name,
				DisplayName = found.DisplayName or found.Name,
				Headshot = headshot(userId),
				Owned = owned[tostring(userId)] == true,
				Searched = true,
			})
		end
	end
	local status = open.Status
	if status == nil and #rows == 0 then
		status = "Nobody else is here - search any username"
	end
	return { Rows = rows, Status = status, Key = open.Key, Name = open.Target.Name }
end

-- (binder actions.OnGift) the gift button: who here owns it (RequestGiftCheck), then our picker (D37).
function ShopController:Gift(key: string): boolean
	ensureView()
	local target = targets[key] :: any
	if not pageMode() or target == nil or target.GiftRequest == nil then
		return false
	end
	if pending ~= nil then
		notice(ShopView.reasonText("Open") :: string, "Error")
		return false
	end
	confirm = nil
	gift = { Key = key, Target = target, Search = nil, Found = {}, Status = nil, Seq = 0 }
	note("Gift:" .. key)
	if env.GiftCheckReady() then
		local ok, why = env.Fire("RequestGiftCheck", { Kind = target.GiftKind, Id = target.Id })
		if not ok then
			note("GiftCheck:" .. tostring(why))
		end
	end
	call("OpenGiftPicker", key, ShopController:GiftPicker())
	return true
end

-- (binder actions.OnGiftSearch) a username typed in the picker (the binder debounces; >= GiftSearchMin characters).
function ShopController:GiftSearch(key: string, text: string): boolean
	local open = gift
	if open == nil or open.Key ~= key then
		return false
	end
	local query = string.gsub(tostring(text or ""), "^%s*@?", "")
	query = string.gsub(query, "%s+$", "")
	open.Seq += 1
	local seq = open.Seq
	open.Search = query
	if #query < ShopController.GiftSearchMin then
		open.Found = {}
		open.Status = nil
		call("UpdateGiftPicker", ShopController:GiftPicker())
		return false
	end
	open.Status = "Searching..."
	call("UpdateGiftPicker", ShopController:GiftPicker())
	env.Spawn(function()
		local userId, name = env.FindUser(query)
		if gift ~= open or open.Seq ~= seq then
			return -- the picker closed or the text changed meanwhile
		end
		if userId == nil then
			open.Found = {}
			open.Status = "No player called " .. query
		elseif userId == env.UserId() then
			open.Found = {}
			open.Status = ShopView.pageReasonText("SelfGift")
		else
			open.Found = { { UserId = userId, Name = name or query, DisplayName = name or query } }
			open.Status = nil
		end
		note("GiftSearch:" .. query .. ":" .. tostring(userId))
		call("UpdateGiftPicker", ShopController:GiftPicker())
	end)
	return true
end

-- (binder actions.OnGiftPick) a player picked: the picker closes and the gift's purchase starts (Roblox's prompt for
-- the gift product; Studio test purchases: the stand-in prompt first).
function ShopController:GiftPick(key: string, userId: number): boolean
	local open = gift
	if open == nil or open.Key ~= key then
		return false
	end
	local picked: { [string]: any }? = nil
	for _, row in ShopController:GiftPicker().Rows do
		if row.UserId == userId then
			picked = row
			break
		end
	end
	if picked == nil or picked.Owned == true then
		return false -- (D41) an owner can't be picked
	end
	gift = nil
	call("CloseGiftPicker")
	if pending ~= nil then
		notice(ShopView.reasonText("Open") :: string, "Error")
		return false
	end
	local clock = env.Clock()
	if clock - lastSendAt < ShopController.Spacing then
		notice(ShopView.reasonText("Busy") :: string, "Error")
		return false
	end
	local target = open.Target
	local request = table.clone(target.GiftRequest)
	request.RecipientUserId = userId
	local data = env.Data()
	local studio = (target.GiftProductId or 0) == 0 and env.IsStudio()
	local p: Pending = {
		Key = key,
		Target = target,
		Studio = studio,
		Phase = if studio then "Delay" else "Sent",
		StartedAt = clock,
		ShowAt = clock + motionNumber("Select", "PromptDelay", ShopController.PromptDelay),
		Deadline = clock + motionNumber("Buy", "PromptTimeout", ShopController.PromptTimeout),
		ProductId = target.GiftProductId or 0,
		GemsBefore = gemsNow(data),
		CoinsBefore = nil,
		Gift = true,
		Request = request,
		Recipient = { UserId = userId, Name = tostring(picked.Name) },
	}
	pending = p
	note("GiftPick:" .. key .. ":" .. tostring(userId) .. (if studio then ":Studio" else ""))
	if not studio then
		send(p)
	end
	return true
end

-- (binder actions.OnGiftCancel) CANCEL / B / Esc on the picker.
function ShopController:GiftCancel(key: string): boolean
	local open = gift
	if open == nil or open.Key ~= key then
		return false
	end
	gift = nil
	note("GiftCancel:" .. key)
	return true
end

-- (binder actions.OnToastAction, D39) the toast's OPEN (a crate) / USE (a reroll): the Inventory, where both live.
function ShopController:ToastAction(actionKey: string): boolean
	local kind = string.match(tostring(actionKey), "^(%a+):")
	note("ToastAction:" .. tostring(actionKey))
	if kind == "OpenCrate" or kind == "UseItem" then
		return env.OpenInventory()
	end
	return false
end

-- (D44) M8 at a section: "GemPacks" (the gem "+"), "CoinPacks" (the coin "+"), "Deals", "Offers". The 11-05 binder only
-- knows PointAtPacks.
function ShopController:PointAt(section: string): boolean
	if binder == nil then
		return false
	end
	pendingPoint = nil
	note("Point:" .. tostring(section))
	if pageMode() then
		call("PointAt", section)
	else
		call("PointAtPacks")
	end
	return true
end

------------------------------------------------------------------------------------------------
-- The screen
]=] },
	{ [=[
	note("Hidden")
	local p = pending
]=], [=[
	note("Hidden")
	confirm = nil -- (page) the binder's pop-ups go with the Shop
	gift = nil
	local p = pending
]=] },
	{ [=[
		end,
		OnPlus = function(_which: string?)
			ShopController:PointAtPacks()
		end,
]=], [=[
		end,
		OnPlus = function(which: string?)
			if pageMode() then
				ShopController:PointAt(if which == "Coins" then "CoinPacks" else "GemPacks") -- D44
			else
				ShopController:PointAtPacks()
			end
		end,
]=] },
	{ [=[
			return ShopController:HandleBack()
		end,
	}
end
]=], [=[
			return ShopController:HandleBack()
		end,
		-- Shop v2 page (2026-11-11)
		OnGift = function(key: string)
			ShopController:Gift(key)
		end,
		OnConfirm = function(key: string, ok: boolean)
			ShopController:Confirm(key, ok == true)
		end,
		OnGiftSearch = function(key: string, text: string)
			ShopController:GiftSearch(key, text)
		end,
		OnGiftPick = function(key: string, userId: number)
			ShopController:GiftPick(key, userId)
		end,
		OnGiftCancel = function(key: string)
			ShopController:GiftCancel(key)
		end,
		OnToastAction = function(actionKey: string)
			ShopController:ToastAction(actionKey)
		end,
	} :: any
end
]=] },
	{ [=[
		elseif command == "OpenAtPacks" then
			return { Ok = ShopController:OpenAtPacks(), State = ShopController:Inspect() }
		elseif command == "Press" then
]=], [=[
		elseif command == "OpenAtPacks" then
			local which = if type(argument) == "table" then argument.Which else argument
			return { Ok = ShopController:OpenAtPacks(if type(which) == "string" then which else nil), State = ShopController:Inspect() }
		elseif command == "Confirm" then
			local args = if type(argument) == "table" then argument else {}
			return { Ok = ShopController:Confirm(tostring(args.Key), args.Ok ~= false), State = ShopController:Inspect() }
		elseif command == "Gift" then
			local key = if type(argument) == "table" then argument.Key else argument
			return { Ok = ShopController:Gift(tostring(key)), Picker = ShopController:GiftPicker() }
		elseif command == "GiftSearch" then
			local args = if type(argument) == "table" then argument else {}
			return { Ok = ShopController:GiftSearch(tostring(args.Key), tostring(args.Text or "")) }
		elseif command == "GiftPick" then
			local args = if type(argument) == "table" then argument else {}
			return { Ok = ShopController:GiftPick(tostring(args.Key), tonumber(args.UserId) or 0), State = ShopController:Inspect() }
		elseif command == "Point" then
			local section = if type(argument) == "table" then argument.Section else argument
			return { Ok = ShopController:PointAt(tostring(section)) }
		elseif command == "ToastAction" then
			local actionKey = if type(argument) == "table" then argument.ActionKey else argument
			return { Ok = ShopController:ToastAction(tostring(actionKey)) }
		elseif command == "Press" then
]=] },
	{ [=[
			gemsHold = nil
			rebuild(true)
]=], [=[
			gemsHold = nil
			coinsHold = nil
			confirm = nil
			gift = nil
			rebuild(true)
]=] },
	{ [=[
		GemsHold = gemsHold,
		LastError = lastError,
]=], [=[
		GemsHold = gemsHold,
		-- Shop v2 page (2026-11-11)
		Page = pageMode(),
		CoinsHold = coinsHold,
		Confirm = confirm,
		Gift = if gift ~= nil
			then { Key = (gift :: GiftState).Key, Search = (gift :: GiftState).Search, Status = (gift :: GiftState).Status, Rows = #ShopController:GiftPicker().Rows }
			else nil,
		GiftOwned = giftOwned,
		Policy = store.Policy,
		LastError = lastError,
]=] },
	{ [=[
	pendingPoint = nil
	table.clear(history)
]=], [=[
	pendingPoint = nil
	coinsHold = nil
	confirm = nil
	gift = nil
	table.clear(giftOwned)
	table.clear(configModules)
	table.clear(history)
]=] },
}
