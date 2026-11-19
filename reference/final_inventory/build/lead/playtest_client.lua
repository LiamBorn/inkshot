-- FinalInventory lead: live playtest helpers for the CLIENT execute_luau VM (Play mode). Paste once after
-- playtest_ready; the helpers live in _G.PT and persist between calls (the client VM can't require / loadstring).
-- PT.inv / PT.lobby / PT.admin(cmd, arg)   the DevBridges
-- PT.S()                                   one-line summary of the Inventory (binder Inspect via the controller)
-- PT.watch(seconds, step, fn?)             logs every change of PT.S() (and fn()'s string) against t0; returns lines
-- PT.J(v)                                  compact, depth-limited dump of any value
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local PS = player:WaitForChild("PlayerScripts")

local PT = {}
local function bridgeOf(name: string): BindableFunction?
	local c = PS:FindFirstChild(name, true)
	local b = c and c:FindFirstChild("DevBridge")
	return if b ~= nil and b:IsA("BindableFunction") then b else nil
end
function PT.inv(cmd, arg)
	return (bridgeOf("InventoryController") :: any):Invoke(cmd, arg)
end
function PT.lobby(cmd, arg)
	return (bridgeOf("LobbyController") :: any):Invoke(cmd, arg)
end
function PT.admin(cmd, arg)
	return (bridgeOf("AdminController") :: any):Invoke(cmd, arg)
end

function PT.J(v: any, depth: number?): string
	local d = depth or 0
	local t = typeof(v)
	if t == "table" then
		if d >= 4 then
			return "{…}"
		end
		local parts = {}
		local n = 0
		local isList = #v > 0
		for k, x in v do
			n += 1
			if n > 24 then
				table.insert(parts, "…")
				break
			end
			if isList and type(k) == "number" then
				table.insert(parts, PT.J(x, d + 1))
			else
				table.insert(parts, tostring(k) .. "=" .. PT.J(x, d + 1))
			end
		end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif t == "string" then
		return if #v > 60 then string.sub(v, 1, 60) .. "…" else v
	elseif t == "number" then
		return if v == math.floor(v) then tostring(v) else string.format("%.2f", v)
	elseif t == "Instance" then
		return v.Name
	else
		return tostring(v)
	end
end

-- the binder's Inspect, wherever the controller's Inspect puts it
function PT.B(): any
	local ok, st = pcall(PT.inv, "State")
	if not ok or type(st) ~= "table" then
		return nil, st
	end
	return st.Binder or st.View or st, st
end

function PT.S(): string
	local b, st = PT.B()
	if type(b) ~= "table" then
		return "no state: " .. tostring(st)
	end
	local cards = {}
	for _, c in b.Cards or {} do
		table.insert(cards, string.format("%s%s%s", tostring(c.Id), tostring(c.Count or ""), if c.Selected then "*" else ""))
	end
	local pop = b.Popup or {}
	local amts = {}
	for _, a in pop.Amounts or {} do
		table.insert(amts, tostring(a.Text) .. (if a.Selected then "*" else "") .. (if a.Waiting then "~" else ""))
	end
	local gui = pg:FindFirstChild("InventoryScreen")
	return string.format(
		"shown=%s design=%s dev=%s/%s mode=%s | cards[%s] | pop open=%s item=%s owned=%s amts[%s] list=%s desc=%s notice=%s | coins=%s | moment=%s focus=%s busy=%s",
		tostring(gui and gui.Enabled),
		tostring(b.Design),
		tostring(b.Device),
		tostring(b.Input),
		tostring(b.Mode),
		table.concat(cards, " "),
		tostring(pop.Open),
		tostring(pop.Item),
		tostring(pop.Owned),
		table.concat(amts, " "),
		tostring(pop.Contents),
		if pop.Desc then PT.J(pop.Desc) else "-",
		tostring(pop.Notice),
		tostring(b.Coins),
		tostring(b.Moment),
		tostring(b.Focus),
		tostring(b.Busy)
	)
end

function PT.watch(seconds: number, step: number?, extra: (() -> string)?): string
	local t0 = os.clock()
	local last, lastX = nil, nil
	local out = {}
	while os.clock() - t0 < seconds do
		local s = PT.S()
		local x = if extra ~= nil then extra() else nil
		if s ~= last or x ~= lastX then
			table.insert(out, string.format("%5.2f  %s%s", os.clock() - t0, s, if x ~= nil then "  || " .. x else ""))
			last, lastX = s, x
		end
		task.wait(step or 0.25)
	end
	return table.concat(out, "\n")
end

-- which screens are up (UiScreens shows / hides ScreenGuis by Enabled)
function PT.screens(): string
	local up = {}
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g.Name:find("Screen") then
			table.insert(up, g.Name)
		end
	end
	table.sort(up)
	return table.concat(up, ",")
end

_G.PT = PT
return "PT installed: " .. PT.S()
