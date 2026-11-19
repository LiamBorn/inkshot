local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Lobby.GamemodesMinimal.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2880579065 or #src ~= 32976 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\t\tt.expect({ a.Key, a.Primary, a.PrimaryKind }).toEqual({ \"Locked\", \"Locked \" .. DOT .. \" level 100\", \"Disabled\" })", "\t\t\t-- (2026-11-13, overnight decision) the level is RankedConfig.AntiFarm.MinLevel's (was 100)\n\t\t\tlocal rankedLevel = (require(ReplicatedStorage.Shared.Config.RankedConfig) :: any).AntiFarm.MinLevel\n\t\t\tt.expect(Model.Minimal.RankedLevel).toBe(rankedLevel)\n\t\t\tt.expect({ a.Key, a.Primary, a.PrimaryKind }).toEqual({ \"Locked\", \"Locked \" .. DOT .. \" level \" .. rankedLevel, \"Disabled\" })" })
table.insert(H, { "\t\t\tlocal line, frac = Model.levelLine(23)\n\t\t\tt.expect(line).toBe(\"You're level 23 \" .. DOT .. \" 77 levels to go\")\n\t\t\tt.expect(frac).toBeCloseTo(0.23, 1e-6)\n\t\t\tt.expect((Model.levelLine(99))).toBe(\"You're level 99 \" .. DOT .. \" 1 level to go\")\n\t\t\tt.expect(select(2, Model.levelLine(150))).toBe(1)", "\t\t\t-- (2026-11-13, overnight decision) relative to RankedConfig.AntiFarm.MinLevel (was a copied 100)\n\t\t\tlocal need = Model.Minimal.RankedLevel\n\t\t\tlocal line, frac = Model.levelLine(need - 2)\n\t\t\tt.expect(line).toBe((\"You're level %d \" .. DOT .. \" 2 levels to go\"):format(need - 2))\n\t\t\tt.expect(frac).toBeCloseTo((need - 2) / need, 1e-6)\n\t\t\tt.expect((Model.levelLine(need - 1))).toBe((\"You're level %d \" .. DOT .. \" 1 level to go\"):format(need - 1))\n\t\t\tt.expect((Model.levelLine(need + 18))).toBe((\"You're level %d \" .. DOT .. \" Ranked opens soon\"):format(need + 18))\n\t\t\tt.expect(select(2, Model.levelLine(need + 50))).toBe(1)" })
table.insert(H, { "\t\t\tt.expect(v.Body.LockSub).toBe(\"You're level 23 \" .. DOT .. \" 77 levels to go\")\n\t\t\tt.expect(v.Action.Primary).toBe(\"Locked \" .. DOT .. \" level 100\")", "\t\t\tt.expect(v.Body.LockSub).toBe((Model.levelLine(23))) -- (2026-11-13, overnight decision) the level owner's line\n\t\t\tt.expect(v.Action.Primary).toBe(\"Locked \" .. DOT .. \" level \" .. Model.Minimal.RankedLevel)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 394589777 or #src ~= 33632 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2880579065 -> 394589777 live=%d bytes=%d", PATH, sum(now), #now)
