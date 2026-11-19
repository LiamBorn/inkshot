--!strict
--[[
	Shop/ShopMotion (Shop build, 2026-11-04, reference/shop/build/lead/CHANGES.md): LobbyController.Screens.ShopFinal.ShopMotion
	holds reference/shop/PLAN.md §5 as data — the open timeline (M1), hover (M2), press (M3), the click rule (D7), buy (M4),
	SOON (M5), timers (M6), the daily flip (M7), "+" -> packs (M8), close (M9), scroll (M11), focus (M12); the switches keep
	the user's picks (D7 click rule, D29 +8°, no FEATURED texture); the helpers ease / at / pop / switch behave. Also the
	Shop dispatcher LobbyController.Screens.WeaponShopScreen: Version "ShopFinal" -> ShopFinal, anything else -> V1 (the
	Group 364 binder) with V1's fields re-exported. The place is only read.
]]

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Screens = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens
local ShopMotion = require(Screens.ShopFinal.ShopMotion) :: any
local Dispatcher = require(Screens.WeaponShopScreen) :: any
local V1 = require(Screens.WeaponShopScreenV1) :: any

local function close(t: TestKit.Context, value: number, expected: number)
	t.expect(value).toBeCloseTo(expected, 1e-6)
end

return function(t: TestKit.Context)
	local T = ShopMotion.T

	t.describe("PLAN §5 numbers", function()
		t.it("M1 open: the Featured card, its texts, the 3,600 tag, the price and the -30 % sticker", function()
			close(t, T.Open.Start, 0.05)
			close(t, T.Open.FeaturedSlide.Time, 0.22)
			t.expect(T.Open.FeaturedSlide.Style).toBe("Cubic")
			close(t, T.Open.FeaturedSlide.From, -70)
			close(t, T.Open.TagScale.Delay, 0.10)
			close(t, T.Open.TagScale.From, 0.8)
			t.expect(T.Open.TagScale.Style).toBe("Back")
			close(t, T.Open.RarityDelay, 0.19)
			close(t, T.Open.TextDelays.Title, 0.13)
			close(t, T.Open.TextDelays.OldPrice, 0.28)
			close(t, T.Open.OldTilt.Delay, 0.28) -- E13
			close(t, T.Open.OldTilt.Time, 0.22)
			close(t, T.Open.Strike.Delay, 0.33) -- E4
			close(t, T.Open.PriceScale.Delay, 0.30)
			close(t, T.Open.StickerScale.Delay, 0.38)
			close(t, T.Open.StickerScale.From, 0.6)
			close(t, T.Open.StickerStamp, 0.44)
		end)
		t.it("M1 open: sections, cards 35 ms apart, the layered card's face / item / tag / price, counters, BACK", function()
			close(t, T.Open.HeaderDelays.DailyDeals, 0.08)
			close(t, T.Open.HeaderDelays.CurrencyPacks, 0.20)
			close(t, T.Open.CardDelays.DailyDeals, 0.12)
			close(t, T.Open.CardDelays.CurrencyPacks, 0.24)
			close(t, T.Open.CardRise.Stagger, 0.035)
			close(t, T.Open.CardRise.From, -14)
			close(t, T.Open.FaceSettle.Delay, 0.04)
			close(t, T.Open.FaceSettle.From, -4)
			close(t, T.Open.ItemScale.Delay, 0.08)
			close(t, T.Open.CardTagScale.Delay, 0.10)
			close(t, T.Open.CardPriceScale.Delay, 0.12)
			close(t, T.Open.CounterRise.From, -18)
			close(t, T.Open.BackSlide.From, -46)
			close(t, T.Open.BackSlide.Delay, 0.30)
		end)
		t.it("M2 hover, M3 press and the click rule (D7, D25, D26)", function()
			close(t, T.Hover.Face.To, -3)
			close(t, T.Hover.Item.Rise, -6)
			close(t, T.Hover.Item.Peak, 1.04)
			close(t, T.Hover.Price.Peak, 1.06)
			close(t, T.Press.Down.To, 0.94)
			close(t, T.Press.Down.Time, 0.06)
			close(t, T.Press.Up.Time, 0.14)
			close(t, T.Press.Face.To, 3)
			close(t, T.Press.Splat.Inset, 0.12)
			close(t, T.Select.Turn.To, -2.15)
			close(t, T.Select.Turn.FeaturedTo, -2)
			t.expect(T.Select.Turn.Style).toBe("Back")
			close(t, T.Select.Unturn.Time, 0.10)
			close(t, T.Select.Dry.Time, 0.20)
			close(t, T.Select.PromptDelay, 0.12)
		end)
		t.it("M4 buy, M5 SOON, M6 timers, M7 flip, M8 point, M9 close, M11 scroll, M12 focus", function()
			close(t, T.Buy.Dim.To, 0.45)
			close(t, T.Buy.Grant.Size, 1.8)
			t.expect(T.Buy.Grant.Drops).toBe(10)
			t.expect(T.Buy.Gems.Count).toBe(5)
			close(t, T.Buy.Gems.Stagger, 0.04)
			close(t, T.Buy.Gems.Time, 0.52)
			close(t, T.Buy.Gems.Peak, 1.35)
			close(t, T.Buy.Gain.Time, 0.90)
			close(t, T.Soon.Amplitude, 7)
			t.expect(T.Soon.Swings).toBe(3)
			close(t, T.Timer.Distance, 26)
			close(t, T.Refresh.FlipOut.Stagger, 0.06)
			close(t, T.Refresh.FlipIn.Time, 0.16)
			close(t, T.Point.Hold, 2.2)
			close(t, T.Point.Prices.Stagger, 0.05)
			close(t, T.Close.Fold.Stagger, 0.02)
			close(t, T.Close.Screen.To, 0.985)
			close(t, T.Close.Total, 0.40)
			close(t, T.Scroll.Time, 0.52)
			close(t, T.Scroll.MaxTime, 0.70)
			close(t, T.Focus.Time, 0.12)
		end)
		t.it("every control tween stays at or under 300 ms (the pace rule)", function()
			local over = {}
			for moment, parts in T do
				if type(parts) ~= "table" then
					continue
				end
				local list = if parts.Time ~= nil then { [moment] = parts } else parts
				for name, spec in list do
					if type(spec) == "table" and type(spec.Time) == "number" and spec.Time > 0.30 then
						table.insert(over, moment .. "." .. tostring(name))
					end
				end
			end
			table.sort(over)
			-- the exceptions the plan names: the gems' flight (E6, 0.52), "+N" (0.9), the scroll (M11), M8's touch scroll, the
			-- counters' count-up (E7, 0.6) and the notice toast's fade-out (0.35)
			t.expect(table.concat(over, ",")).toBe("Buy.Gain,Buy.Gems,Counter.Counter,Point.Scroll,Scroll.Scroll,Toast.Out")
		end)
	end)

	t.describe("switches keep the user's picks", function()
		t.it("defaults", function()
			t.expect(ShopMotion.InkFx).toBe(true)
			close(t, ShopMotion.InkSize, 0.6)
			t.expect(ShopMotion.InkTimeScale).toBe(4)
			t.expect(ShopMotion.Textures).toBe(true)
			t.expect(ShopMotion.CornerSplats).toBe(true)
			t.expect(ShopMotion.ClickSplatSide).toBe("Left")
			t.expect(ShopMotion.RestSelected).toBe(false) -- D7: prices rest flat
			t.expect(ShopMotion.SelectOn).toBe("Click")
			t.expect(ShopMotion.OldPriceTilt).toBe(8) -- D29
			t.expect(ShopMotion.TagTexture).toBe(false) -- removed by the user
		end)
		t.it("a gui attribute overrides a default", function()
			local gui = Instance.new("ScreenGui")
			t.expect(ShopMotion.switch(gui, "InkFx")).toBe(true)
			gui:SetAttribute("InkFx", false)
			t.expect(ShopMotion.switch(gui, "InkFx")).toBe(false)
			gui:SetAttribute("OldPriceTilt", 4)
			t.expect(ShopMotion.switch(gui, "OldPriceTilt")).toBe(4)
			t.expect(ShopMotion.switch(nil, "OldPriceTilt")).toBe(8)
			gui:Destroy()
		end)
	end)

	t.describe("helpers", function()
		t.it("ease / at / bump / pop", function()
			local spec = T.Open.CardRise
			t.expect(ShopMotion.ease(spec, -1)).toBe(0)
			t.expect(ShopMotion.ease(spec, 2)).toBe(1)
			t.expect(ShopMotion.at(spec, 0.12, 1, 0.12)).toBe(0) -- the first deal starts at +0.12
			close(t, ShopMotion.at(spec, 0.12 + 0.035 + 0.15, 2, 0.12), 1) -- the second ends 35 ms later
			t.expect(ShopMotion.bump(0)).toBe(0)
			close(t, ShopMotion.bump(0.5), 1)
			close(t, ShopMotion.pop(T.Point.Header, -1), 1)
			close(t, ShopMotion.pop(T.Point.Header, 10), 1)
			t.expect(ShopMotion.pop(T.Point.Header, 0.10)).toBeGreaterThan(1.05)
			local info = ShopMotion.info(T.Select.Turn, 0.5)
			close(t, info.Time, 0.14)
			close(t, info.DelayTime, 0.5)
			t.expect(info.EasingStyle).toBe(Enum.EasingStyle.Back)
		end)
	end)

	t.describe("the Shop dispatcher", function()
		t.it("Version = ShopFinal picks ShopFinal, anything else V1", function()
			local final = Instance.new("ScreenGui")
			final:SetAttribute("Version", "ShopFinal")
			t.expect(Dispatcher.designOf(final)).toBe("Final")
			local other = Instance.new("ScreenGui")
			t.expect(Dispatcher.designOf(other)).toBe("V1")
			t.expect(Dispatcher.designOf(nil)).toBe("V1")
			final:Destroy()
			other:Destroy()
		end)
		t.it("re-exports V1's fields, so LobbyController runs unchanged", function()
			t.expect(Dispatcher.SoonChests).toBe(V1.SoonChests)
			t.expect(Dispatcher.Design).toBe("Group364")
			t.expect(Dispatcher.SoonCurrency).toBe(V1.SoonCurrency)
			t.expect(type(Dispatcher.new)).toBe("function")
			t.expect(Dispatcher.new == V1.new).toBe(false)
		end)
		t.it("the parked or live Group 364 template still binds V1", function()
			local ui = StarterGui:FindFirstChild("UI")
			local live = ui and ui:FindFirstChild("WeaponShopScreen")
			local drafts = ui and ui:FindFirstChild("Drafts")
			local parked = drafts and drafts:FindFirstChild("WeaponShopScreen_Group364")
			-- (Shop v2, 2026-11-12) the page design (Version "ShopPage") isn't Group 364 either
			local group364 = if live ~= nil and live:GetAttribute("Version") ~= "ShopFinal" and live:GetAttribute("Version") ~= "ShopPage" then live else parked
			if group364 ~= nil then
				t.expect(Dispatcher.designOf(group364)).toBe("V1")
			end
		end)
	end)
end
