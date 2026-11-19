--!strict
--[[
	Audit/Lobby/ShopReasons (2026-11-12; reference/audit_cleanup/audit-lobby-ui/CHANGES.md): audit-server's StoreService
	refusal "BalanceFull" (server_meta #29: a coin / gem pack that would pass the balance cap is refused before its prompt)
	reads the Shop page's existing Full line, not the generic "Purchase didn't go through" (the lead: no new wording).
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ShopView = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView) :: any

return function(t: TestKit.Context)
	t.describe("StoreService's BalanceFull on the Shop page", function()
		t.it("reads the page's Full line, the same words as Full", function()
			t.expect(ShopView.pageReasonText("BalanceFull")).toBe(ShopView.PageReasons.Full)
			t.expect(ShopView.pageReasonText("BalanceFull") ~= ShopView.Reasons.Failed).toBe(true)
		end)

		t.it("leaves the other reasons as they were", function()
			t.expect(ShopView.pageReasonText("Full")).toBe(ShopView.PageReasons.Full)
			t.expect(ShopView.pageReasonText("TryAgain")).toBe(ShopView.Reasons.TryAgain)
			t.expect(ShopView.pageReasonText("SomethingNew")).toBe(ShopView.Reasons.Failed)
		end)
	end)
end
