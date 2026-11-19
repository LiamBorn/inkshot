local P = game:GetService("Players").LocalPlayer
local Http = game:GetService("HttpService")
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local K = {}
K.UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
K.W = CC:WaitForChild("WeaponController", 10):WaitForChild("DevBridge", 10)
K.SS = CC:WaitForChild("SubSpecialController", 10):WaitForChild("DevBridge", 10)
function K.clean(v, d)
	d = d or 0
	local t = typeof(v)
	if t == "number" then return if v ~= v or math.abs(v) == math.huge then tostring(v) else math.round(v * 1000) / 1000 end
	if v == nil or t == "string" or t == "boolean" then return v end
	if t == "Vector2" then return { math.round(v.X * 10) / 10, math.round(v.Y * 10) / 10 } end
	if t == "Color3" then return "#" .. v:ToHex() end
	if t ~= "table" then return tostring(v) end
	if d > 5 then return "..." end
	local arr = true
	for k in v do
		if type(k) ~= "number" then arr = false break end
	end
	local o = {}
	for k, x in v do o[if arr then k else tostring(k)] = K.clean(x, d + 1) end
	return o
end
function K.J(v) local ok, s = pcall(Http.JSONEncode, Http, K.clean(v)) return if ok then s else "JSON error " .. tostring(s) end
function K.I() local ok, v = pcall(K.UI.Invoke, K.UI, "Inspect") return if ok then v else nil end
function K.hud() local i = K.I() return i and i.GameplayNew end
function K.x() local i = K.I() return i and i.Gameplay and i.Gameplay.Crosshair end
function K.errors() local i = K.I() local e = i and i.Errors or {} local o = {} for k = math.max(1, #e - 4), #e do table.insert(o, e[k]) end return #e, o end
_G.STRIP = K
return "K1 installed: UI " .. tostring(K.UI ~= nil) .. ", Weapon " .. tostring(K.W ~= nil) .. ", SubSpecial " .. tostring(K.SS ~= nil)

