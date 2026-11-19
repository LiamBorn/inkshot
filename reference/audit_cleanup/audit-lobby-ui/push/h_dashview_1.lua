local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashView"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1817515672 or #src ~= 54762 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tfor _, row in page.Rows do\n\t\tif row.Store and row.StoreDefault ~= nil then", "\tfor _, row in page.Rows do\n\t\t-- (2026-11-12, audit client_ui_meta#3, decision D3) the crate rig is a Studio test tool: no row for it in a live\n\t\t-- game (the server refuses craterig outside Studio as well)\n\t\tif type(row.Send) == \"table\" and row.Send[1] == \"craterig\" and not game:GetService(\"RunService\"):IsStudio() then\n\t\t\tcontinue\n\t\tend\n\t\tif row.Store and row.StoreDefault ~= nil then" })
table.insert(H, { "\tself.Drag = nil\n\tif math.abs(d.Rv.Value - d.From) > 1e-6 then\n\t\trv_send(self, d.Rv, \"Value\", d.Rv.Value)\n\tend", "\tself.Drag = nil\n\tif math.abs(d.Rv.Value - d.From) > 1e-6 then\n\t\td.Rv.Optimistic = self.T -- (2026-11-12, audit client_ui_meta#19) kept until the server has it (as toggles)\n\t\trv_send(self, d.Rv, \"Value\", d.Rv.Value)\n\tend" })
table.insert(H, { "\t\t\tif math.abs(v - rv.Value) > 1e-6 then\n\t\t\t\trv.Value = v\n\t\t\t\trv.StepAt = self.T\n\t\t\t\trv.StepToken = (rv.StepToken or 0) + 1", "\t\t\tif math.abs(v - rv.Value) > 1e-6 then\n\t\t\t\trv.Value = v\n\t\t\t\trv.StepAt = self.T\n\t\t\t\t-- (2026-11-12, audit client_ui_meta#19) the per-frame sync wrote the old value back before the send\n\t\t\t\trv.Optimistic = self.T\n\t\t\t\trv.StepToken = (rv.StepToken or 0) + 1" })
table.insert(H, { "\telseif kind == \"Slider\" then\n\t\tif rv.SendAfter and t >= rv.SendAfter.At then\n\t\t\tlocal s2 = rv.SendAfter\n\t\t\trv.SendAfter = nil\n\t\t\tif s2.Token == rv.StepToken then\n\t\t\t\trv_send(self, rv, \"Value\", rv.Value)\n\t\t\tend", "\telseif kind == \"Slider\" then\n\t\tif rv.SendAfter and t >= rv.SendAfter.At then\n\t\t\tlocal s2 = rv.SendAfter\n\t\t\trv.SendAfter = nil\n\t\t\tif s2.Token == rv.StepToken then\n\t\t\t\trv.Optimistic = self.T -- (audit client_ui_meta#19) from the send on, until the server answers\n\t\t\t\trv_send(self, rv, \"Value\", rv.Value)\n\t\t\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2901984627 or #src ~= 55415 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1817515672 -> 2901984627 live=%d bytes=%d", PATH, sum(now), #now)
