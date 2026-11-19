--!strict
-- Tests for CharacterVisualController/InkColors (Chat 18): PaintOwners colours with a fallback palette.
-- Deferred signals: mutations are followed by task.wait().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local InkColors = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.InkColors)

local COLORS = CharacterVisualConfig.Colors

return function(t: TestKit.Context)
	t.it("falls back to a deterministic palette", function()
		t.expect(InkColors.fallback(0)).toBe(COLORS.Neutral)
		t.expect(InkColors.fallback(1)).toBe(COLORS.FallbackInks[1])
		t.expect(InkColors.fallback(2)).toBe(COLORS.FallbackInks[2])
		t.expect(InkColors.fallback(#COLORS.FallbackInks + 1)).toBe(COLORS.FallbackInks[1])
	end)

	t.it("reads PaintOwners Color3Values, including a folder created later, and reports changes", function()
		local parent = Instance.new("Folder")
		local colors = InkColors.new(parent)
		local changes = 0
		colors.Changed:Connect(function()
			changes += 1
		end)
		t.expect(colors:Get(1)).toBe(COLORS.FallbackInks[1])

		local owners = Instance.new("Folder")
		owners.Name = "PaintOwners"
		local value = Instance.new("Color3Value")
		value.Name = "1"
		value.Value = Color3.fromRGB(10, 200, 250)
		value.Parent = owners
		owners.Parent = parent
		task.wait()
		t.expect(colors:Get(1)).toBe(value.Value)
		t.expect(colors:Get(2)).toBe(COLORS.FallbackInks[2])
		t.expect(changes).toBeGreaterThan(0)

		local before = changes
		value.Value = Color3.fromRGB(250, 90, 10)
		task.wait()
		task.wait()
		t.expect(changes).toBeGreaterThan(before)
		t.expect(colors:Get(1)).toBe(Color3.fromRGB(250, 90, 10))

		colors:Destroy()
		parent:Destroy()
	end)
end
