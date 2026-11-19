
----------------------------------------------------------------------------------------------------------- calls out
function Binder._note(self: any, name: string)
	self._calls[name] = (self._calls[name] or 0) + 1
end

-- a ShopInk / ShopLayout call: contained (a failing method warns once and the screen carries on)
function Binder._inkCall(self: any, method: string, ...: any): boolean
	local ink = self._ink
	local fn = ink[method]
	if type(fn) ~= "function" then
		return false
	end
	if method ~= "Step" then
		self:_note("Ink" .. method) -- Inspect().Calls.InkStamp etc. (specs)
	end
	local ok, problem = pcall(fn, ink, ...)
	if not ok and not self._failed["Ink" .. method] then
		self._failed["Ink" .. method] = true
		warn("[ShopPage] ShopInk:" .. method .. " failed: " .. tostring(problem))
	end
	return ok
end

function Binder._layoutCall(self: any, method: string, ...: any): (boolean, any)
	local layout = self._layout
	local fn = layout[method]
	if type(fn) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(fn, layout, ...)
	if not ok and not self._failed["Layout" .. method] then
		self._failed["Layout" .. method] = true
		warn("[ShopPage] ShopLayout:" .. method .. " failed: " .. tostring(result))
	end
	return ok, result
end

-- a ShopController action (OnBuy, OnInspect, OnPlus, OnBack): contained; returns (called, result)
function Binder._ctlCall(self: any, name: string, ...: any): (boolean, any)
	local fn = self._ctl[name]
	if type(fn) ~= "function" then
		return false, nil
	end
	self:_note(name)
	local ok, result = pcall(fn, ...)
	if not ok then
		if not self._failed["Ctl" .. name] then
			self._failed["Ctl" .. name] = true
			warn("[ShopPage] ShopController " .. name .. " failed: " .. tostring(result))
		end
		return true, nil
	end
	return true, result
end

function Binder._bindController(self: any)
	if self._ctlBound or self._destroyed then
		return
	end
	local controller = self._ctx.ShopController
	if controller == false then
		return
	end
	if controller == nil then
		local module = Controllers:FindFirstChild("ShopController")
		if module == nil or not module:IsA("ModuleScript") then
			return -- not in this place (yet): Open tries again
		end
		local ok, result = pcall(require, module)
		if not ok then
			if not self._failed.Controller then
				self._failed.Controller = true
				warn("[ShopPage] ShopController failed to load: " .. tostring(result))
			end
			return
		end
		controller = result
	end
	if type(controller) ~= "table" or type(controller.Bind) ~= "function" then
		return
	end
	self._ctlBound = true
	local ok, result = pcall(controller.Bind, controller, self)
	if not ok then
		warn("[ShopPage] ShopController:Bind failed: " .. tostring(result))
	elseif type(result) == "table" then
		self:SetActions(result)
	end
end

-- CONTRACT §4.2: the actions the binder calls (ShopController:Bind gives them; a missing one is a no-op)
local ACTION_NAMES = { "OnBuy", "OnGift", "OnInspect", "OnPlus", "OnBack", "OnConfirm", "OnGiftSearch", "OnGiftPick", "OnGiftCancel", "OnToastAction" }
ShopPage.Actions = ACTION_NAMES

function Binder.SetActions(self: any, actions: any)
	if type(actions) ~= "table" then
		return
	end
	for _, name in ACTION_NAMES do
		if type(actions[name]) == "function" then
			self._ctl[name] = actions[name]
		end
	end
end

-- runs `fn` when the clock reaches `when` (Step order; Open / close / Destroy drop what is left)
function Binder._at(self: any, when: number, fn: () -> ())
	table.insert(self._due, { At = when, Fn = fn })
end

function Binder._runDue(self: any, t: number)
	local due = self._due
	if #due == 0 then
		return
	end
	local ready = {}
	local i = 1
	while i <= #due do
		if due[i].At <= t then
			table.insert(ready, table.remove(due, i))
		else
			i += 1
		end
	end
	table.sort(ready, function(a: any, b: any): boolean
		return a.At < b.At
	end)
	for _, item in ready do
		local ok, problem = pcall(item.Fn)
		if not ok then
			warn("[ShopPage] a timed step failed: " .. tostring(problem))
		end
	end
end
