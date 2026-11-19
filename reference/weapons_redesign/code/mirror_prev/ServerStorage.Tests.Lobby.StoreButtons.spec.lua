--!strict
-- Lobby/StoreButtons (weapon showroom, 2026-10-08; stream C): the shared Robux buy / gift buttons' state machine
-- (PLAN §9: Idle -> Waiting -> Owned, cancel / fail back to Idle, a 60 s timeout, catalogs never interrupting an open
-- prompt, Unavailable without a store), their texts, and the gift picker (§10) on a detached panel with injected
-- players and username lookups.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Lobby = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local Common = require(Lobby.Common)
local GiftPicker = require(Lobby.GiftPicker)
local StoreButtons = require(Lobby.StoreButtons)

local SALE: StoreButtons.StoreEntry = { PriceRobux = 160, OnSale = true, Owned = false, Purchasable = true }

return function(t: TestKit.Context)
	t.describe("state machine (pure)", function()
		local step = StoreButtons.step

		t.it("Idle -> press -> Waiting (request) -> bought -> Owned (success)", function()
			local state, effect = step("Idle", { Kind = "Press" })
			t.expect(state).toBe("Waiting")
			t.expect(effect).toBe("Request")
			state, effect = step(state, { Kind = "Press" })
			t.expect(state).toBe("Waiting")
			t.expect(effect).toBe("Blocked") -- presses are ignored while the prompt is open
			state, effect = step(state, { Kind = "Result", Ok = true })
			t.expect(state).toBe("Owned")
			t.expect(effect).toBe("Success")
			state, effect = step(state, { Kind = "Press" })
			t.expect(state).toBe("Owned")
			t.expect(effect).toBe("Owned")
		end)

		t.it("cancel / fail / timeout go back to Idle; AlreadyOwned ends Owned", function()
			t.expect({ step("Waiting", { Kind = "Result", Ok = false, Reason = "Cancelled" }) }).toEqual({ "Idle", "Cancel" })
			t.expect({ step("Waiting", { Kind = "Result", Ok = false, Reason = "Failed" }) }).toEqual({ "Idle", "Fail" })
			t.expect({ step("Waiting", { Kind = "Result", Ok = false }) }).toEqual({ "Idle", "Fail" })
			t.expect({ step("Waiting", { Kind = "Result", Ok = false, Reason = "AlreadyOwned" }) }).toEqual({ "Owned", "Fail" })
			-- no product yet (ids still 0): "soon", not an error
			t.expect({ step("Waiting", { Kind = "Result", Ok = false, Reason = "NoProduct" }) }).toEqual({ "Unavailable", "Soon" })
			t.expect({ step("Waiting", { Kind = "Timeout", Entry = SALE, Ready = true }) }).toEqual({ "Idle", "Cancel" })
			-- the grant's catalog came but its result didn't: owned, quietly
			local owned = table.clone(SALE)
			owned.Owned = true
			t.expect({ step("Waiting", { Kind = "Timeout", Entry = owned, Ready = true }) }).toEqual({ "Owned" })
		end)

		t.it("a catalog sets the rest state but never interrupts an open prompt; a result elsewhere just owns", function()
			t.expect({ step("Unavailable", { Kind = "Sync", Entry = SALE, Ready = true }) }).toEqual({ "Idle" })
			t.expect({ step("Idle", { Kind = "Sync", Entry = SALE, Ready = false }) }).toEqual({ "Unavailable" })
			t.expect({ step("Waiting", { Kind = "Sync", Entry = SALE, Ready = true }) }).toEqual({ "Waiting" })
			t.expect({ step("Idle", { Kind = "Result", Ok = true }) }).toEqual({ "Owned" })
			t.expect({ step("Idle", { Kind = "Result", Ok = false }) }).toEqual({ "Idle" })
			t.expect({ step("Unavailable", { Kind = "Press" }) }).toEqual({ "Unavailable", "Unavailable" })
		end)

		t.it("rests: owned first; no store, no product, not on sale or no price: unavailable", function()
			local rest = StoreButtons.restState
			t.expect(rest(SALE, true)).toBe("Idle")
			t.expect(rest(SALE, false)).toBe("Unavailable")
			t.expect(rest(nil, true)).toBe("Unavailable")
			t.expect(rest({ Owned = true }, false)).toBe("Owned")
			t.expect(rest({ PriceRobux = 160, OnSale = false, Owned = false, Purchasable = true }, true)).toBe("Unavailable")
			t.expect(rest({ PriceRobux = 160, OnSale = true, Owned = false, Purchasable = false }, true)).toBe("Unavailable")
			t.expect(rest({ OnSale = true, Owned = false, Purchasable = true }, true)).toBe("Unavailable")
		end)

		t.it("texts: prices with separators, reasons (none for a closed prompt)", function()
			t.expect(StoreButtons.priceText(SALE)).toBe("160")
			t.expect(StoreButtons.priceText({ PriceRobux = 1200 })).toBe("1,200")
			t.expect(StoreButtons.priceText({ PriceRobux = 1234567 })).toBe("1,234,567")
			t.expect(StoreButtons.priceText(nil)).toBe("—")
			t.expect(StoreButtons.reasonText("Cancelled")).toBeNil()
			t.expect(StoreButtons.reasonText(nil)).toBe(StoreButtons.Reasons.Failed)
			t.expect(StoreButtons.reasonText("NotOnSale")).toBe(StoreButtons.Reasons.NotOnSale)
			t.expect(StoreButtons.reasonText("Whatever")).toBe(StoreButtons.Reasons.Failed)
			-- a kept gift was paid: never "you weren't charged"
			t.expect(string.find(StoreButtons.reasonText("GiftKept") :: string, "charged", 1, true)).toBeNil()
		end)
	end)

	t.describe("buttons (detached)", function()
		local function makeButton(name: string): ImageButton
			local button = Instance.new("ImageButton")
			button.Name = name
			local content = Instance.new("Frame")
			content.Name = "Content"
			content.Size = UDim2.fromScale(0.4, 0.6)
			content.Parent = button
			local price = Instance.new("Frame")
			price.Name = "Price"
			price.Size = UDim2.fromScale(0.6, 1)
			price.Parent = content
			for _, part in { "Shadow", "Text" } do
				local label = Instance.new("TextLabel")
				label.Name = part
				label.Text = "160"
				label.Parent = price
			end
			local robux = Instance.new("Frame")
			robux.Name = "Robux"
			robux.Size = UDim2.fromScale(0.3, 0.7)
			robux.Parent = content
			return button
		end

		t.it("waits after a press, times out after 60 s, and stays waiting through catalogs", function()
			local root = Instance.new("Frame")
			local price = makeButton("PriceBtn")
			price.Parent = root
			local sent = 0
			local handle = StoreButtons.new(price, nil, {
				OnBuy = function(): boolean
					sent += 1
					return true
				end,
				OnGift = function() end,
			})
			handle:Sync(SALE, true)
			t.expect(handle:Inspect().Price).toBe("160")
			UiFx.Activate(price)
			t.expect(sent).toBe(1)
			t.expect(handle:GetState()).toBe("Waiting")
			handle:Step(30)
			handle:Sync(SALE, true)
			t.expect(handle:GetState()).toBe("Waiting")
			handle:Step(31)
			t.expect(handle:GetState()).toBe("Idle")
			t.expect(handle:Inspect().Price).toBe("160")
			-- a request that wasn't sent (no store, too soon) goes straight back
			local refused = StoreButtons.new(makeButton("Other"), nil, {
				OnBuy = function(): boolean
					return false
				end,
				OnGift = function() end,
			})
			refused:Sync(SALE, true)
			UiFx.Activate(refused.Price :: Instance)
			t.expect(refused:GetState()).toBe("Idle")
			handle:Destroy()
			refused:Destroy()
			root:Destroy()
		end)
	end)

	t.describe("gift picker (detached)", function()
		local function host(): Frame
			local gui = Instance.new("ScreenGui")
			gui.Enabled = false -- detached: no gamepad selection is ever made
			local screen = Instance.new("Frame")
			screen.Name = "Screen"
			screen.Size = UDim2.fromScale(1, 1)
			screen.Parent = gui
			return screen
		end

		t.it("lists the server's players, finds others by name, sends to the selected one", function()
			local screen = host()
			local sent: { string } = {}
			local picker = GiftPicker.new({
				Send = function(userId: number, name: string): boolean
					table.insert(sent, tostring(userId) .. " " .. name)
					return true
				end,
				LocalUserId = 1,
				ListPlayers = function(): { GiftPicker.Row }
					return {
						{ UserId = 22, Name = "ink_pal", DisplayName = "Pal", Tag = "IN SERVER" },
						{ UserId = 33, Name = "squidkid", DisplayName = "Squid", Tag = "IN SERVER" },
					}
				end,
				LookUp = function(name: string): (number?, string?)
					if string.lower(name) == "farfriend" then
						return 44, "FarFriend"
					elseif string.lower(name) == "me" then
						return 1, "Me"
					end
					return nil, nil
				end,
			})
			picker:Open(screen, { Id = "TestBundle", DisplayName = "Test Bundle" })
			local info = picker:Inspect()
			t.expect(info.Open).toBe(true)
			t.expect(info.Rows).toEqual({ "ink_pal", "squidkid" })
			t.expect(info.Send).toBe("PICK A PLAYER")
			-- nothing selected: SEND does nothing
			UiFx.Activate(Common.find(screen, "LobbyGiftPicker.Panel.SendBtn") :: Instance)
			t.expect(#sent).toBe(0)
			UiFx.Activate(Common.find(screen, "LobbyGiftPicker.Panel.List.Row33") :: Instance)
			t.expect(picker:Inspect().Send).toBe("SEND GIFT → @squidkid")
			-- username search
			t.expect(picker:Search("nobody")).toBe(false)
			t.expect(picker:Inspect().Status).toBe("No player called @nobody")
			t.expect(picker:Search("me")).toBe(false) -- yourself
			t.expect(picker:Search("@farfriend")).toBe(true)
			info = picker:Inspect()
			t.expect(info.Rows[1]).toBe("FarFriend")
			t.expect(info.Selected).toBe(44)
			UiFx.Activate(Common.find(screen, "LobbyGiftPicker.Panel.SendBtn") :: Instance)
			t.expect(sent).toEqual({ "44 FarFriend" })
			t.expect(picker:IsSending()).toBe(true)
			t.expect(picker:Inspect().Send).toBe("SENDING...")
			-- a refusal keeps the panel open with the reason; a closed prompt says nothing
			picker:Result(false, "RecipientOwns")
			t.expect(picker:IsSending()).toBe(false)
			t.expect(picker:Inspect().Status).toBe(StoreButtons.Reasons.RecipientOwns)
			t.expect(picker:IsOpen()).toBe(true)
			picker:Close()
			t.expect(picker:IsOpen()).toBe(false)
			picker:Destroy()
			screen.Parent:Destroy()
		end)
	end)
end
