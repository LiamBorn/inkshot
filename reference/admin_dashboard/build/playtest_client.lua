-- Admin dashboard playtest driver (Client datamodel). Arg: a JSON list of steps:
--   {"Open"} {"Close"} {"Page": "Match"} {"Press": [page, title, what, index?]} {"Pick": [page, title, label]}
--   {"Value": [page, title, value]} {"Wait": seconds} {"State": true}
-- Returns the bridge state after the steps plus the local player's Admin* attributes.
local stepsJson = ...
local H = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local ctrl = P.PlayerScripts:FindFirstChild("AdminDashboardController", true)
local bridge = ctrl and ctrl:FindFirstChild("DevBridge")
if not bridge then
	return "no DevBridge (controller=" .. tostring(ctrl ~= nil) .. ", IsAdmin=" .. tostring(P:GetAttribute("IsAdmin")) .. ")"
end
local log = {}
for _, s in H:JSONDecode(stepsJson or "[]") do
	local ok, err = pcall(function()
		if s.Open then bridge:Invoke("Open")
		elseif s.Close then bridge:Invoke("Close")
		elseif s.Page then bridge:Invoke("Page", s.Page)
		elseif s.Press then bridge:Invoke("Press", { Page = s.Press[1], Title = s.Press[2], What = s.Press[3], Index = s.Press[4] })
		elseif s.Pick then bridge:Invoke("Pick", { Page = s.Pick[1], Title = s.Pick[2], Label = s.Pick[3] })
		elseif s.Value then bridge:Invoke("Value", { Page = s.Value[1], Title = s.Value[2], Value = s.Value[3] })
		elseif s.Wait then task.wait(s.Wait)
		end
	end)
	if not ok then table.insert(log, "step error: " .. tostring(err)) end
end
local st = bridge:Invoke("State")
local attrs = {}
for k, v in P:GetAttributes() do
	if string.sub(k, 1, 5) == "Admin" or k == "IsAdmin" or k == "Deployed" or k == "CombatantId" then
		attrs[k] = v
	end
end
st.Attributes = attrs
st.Log = log
local view = st.View
if view then
	local rows = {}
	for _, r in view.Rows or {} do
		table.insert(rows, string.format("%s=%s%s", r.Title, tostring(if r.Kind == "Toggle" then r.On else (r.Label or r.Value)), r.Pending and "(…)" or ""))
	end
	view.Rows = table.concat(rows, "; ")
end
return H:JSONEncode(st)
