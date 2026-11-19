--!strict
--[[
	CardShine (2026-11-08; reference/game_loadout/build/CHANGES.md): the band of light that flows through Legendary cards on
	the Loadout Select, Weapons and Inventory screens: the lobby PLAY button's timing (a 0.8 s linear pass every 2 s) and the
	bundle pop-up's narrow white band (StoreButtons.Band), running behind the art. Stepped from each screen's own clock.

	  CardShine.attach(picture)               gives a white silhouette of the card its moving UIGradient "Band"
	  CardShine.step(picture, since, shown)   shows it for the moment `since` s after the first pass; shown = false hides it
]]

local CardShine = {}

CardShine.Tier = "Legendary"
CardShine.Period = 2
CardShine.Pass = 0.8
CardShine.Strength = 0.9 -- how white the band's centre is (the bundle's is 0.45 on a bright card; these cards go dark at the bottom)
CardShine.Rotation = 20

local BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.38, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.62, 1),
	NumberSequenceKeypoint.new(1, 1),
})

function CardShine.attach(picture: GuiObject): GuiObject
	local band = Instance.new("UIGradient")
	band.Name = "Band"
	band.Transparency = BAND
	band.Rotation = CardShine.Rotation
	band.Offset = Vector2.new(-1, 0)
	band.Parent = picture
	return picture
end

-- the band's Offset.X `since` s after the first pass; nil between passes
function CardShine.offset(since: number): number?
	if since < 0 then
		return nil
	end
	local u = (since % CardShine.Period) / CardShine.Pass
	return if u <= 1 then -1 + 2 * u else nil
end

function CardShine.step(picture: GuiObject, since: number, shown: boolean)
	local offset = if shown then CardShine.offset(since) else nil
	local on = offset ~= nil
	if picture.Visible ~= on then
		picture.Visible = on
	end
	if offset ~= nil then
		local band = picture:FindFirstChildOfClass("UIGradient")
		if band ~= nil then
			band.Offset = Vector2.new(offset, 0)
		end
	end
end

return table.freeze(CardShine)
