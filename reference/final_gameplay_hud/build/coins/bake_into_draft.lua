-- reference/final_gameplay_hud/build/coins/bake_into_draft.lua (2026-10-21, coins piece).
-- StarterGui.UI.Drafts.GameplayHUDScreen_Final already has the import's CoinFeed and Currency, placed by the lead's
-- build/lead/template_sections.lua (18:11). This script completes them as authored parts (Archivable, no HudNewRuntime)
-- so the user can edit them. Final.Coins would otherwise build these at runtime:
--   * CoinFeed.Bonus4: a copy of Bonus3 (the import draws three), one row step below it;
--   * CoinFeed.Unit.Smear: the white streak behind a counting amount;
--   * Currency.Shine: the panel's shape without its edge (assets.json CurrencyFill, a 9-slice), white, with its band gradient;
--   * FlyingCoins: the holder of the coins flying to the pill.
-- Then it applies the rest state: the CoinFeed frame stays visible (GameplayHUDNew shows / hides it with the map), its
-- parts are hidden, and the pill is hidden.
-- Per-bind extras (the Shade copies of the Shadow labels, exact text sizes) stay Final.Coins' runtime work: baking them
-- would leave stale duplicates at the next bind.
-- Touches only CoinFeed, Currency and FlyingCoins. Undo: rollback_bake_into_draft.lua.
-- Paste into execute_luau (Edit).
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local draft = game:GetService("StarterGui").UI.Drafts:FindFirstChild("GameplayHUDScreen_Final")
assert(draft ~= nil, "no Drafts.GameplayHUDScreen_Final")
local screen = draft.Screen
local feed = screen:FindFirstChild("CoinFeed")
local cur = screen:FindFirstChild("Currency")
assert(feed ~= nil and feed:FindFirstChild("Unit") ~= nil, "the draft's CoinFeed is missing (run the lead's template_sections.lua)")
assert(cur ~= nil and cur:FindFirstChild("Coin") ~= nil, "the draft's Currency is missing")
local BAKED = "2026-10-21 Final.Coins part, baked by build/coins/bake_into_draft.lua (Final.Coins drives it)"
local recording = ChangeHistoryService:TryBeginRecording("Bake the Final coin parts")
local added = {}

-- Bonus4: a copy of Bonus3, one step (Bonus3 - Bonus2) lower
local bonus4 = feed:FindFirstChild("Bonus4")
if bonus4 == nil then
	local b2, b3 = feed:FindFirstChild("Bonus2") :: GuiObject, feed:FindFirstChild("Bonus3") :: GuiObject
	local copy = b3:Clone()
	copy.Name = "Bonus4"
	local step = b3.Position.Y.Scale - b2.Position.Y.Scale
	copy.Position = UDim2.new(b3.Position.X.Scale, b3.Position.X.Offset, b3.Position.Y.Scale + step, b3.Position.Y.Offset)
	copy.ZIndex = b3.ZIndex + 1
	copy:SetAttribute("Note", BAKED .. "; a copy of Bonus3 (the 4th bonus line, M6)")
	copy.Parent = feed
	table.insert(added, "CoinFeed.Bonus4")
end

-- Unit.Smear: behind the line's amount, 16 feed px tall (the unit is the 354 x 89 plate)
local unit = feed.Unit
if unit:FindFirstChild("Smear") == nil then
	local smear = Instance.new("Frame")
	smear.Name = "Smear"
	smear.AnchorPoint = Vector2.new(0.5, 0.5)
	smear.Position = UDim2.fromScale(0.25, 0.48)
	smear.Size = UDim2.fromScale(0.3, 16 / 89)
	smear.BackgroundColor3 = Color3.new(1, 1, 1)
	smear.BackgroundTransparency = 1
	smear.BorderSizePixel = 0
	smear.ZIndex = 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = smear
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
	gradient.Parent = smear
	smear:SetAttribute("Note", BAKED .. "; the white streak behind a counting amount (M1)")
	smear.Parent = unit
	table.insert(added, "CoinFeed.Unit.Smear")
end

-- Currency.Shine: assets.json CurrencyFill (232 x 53 at (1648.6, 513.68) in the 265 x 52.8 box from (1621.6, 513.7))
if cur:FindFirstChild("Shine") == nil then
	local shine = Instance.new("ImageLabel")
	shine.Name = "Shine"
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.Position = UDim2.fromScale(0.5396, 0.5015)
	shine.Size = UDim2.fromScale(0.8755, 1.0038)
	shine.BackgroundTransparency = 1
	shine.BorderSizePixel = 0
	shine.Image = "rbxassetid://107188296965533"
	shine.ScaleType = Enum.ScaleType.Slice
	shine.SliceCenter = Rect.new(23, 52, 404, 54)
	shine:SetAttribute("SlicePngHeight", 106)
	shine.SliceScale = (1.0038 * cur.Size.Y.Scale * 1080) / 106 -- its 1080p height / the png's (Final.Coins keeps it in step)
	shine.ImageColor3 = Color3.new(1, 1, 1)
	shine.ImageTransparency = 1
	local panel = cur:FindFirstChild("Panel")
	shine.ZIndex = if panel ~= nil and panel:IsA("GuiObject") then panel.ZIndex + 1 else 2
	local band = Instance.new("UIGradient")
	band.Rotation = 24
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - 23 / 237.12, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.5 + 23 / 237.12, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Offset = Vector2.new(-1, 0)
	band.Parent = shine
	shine:SetAttribute("Note", BAKED .. "; the arrival shine (B2)")
	shine.Parent = cur
	table.insert(added, "Currency.Shine")
end

-- FlyingCoins
if screen:FindFirstChild("FlyingCoins") == nil then
	local holder = Instance.new("Frame")
	holder.Name = "FlyingCoins"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.ZIndex = 30
	holder:SetAttribute("Note", BAKED .. "; the holder of the coins flying from the coin feed to the pill (M5)")
	holder.Parent = screen
	table.insert(added, "FlyingCoins")
end

-- at rest
for _, child in feed:GetChildren() do
	if child:IsA("GuiObject") then
		child.Visible = false
	end
end
feed.Visible = true
cur.Visible = false
if recording ~= nil then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return "added: " .. table.concat(added, ", ") .. " | undo step: " .. tostring(recording ~= nil)
