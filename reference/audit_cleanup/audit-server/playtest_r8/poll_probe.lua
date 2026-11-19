local s = game:GetService("ServerScriptService"):FindFirstChild("AuditServerR8Probe")
if s == nil then return "no probe" end
local out = {}
for k, v in s:GetAttributes() do
	local text = tostring(v)
	if string.sub(k, 1, 2) == "R_" then text = #text .. " chars" end
	table.insert(out, k .. "=" .. text)
end
table.sort(out)
return table.concat(out, "\n")
