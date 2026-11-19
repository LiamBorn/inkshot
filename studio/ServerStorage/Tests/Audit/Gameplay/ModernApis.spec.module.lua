--!strict
--[[
	Audit/Gameplay/ModernApis (audit 2026-11-14, Round 6, client_gameplay#69; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Round 6"): the superseded APIs swapped for identical ones. The font replacement gives the same font (a
	font set through FontFace is that enum font), and the four changed files no longer use the old fonts or
	RenderStepped (comments aside). IgnoreGuiInset stays: setting it true does not set ScreenInsets to None (checked in
	Studio 11-14), so ScreenInsets None is not proven the same layout.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers

-- Source without its comments (the swaps' own notes name the old APIs).
local function code(module: Instance): string
	local src = (module :: any).Source :: string
	local out = {}
	local i = 1
	while true do
		local a, b, eq = string.find(src, "%-%-%[(=*)%[", i)
		if a == nil then
			table.insert(out, string.sub(src, i))
			break
		end
		table.insert(out, string.sub(src, i, a - 1))
		local _, d = string.find(src, "]" .. eq .. "]", b + 1, true)
		if d == nil then
			break
		end
		i = d + 1
	end
	return (string.gsub(table.concat(out), "%-%-[^\n]*", ""))
end

return function(t: TestKit.Context)
	t.describe("the replacements are the same (client_gameplay#69)", function()
		t.it("FontFace from an enum font is that font", function()
			for _, name in { "Gotham", "GothamBold", "GothamBlack", "Code" } do
				local font = (Enum.Font :: any)[name]
				local label = Instance.new("TextLabel")
				label.FontFace = Font.fromEnum(font)
				t.expect(label.Font).toBe(font)
				label:Destroy()
			end
		end)
	end)

	t.describe("the four changed files use them", function()
		t.it("no Font = Enum.Font or RenderStepped left in their code", function()
			for _, module in {
				Controllers.RankedController.RankedPanel,
				Controllers.MovementController.DebugOverlay,
				Controllers.MatchTripController,
				Controllers.MapController.MinimapView,
			} do
				local text = code(module)
				for _, old in { ".Font = Enum.Font", "RenderStepped" } do
					if string.find(text, old, 1, true) ~= nil then
						t.fail(module.Name .. " still uses " .. old)
					end
				end
			end
		end)
	end)
end
