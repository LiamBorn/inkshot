#!/usr/bin/env python3
"""Writes the Modular window's two read-only helpers (scratchpad):

precheck_m.lua  live checksum of every M / M2 base, the new paths free, the M2 gates, and a live grep of every script for
                (a) callers of the 18 guarded spec hooks outside the files that define them and the specs, and
                (b) readers of the ranked store fields outside RankedConfig / RankedService / the Ranked specs.
                Result: ServerStorage.DevTools attribute AuditServerPreM.
pull_m.lua      prints every changed / new script's live source to the Studio log (tools/unpull.py ASRVPULLM after/).
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"

src = open(os.path.join(HERE, "make_batch_m.py"), encoding="utf-8").read()
ns: dict = {"__file__": os.path.join(HERE, "make_batch_m.py")}
exec(src[: src.index("\ndef build(")], ns)

bases, new_paths = {}, []
for _tag, _stage, _batch, jobs, new_modules, _gates in ns["BATCHES"]:
    for path, _base, hunks in jobs:
        if path not in bases:
            # the first batch that touches a path holds its live base
            import importlib.util  # noqa: F401  (keeps this file standalone)
            raw = open(os.path.join(os.path.dirname(HERE), _base, path + ".lua"), "rb").read()
            h = 0
            for c in raw:
                h = (h * 31 + c) % 4294967296
            bases[path] = h
    new_paths += [f"{parent}.{name}" for parent, name, _s in new_modules]

hooks = ["_SetThrowSequence", "_SetCooldownEnforced", "_SetGrenadeLockedUntil", "_SetDamageSink", "_SetLatencyOverride",
         "_LockAfter", "_SetLockEnforced", "_SetLockedUntil", "_SetUseSequence", "_SetGoal", "_StepMelee",
         "_SetFireSequence", "SetLatencyOverride", "_SetSequence", "_StepInspects", "_SetAmmo"]
S = "ServerScriptService.Server.Services."
hook_homes = [S + n for n in ("BombService", "SpecialService", "BotService", "WeaponService", "ProjectileService")]
ranked_fields = ["StudioStoreName", "StoreName", "StudioKeyPrefix", "KeyPrefix", "StudioStorePrefix", "StorePrefix"]
ranked_homes = ["ReplicatedStorage.Shared.Config.RankedConfig", S + "RankedService"]


def lua_list(items):
    return "{ " + ", ".join(f'"{x}"' for x in items) + " }"


pre = f"""-- audit-server Modular window pre-check (read-only; 2026-11-13). Writes ServerStorage.DevTools.AuditServerPreM.
local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local bases = {{
{chr(10).join(f'	["{p}"] = {s},' for p, s in bases.items())}
}}
local newPaths = {lua_list(new_paths)}
local hooks = {lua_list(hooks)}
local hookHomes = {lua_list(hook_homes)}
local rankedFields = {lua_list(ranked_fields)}
local rankedHomes = {lua_list(ranked_homes)}
local out = {{}}
local bad = 0
for path, want in bases do
	local inst = H.resolve(path)
	local live = if inst ~= nil then H.sum((inst :: any).Source) else nil
	if live ~= want then
		bad += 1
		table.insert(out, string.format("BASE %s live %s want %d", path, tostring(live), want))
	end
end
for _, path in newPaths do
	if H.resolve(path) ~= nil then
		bad += 1
		table.insert(out, "EXISTS " .. path)
	end
