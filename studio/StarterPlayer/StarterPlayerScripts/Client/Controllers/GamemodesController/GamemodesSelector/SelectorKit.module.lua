--!strict
--[[
	GamemodesController.GamemodesSelector.SelectorKit - small helpers for the Gamemode Selector binder (Gamemode Selector
	build, gs-binder, 2026-11-13; reference/gamemode_selector/build/CONTRACT.md S6, record build/binder/CHANGES.md).
	No state of its own beyond the require cache.

	  Kit.find(root, "A.B.C") -> Instance?           Kit.scaleOf(inst, name?, create?) -> UIScale?
	  Kit.first(inst, uiScale)                        puts that UIScale before every other one (Roblox applies only the
	                                                  first UIScale of an object: UiFx's UiFxScale goes after it)
	  Kit.writer() -> Writer                          :put(inst, prop, value) writes only on change; Force = true writes all
	  Kit.fader(writer, root, opts?) -> Fader         every transparency below root from its authored value:
	                                                  :Apply(alpha) (0 hidden .. 1 authored); opts { Skip = { [inst] = true },
	                                                  Shown = { [inst] = { [prop] = base } } (authored hidden, shown at base),
	                                                  NoSelf = true }; :Like(templateRoot, cloneRoot) the same for a clone
	  Kit.load(module?) -> any                        a pcall'd require (a failure is tried again 2 s later)
	  Kit.uiScale(gui, controllers?) -> number        the UI Scale setting (0.8 - 1.2): gui attribute UiScale, else
	                                                  SettingsController's value while the game runs (as HudPolished)
	  Kit.quiet(UiFx?, button, blank?)                UiFx's default hover / press scale, ring and drips off (sounds stay)
	  Kit.blank() -> Frame                            an invisible SelectionImageObject (the Selected look is the focus)
	  Kit.mark(inst) -> inst                          tags an instance the binder made (removed on Destroy)
	  Kit.elapsed(seconds) -> "m:ss"                  a count-up, rounded down (the banner's clock)
	Owner: Gamemode Selector build, gs-binder, 2026-11-13.
]]

local RunService = game:GetService("RunService")

local Kit = {}

Kit.RUNTIME = "GamemodesRuntime"

function Kit.mark<T>(inst: T): T
	(inst :: any):SetAttribute(Kit.RUNTIME, true)
	return inst
end

function Kit.find(root: Instance?, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

function Kit.scaleOf(inst: Instance?, name: string?, create: boolean?): UIScale?
	if inst == nil then
		return nil
	end
	local wanted = name or "Scale"
	local found = inst:FindFirstChild(wanted)
	if found ~= nil and found:IsA("UIScale") then
		return found
	end
	if create then
		local made = Instance.new("UIScale")
		made.Name = wanted
		made.Scale = 1
		Kit.mark(made)
		made.Parent = inst
		return made
	end
	return nil
end

-- Roblox applies only the FIRST UIScale of an object (ShopPage, checked in Studio 2026-11-04): every UIScale before ours
-- is parented again (it goes to the end)
function Kit.first(inst: Instance?, scale: UIScale?)
	if inst == nil or scale == nil then
		return
	end
	for _, child in inst:GetChildren() do
		if child == scale then
			return
		end
		if child:IsA("UIScale") then
			child.Parent = nil
			child.Parent = inst
		end
	end
end

-- ---------------------------------------------------------------- the write-on-change cache

function Kit.writer(): any
	local last: { [Instance]: { [string]: any } } = setmetatable({} :: any, { __mode = "k" })
	local w: any = { Force = false }
	function w.put(_self: any, inst: Instance?, prop: string, value: any)
		if inst == nil then
			return
		end
		local seen = last[inst]
		if seen == nil then
			seen = {}
			last[inst] = seen
		end
		if w.Force or seen[prop] ~= value then
			seen[prop] = value;
			(inst :: any)[prop] = value
		end
	end
	function w.forget(_self: any, inst: Instance)
		last[inst] = nil
	end
	function w.clear(_self: any)
		table.clear(last)
	end
	return w
end

-- ---------------------------------------------------------------- faders

local function record(entries: { any }, inst: Instance, prop: string, value: number)
	if value < 0.999 then
		table.insert(entries, { Inst = inst, Prop = prop, Base = value })
	end
end

local function take(entries: { any }, item: Instance)
	if item:IsA("GuiObject") then
		if not item:IsA("CanvasGroup") then
			record(entries, item, "BackgroundTransparency", item.BackgroundTransparency)
		end
		if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
			local text = item :: any
			record(entries, item, "TextTransparency", text.TextTransparency)
			record(entries, item, "TextStrokeTransparency", text.TextStrokeTransparency)
		elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
			record(entries, item, "ImageTransparency", (item :: any).ImageTransparency)
		end
	elseif item:IsA("UIStroke") then
		record(entries, item, "Transparency", item.Transparency)
	elseif item.ClassName == "UIShadow" then
		local ok, value = pcall(function(): any
			return (item :: any).Transparency
		end)
		if ok and type(value) == "number" then
			record(entries, item, "Transparency", value)
		end
	end
end

local function makeFader(writer: any, entries: { any }): any
	local f: any = { Entries = entries, Alpha = nil }
	function f.Apply(self: any, alpha: number)
		local a = math.clamp(alpha, 0, 1)
		if a == self.Alpha and not writer.Force then
			return
		end
		self.Alpha = a
		for _, e in self.Entries do
			writer:put(e.Inst, e.Prop, 1 - (1 - e.Base) * a)
		end
	end
	-- the same bases on a copy of the template (PartyRow's member squares are clones of Me)
	function f.Like(self: any, templateRoot: Instance, cloneRoot: Instance): any
		local mapped = {}
		for _, e in self.Entries do
			local names = {}
			local node: Instance? = e.Inst
			while node ~= nil and node ~= templateRoot do
				table.insert(names, 1, node.Name)
				node = node.Parent
			end
			if node == templateRoot then
				local target: Instance? = cloneRoot
				for _, name in names do
					target = if target ~= nil then target:FindFirstChild(name) else nil
				end
				if target ~= nil then
					table.insert(mapped, { Inst = target, Prop = e.Prop, Base = e.Base })
				end
			end
		end
		return makeFader(writer, mapped)
	end
	return f
end

function Kit.fader(writer: any, root: Instance?, opts: { [string]: any }?): any
	local entries = {}
	local o = opts or {}
	local skip: { [Instance]: boolean } = o.Skip or {}
	if root ~= nil then
		local function walk(item: Instance, isRoot: boolean)
			if skip[item] then
				return
			end
			if not (isRoot and o.NoSelf) then
				take(entries, item)
			end
			for _, child in item:GetChildren() do
				walk(child, false)
			end
		end
		walk(root, true)
	end
	local shown: { [Instance]: { [string]: number } } = o.Shown or {}
	for inst, props in shown do
		for prop, base in props do
			local found = false
			for _, e in entries do
				if e.Inst == inst and e.Prop == prop then
					e.Base = base
					found = true
				end
			end
			if not found then
				table.insert(entries, { Inst = inst, Prop = prop, Base = base })
			end
		end
	end
	return makeFader(writer, entries)
end

-- ---------------------------------------------------------------- requires, the UI Scale setting, UiFx

local loaded: { [Instance]: any } = {}
local retryAt: { [Instance]: number } = {}

function Kit.load(module: Instance?): any
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local hit = loaded[module]
	if hit ~= nil then
		return hit
	end
	if os.clock() < (retryAt[module] or -math.huge) then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and result ~= nil then
		loaded[module] = result
		return result
	end
	retryAt[module] = os.clock() + 2
	return nil
end

function Kit.uiScale(gui: Instance, controllers: Instance?): number
	local value = gui:GetAttribute("UiScale")
	if type(value) ~= "number" and controllers ~= nil and RunService:IsRunning() then
		local settings = Kit.load(controllers:FindFirstChild("SettingsController"))
		if settings ~= nil and type(settings.GetValue) == "function" then
			local ok, current = pcall(function(): any
				return settings:GetValue("UiScale")
			end)
			if ok then
				value = current
			end
		end
	end
	if type(value) == "number" and value == value and value > 0 then
		return math.clamp(value, 0.8, 1.2)
	end
	return 1
end

function Kit.quiet(UiFx: any, button: GuiButton, blank: GuiObject?)
	if UiFx ~= nil and type(UiFx.Button) == "function" then
		pcall(UiFx.Button, button, { HoverScale = 1, PressScale = 1, SelectionRing = false, Drips = false })
	end
	button.AutoButtonColor = false
	if blank ~= nil then
		button.SelectionImageObject = blank
	end
end

function Kit.blank(): Frame
	local f = Instance.new("Frame")
	f.Name = "GamemodesBlankSelection"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(0, 0)
	Kit.mark(f)
	return f
end

function Kit.elapsed(seconds: number?): string
	local s = if type(seconds) == "number" and seconds == seconds then seconds else 0
	local whole = math.max(0, math.floor(s + 1e-6))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

return table.freeze(Kit)
