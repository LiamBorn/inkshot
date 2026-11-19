--!strict
--[[
	Audit/Lobby/ShopWheel (2026-11-12, audit fix client_ui_lobby#38; reference/audit_cleanup/audit-lobby-ui/CHANGES.md):
	the Shop page (LobbyController.Screens.ShopPage + its ShopLayout) no longer scrolls under Roblox's purchase prompt.
	ShopPage passes WheelBlocked (its purchase record is in Phase "Prompt") and ShopLayout._wheelOk says no while it
	returns true; without the option nothing changes. The gate is checked on a stand-in layout (_wheelOk reads only these
	fields), the option on ShopPage's own source.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ShopPage = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage
local ShopLayout = require(ShopPage:WaitForChild("ShopLayout")) :: any

-- the fields ShopLayout._wheelOk reads: shown (no ScreenGui), board mode, no pop-up, the options
local function stand(opts: any): any
	return setmetatable({
		_destroyed = false,
		Screen = { Visible = true },
		Board = { Visible = true },
		_p = {},
		_opts = opts,
	}, { __index = ShopLayout })
end

return function(t: TestKit.Context)
	t.describe("client_ui_lobby#38: no page scroll under the purchase prompt", function()
		t.it("scrolls as before without the option and while WheelBlocked says no", function()
			t.expect(stand({}):_wheelOk()).toBe(true)
			t.expect(stand({
				WheelBlocked = function(): boolean
					return false
				end,
			}):_wheelOk()).toBe(true)
		end)

		t.it("does nothing while WheelBlocked says the prompt is up, and scrolls again once it is gone", function()
			local up = true
			local layout = stand({
				WheelBlocked = function(): boolean
					return up
				end,
			})
			t.expect(layout:_wheelOk()).toBe(false)
			up = false
			t.expect(layout:_wheelOk()).toBe(true)
		end)

		t.it("still says no for a pop-up or a hidden board (unchanged)", function()
			local layout = stand({})
			layout._p.Pop = { Visible = true }
			t.expect(layout:_wheelOk()).toBe(false)
			layout._p.Pop = nil
			layout.Board = { Visible = false }
			t.expect(layout:_wheelOk()).toBe(false)
		end)

		t.it("ShopPage blocks the wheel from its purchase record's Prompt phase", function()
			local src = (ShopPage :: any).Source :: string
			t.expect(string.find(src, "WheelBlocked = function(): boolean", 1, true) ~= nil).toBe(true)
			t.expect(string.find(src, "return open ~= nil and open.Phase == \"Prompt\"", 1, true) ~= nil).toBe(true)
		end)
	end)
end