end
local mp = H.resolve("ReplicatedStorage.Shared.Modes.MatchPhases") :: any
table.insert(out, "MatchPhases " .. (if mp then tostring(H.sum(mp.Source)) else "missing") .. (if mp and string.find(mp.Source, "function MatchPhases.IsUnderway", 1, true) then " IsUnderway" else " NO IsUnderway"))
local keys = H.resolve("ReplicatedStorage.Shared.Types.Keys") :: any
table.insert(out, "Keys " .. (if keys then tostring(H.sum(keys.Source)) else "missing") .. (if keys and string.find(keys.Source, 'CanPickR15 = "CanPickR15"', 1, true) then " CanPickR15" else " NO CanPickR15"))
local flag = game:GetService("ServerStorage").DevTools
flag:SetAttribute("AuditServerPreM", "running")
task.spawn(function()
	local n = 0
	for _, service in {{ "ReplicatedStorage", "ReplicatedFirst", "StarterPlayer", "StarterGui", "StarterPack", "Workspace", "ServerScriptService", "ServerStorage" }} do
		for _, d in game:GetService(service):GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				n += 1
				local full = d:GetFullName()
				local isTest = string.find(full, "ServerStorage.Tests.", 1, true) == 1
				local stored = string.find(full, "_Rollback", 1, true) ~= nil or string.find(full, "AuditServer", 1, true) ~= nil
				local ok, src = pcall(function()
					return (d :: any).Source
				end)
				if ok and type(src) == "string" and not stored then
					local lineNo = 0
					for line in string.gmatch(src .. "\\n", "([^\\n]*)\\n") do
						lineNo += 1
						local code = string.gsub(line, "%-%-.*$", "")
						if not isTest and table.find(hookHomes, full) == nil then
							for _, hook in hooks do
								if string.find(code, ":" .. hook .. "(", 1, true) or string.find(code, "." .. hook .. "(", 1, true) then
									table.insert(out, string.format("HOOK %s:%d: %s", full, lineNo, string.sub((string.gsub(line, "^%s+", "")), 1, 120)))
								end
							end
						end
						if table.find(rankedHomes, full) == nil and not string.find(full, "Tests.Ranked.", 1, true) then
							for _, field in rankedFields do
								if string.find(code, "%." .. field .. "%f[%W]") then
									table.insert(out, string.format("RANKED %s:%d: %s", full, lineNo, string.sub((string.gsub(line, "^%s+", "")), 1, 120)))
									break
								end
							end
						end
					end
				end
				if n % 40 == 0 then
					task.wait()
				end
			end
		end
	end
	flag:SetAttribute("AuditServerPreM", string.format("done %d scripts, %d base problems\\n%s", n, bad, table.concat(out, "\\n")))
end)
return string.format("started; %d base problems so far", bad)
"""
with open(os.path.join(SCRATCH, "precheck_m.lua"), "w", encoding="utf-8") as f:
    f.write(pre)

changed = list(bases) + new_paths
pull = f"""-- audit-server Modular window: prints the live sources of every changed / new script (tools/unpull.py ASRVPULLM after/).
local TAG = "ASRVPULLM"
local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local paths = {{
{chr(10).join(f'	"{p}",' for p in changed)}
}}
local list, missing = {{}}, {{}}
for _, p in paths do
	local inst = H.resolve(p)
	if inst ~= nil and inst:IsA("LuaSourceContainer") then
		table.insert(list, inst)
	else
		table.insert(missing, p)
	end
end
local function esc(s)
	s = string.gsub(s, "[\\\\|]", function(c)
		return string.format("\\\\x%02X", string.byte(c))
	end)
	s = string.gsub(s, "[^ -~]", function(c)
		return string.format("\\\\x%02X", string.byte(c))
	end)
	return s
end
local flag = game:GetService("ServerStorage").DevTools
flag:SetAttribute("AuditServerPull", TAG .. " running " .. #list)
task.spawn(function()
	local lines = 0
	for id, inst in list do
		local src = (inst :: any).Source
		local chunks, cur = {{}}, ""
		for at = 1, #src, 64 do
			local piece = esc(string.sub(src, at, at + 63))
			if #cur + #piece > 840 then
				table.insert(chunks, cur)
				cur = ""
			end
			cur ..= piece
		end
		if cur ~= "" or #chunks == 0 then
			table.insert(chunks, cur)
		end
		print(string.format("[%s] B %d %d %d %d %s", TAG, id, #chunks, #src, H.sum(src), inst:GetFullName()))
		for i, c in chunks do
			print(string.format("[%s] C %d %d %s|", TAG, id, i, c))
			lines += 1
			if lines % 50 == 0 then
				task.wait()
			end
		end
		task.wait()
	end
	flag:SetAttribute("AuditServerPull", string.format("%s done %d (missing: %s)", TAG, #list, table.concat(missing, ", ")))
end)
return TAG .. " started " .. #list .. " (missing: " .. #missing .. ")"
"""
with open(os.path.join(SCRATCH, "pull_m.lua"), "w", encoding="utf-8") as f:
    f.write(pull)
print(f"precheck_m.lua: {len(bases)} bases, {len(new_paths)} new paths; pull_m.lua: {len(changed)} scripts")
