--!strict
--[[
	TutorialController/UiHider — "hide all UI except the tutorial's": switches every other game ScreenGui off and, on
	the lobby HUD, hides the target's siblings, then puts back exactly what the game wants once the tutorial lets go.
	(2026-11-23, first-time tutorial; reference/tutorial/PLAN.md, build/CHANGES.md)

	Nothing here owns the screens: a script that shows a hidden part again (a binder refreshing a badge, UiScreens
	showing a pop-up) is noted as "wanted" by Step (every frame, after the game's own render steps) and hidden again;
	on Release every part gets its wanted value back. Polling, not change signals: with deferred signals a handler
	can't tell its own write from the game's. Where the game has its own truth (UiScreens:IsShown for its bound
	screens) the controller passes it in, so a screen the game closed meanwhile stays closed.

	Never touched: the tutorial's own gui, the focus screen, ScreenGuis at DisplayOrder >= KeepFrom (transitions 70,
	the loading / teleport screens 1000), Roblox's touch controls and the names in options.Keep.
	Siblings are left alone inside a container that lays its children out (UIListLayout / UIGridLayout / ...): hiding
	one would move the target. They stay under the dim instead.

	API
	  UiHider.new(playerGui, options?) -> Hider   options { Keep = { [name]: true }?, KeepFrom = number?,
	                                                Truth = ((inst, prop) -> boolean?)? }
	  hider:Apply({ Focus = ScreenGui?, Isolate = GuiObject?, Keep = { [name]: true }? })
	  hider:Step()            every frame: anything shown again is noted as wanted and hidden again
	  hider:Release()         everything back
	  hider:Inspect() -> { Screens = { name }, Parts = number }
]]

export type Plan = { Focus: ScreenGui?, Isolate: GuiObject?, Keep: { [string]: boolean }? }

type Entry = {
	Inst: Instance,
	Prop: string,
	Want: boolean, -- the value the game last gave it
}

local UiHider = {}
UiHider.__index = UiHider

UiHider.KeepFrom = 60
UiHider.AlwaysKeep = table.freeze({
	TouchGui = true, -- Roblox's thumbstick / jump
	Freecam = true,
	EquipBackdropDim = true, -- EquipController's backdrop under the Loadout Select
	TutorialScreen = true,
	NarratorScreen = true, -- (2026-11-24) COACH's box
})

local function hasLayout(container: Instance): boolean
	for _, child in container:GetChildren() do
		if child:IsA("UIGridStyleLayout") then
			return true
		end
	end
	return false
end

function UiHider.new(playerGui: Instance, options: { [string]: any }?)
	local self: any = setmetatable({}, UiHider)
	self.PlayerGui = playerGui
	self.Options = options or {}
	self.Entries = {} :: { [Instance]: Entry }
	return self
end

local function read(inst: Instance, prop: string): boolean
	return (inst :: any)[prop] == true
end

function UiHider._hide(self: any, inst: Instance, prop: string)
	if self.Entries[inst] ~= nil then
		return
	end
	local entry: Entry = { Inst = inst, Prop = prop, Want = read(inst, prop) }
	self.Entries[inst] = entry
	if entry.Want then
		(inst :: any)[prop] = false
	end
end

function UiHider._restore(self: any, inst: Instance)
	local entry = self.Entries[inst]
	if entry == nil then
		return
	end
	self.Entries[inst] = nil
	if inst.Parent == nil then
		return
	end
	local want = entry.Want
	local truth = self.Options.Truth
	if truth ~= nil then
		local ok, value = pcall(truth, inst, entry.Prop)
		if ok and type(value) == "boolean" then
			want = value
		end
	end
	if read(inst, entry.Prop) ~= want then
		(inst :: any)[entry.Prop] = want
	end
end

-- the parts the plan hides
function UiHider._wanted(self: any, plan: Plan): { [Instance]: string }
	local out: { [Instance]: string } = {}
	local keep = plan.Keep or {}
	local optKeep = self.Options.Keep or {}
	local keepFrom = self.Options.KeepFrom or UiHider.KeepFrom
	for _, child in self.PlayerGui:GetChildren() do
		if child:IsA("ScreenGui") and child ~= plan.Focus then
			local name = child.Name
			local kept = UiHider.AlwaysKeep[name] or keep[name] or optKeep[name] or child:GetAttribute("Tutorial") == true
			if not kept and child.DisplayOrder < keepFrom and (child.Enabled or self.Entries[child] ~= nil) then
				out[child] = "Enabled"
			end
		end
	end
	local target = plan.Isolate
	if target ~= nil and plan.Focus ~= nil and target:IsDescendantOf(plan.Focus) then
		local node: Instance = target
		while node ~= plan.Focus and node.Parent ~= nil do
			local parent = node.Parent :: Instance
			if not hasLayout(parent) then
				for _, sibling in parent:GetChildren() do
					if sibling ~= node and sibling:IsA("GuiObject") and (sibling.Visible or self.Entries[sibling] ~= nil) then
						out[sibling] = "Visible"
					end
				end
			end
			node = parent
		end
	end
	return out
end

function UiHider.Apply(self: any, plan: Plan)
	local wanted = self:_wanted(plan)
	for inst in table.clone(self.Entries) do
		if wanted[inst] == nil then
			self:_restore(inst)
		end
	end
	for inst, prop in wanted do
		self:_hide(inst, prop)
	end
	self.Plan = plan
end

function UiHider.Step(self: any)
	for inst, entry in self.Entries do
		if inst.Parent ~= nil and read(inst, entry.Prop) then
			entry.Want = true;
			(inst :: any)[entry.Prop] = false
		end
	end
end

function UiHider.Release(self: any)
	for inst in table.clone(self.Entries) do
		self:_restore(inst)
	end
	self.Plan = nil
end

function UiHider.IsHiding(self: any): boolean
	return next(self.Entries) ~= nil
end

function UiHider.Inspect(self: any): { [string]: any }
	local screens, parts = {}, 0
	for inst, entry in self.Entries do
		if entry.Prop == "Enabled" then
			table.insert(screens, inst.Name)
		else
			parts += 1
		end
	end
	table.sort(screens)
	return { Screens = screens, Parts = parts }
end

return UiHider
