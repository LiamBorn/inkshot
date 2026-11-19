--!nocheck
-- GameplayHUDNew fix 6 (2026-10-16, user: "Make it so that the color of the incoming damage indicator is the color of the
-- enemy team that is shooting at you"): the arc becomes grey shading (DamageArcs tints it with the attacker's ink, as for
-- the old arrow) + a white "Shine" child (its gloss, never tinted), split from the Figma pink art by least squares (within
-- 0.2 / 255 of it in its own pink). NoTint goes false (D21 B); JellyPop = true keeps the pop; DW / DH / RingRadius stay.
local TINT = "rbxassetid://102899816913544"
local GLOSS = "rbxassetid://102152112221791"
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
local indicator = live.Screen.IncomingShot.Indicator
indicator.Image = TINT
indicator.ImageColor3 = Color3.fromRGB(255, 131, 254) -- the Figma pink (DamageArcs paints each arc in the shooter's ink)
indicator:SetAttribute("NoTint", false)
indicator:SetAttribute("JellyPop", true)
local shine = indicator:FindFirstChild("Shine") or Instance.new("ImageLabel")
shine.Name = "Shine"
shine.BackgroundTransparency = 1
shine.Image = GLOSS
shine.AnchorPoint = Vector2.new(0.5, 0.5)
shine.Position = UDim2.fromScale(0.5, 0.5)
shine.Size = UDim2.fromScale(1, 1)
shine.ZIndex = indicator.ZIndex + 1
shine:SetAttribute("NoTint", true)
shine.Parent = indicator
return string.format("Indicator %s NoTint %s JellyPop %s Shine %s", indicator.Image, tostring(indicator:GetAttribute("NoTint")), tostring(indicator:GetAttribute("JellyPop")), shine.Image)
