-- audit-hud-ui window 2: writes ServerStorage.Tests.Audit.Hud.MenusFixes.spec (needs _G.HudAudit)
return _G.HudAudit.writeSpec("MenusFixes.spec", [==[--!strict
-- Audit/Hud/MenusFixes (2026-11-12, audit client_ui_hud #24 #38): the Settings menu's small fixes.
--   * #24: SettingsBinding:Flush asks its source (SettingsController) to send the pending save now, when the source has
--     Flush (audit-gameplay's addition); false without one. SettingsFinal's SAVE calls it before its toast.
--   * #38: a Kit button's Destroy drops its Kit.activate entry (the weak-keyed table never let it go).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Menus = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus
local Kit = require(Menus.Kit)
local SettingsBinding = require(Menus.Model.SettingsBinding)

local function fakeSource(withFlush: boolean): any
	local source: any = {
		Flushes = 0,
		GetValue = function(_self: any, _key: string): any
			return nil
		end,
		Set = function(_self: any, _key: string, _value: any) end,
		Changed = Signal.new(),
	}
	if withFlush then
		source.Flush = function(self: any): boolean
			self.Flushes += 1
			return true
		end
	end
	return source
end

return function(t: TestKit.Context)
	t.describe("SAVE flushes the pending settings (audit client_ui_hud#24)", function()
		t.it("SettingsBinding:Flush calls the source's Flush, and is a no-op without one", function()
			local source = fakeSource(true)
			local binding = SettingsBinding.new(source)
			t.expect((binding :: any):Flush()).toBe(true)
			t.expect(source.Flushes).toBe(1)
			binding:Destroy()
			local plain = SettingsBinding.new(fakeSource(false))
			t.expect((plain :: any):Flush()).toBe(false)
			plain:Destroy()
		end)
	end)

	t.describe("Kit buttons (audit client_ui_hud#38)", function()
		t.it("a destroyed Kit button is no longer activatable", function()
			local holder = Instance.new("Folder")
			local fired = 0
			local button = Kit.button({
				Name = "Audit38",
				Text = "X",
				Size = UDim2.fromOffset(100, 40),
				Parent = holder,
				OnActivate = function()
					fired += 1
				end,
			})
			local root = button.Root
			button:Destroy()
			t.expect(Kit.activate(root)).toBe(false) -- before: still in Kit's table (and activated)
			t.expect(fired).toBe(0)
			holder:Destroy()
		end)
	end)
end
]==])
