--!strict
--[[
	Fade — fades a whole UI subtree without CanvasGroups (which cost a render texture each; the HUD
	must stay cheap on phones). `capture` records every descendant's base transparency; `apply(root,
	fade)` maps it to base + (1 - base) * fade (0 = as authored, 1 = invisible).
]]

local Fade = {}

type Base = { [string]: number }

-- Strong keys on purpose: weak Instance keys can be collected while the Instance still exists.
-- The HUD builds a fixed, pooled set of instances; call Fade.forget when destroying a subtree.
local bases: { [Instance]: Base } = {}

local function record(instance: Instance)
	local base: Base = {}
	if instance:IsA("GuiObject") then
		base.BackgroundTransparency = instance.BackgroundTransparency
		if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
			base.TextTransparency = (instance :: any).TextTransparency
		elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			base.ImageTransparency = (instance :: any).ImageTransparency
		end
	elseif instance:IsA("UIStroke") then
		base.Transparency = instance.Transparency
	else
		return
	end
	bases[instance] = base
end

function Fade.capture(root: Instance)
	record(root)
	for _, descendant in root:GetDescendants() do
		record(descendant)
	end
end

-- Re-captures one instance (call after changing its authored transparency).
function Fade.recapture(instance: Instance)
	record(instance)
end

local function applyOne(instance: Instance, fade: number)
	local base = bases[instance]
	if base == nil then
		return
	end
	for property, value in base do
		(instance :: any)[property] = value + (1 - value) * fade
	end
end

function Fade.forget(root: Instance)
	bases[root] = nil
	for _, descendant in root:GetDescendants() do
		bases[descendant] = nil
	end
end

function Fade.apply(root: Instance, fade: number)
	local amount = math.clamp(fade, 0, 1)
	applyOne(root, amount)
	for _, descendant in root:GetDescendants() do
		applyOne(descendant, amount)
	end
end

return Fade
