local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function tabs(block)
	local out = {}
	for _, line in string.split(block, "\n") do
		local stripped = string.gsub(line, "^ +", "")
		local spaces = #line - #stripped
		table.insert(out, string.rep("\t", spaces // 4) .. string.rep(" ", spaces % 4) .. stripped)
	end
	return table.concat(out, "\n")
end
local src = tabs([==[--!strict
--[[
    Audit/Gameplay/LoaderStartErrors (audit 2026-11-12, client_gameplay#11; reference/audit_cleanup/audit-gameplay/
    CHANGES.md) One unit whose Start threw (or yielded) stopped every later unit of the client's boot. Pins:
      * ContinueOnStartError: the failing unit is listed in report.StartErrors and logged (Warn); later units still start
      * without it (the server's boot) a failing Start still raises and nothing after it starts
      * require / Init failures stay fail fast with the option on
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Loader = require(ReplicatedStorage.Shared.Core.Loader) :: any

-- Three units A -> B -> C (B depends on A, C on B); `broken` names the unit whose `phase` throws ("yield": it yields).
local function units(broken: string?, phase: string?, how: string?): ({ any }, { string })
    local started: { string } = {}
    local list = {}
    for index, name in { "AuditA", "AuditB", "AuditC" } do
        local unit: { [string]: any } = { Name = name, Dependencies = if index > 1 then { "Audit" .. string.char(64 + index - 1) } else {} }
        unit.Init = function()
            if name == broken and phase == "Init" then
                error(name .. " Init broke")
            end
        end
        unit.Start = function()
            if name == broken and phase == "Start" then
                if how == "yield" then
                    task.wait()
                else
                    error(name .. " Start broke")
                end
            end
            table.insert(started, name)
        end
        table.insert(list, unit)
    end
    return list, started
end

return function(t: TestKit.Context)
    t.describe("Audit: the client's boot goes on past a failing Start (client_gameplay#11)", function()
        t.it("ContinueOnStartError lists and logs the failing unit; the later units still start", function()
            for _, how in { "throw", "yield" } do
                local list, started = units("AuditB", "Start", how)
                local warnings: { string } = {}
                local report = Loader.Load({
                    Context = "AuditSpec",
                    Units = list,
                    Quiet = true,
                    ContinueOnStartError = true,
                    Logger = function(level: string, message: string)
                        if level == "Warn" then
                            table.insert(warnings, message)
                        end
                    end,
                })
                t.expect(table.concat(started, ",")).toBe("AuditA,AuditC")
                t.expect(#report.StartErrors).toBe(1)
                t.expect(report.StartErrors[1]).toBe("AuditB")
                t.expect(#warnings).toBe(1)
                t.expect(string.find(warnings[1], "AuditB:Start()", 1, true) ~= nil).toBe(true)
            end
        end)

        t.it("without the option a failing Start still raises and nothing after it starts", function()
            local list, started = units("AuditB", "Start", "throw")
            local ok, problem = pcall(Loader.Load, { Context = "AuditSpec", Units = list, Quiet = true })
            t.expect(ok).toBe(false)
            t.expect(string.find(tostring(problem), "AuditB:Start()", 1, true) ~= nil).toBe(true)
            t.expect(table.concat(started, ",")).toBe("AuditA")
        end)

        t.it("an Init failure stays fail fast with the option on; a clean boot has no StartErrors", function()
            local list, started = units("AuditB", "Init", nil)
            local ok = pcall(Loader.Load, { Context = "AuditSpec", Units = list, Quiet = true, ContinueOnStartError = true })
            t.expect(ok).toBe(false)
            t.expect(#started).toBe(0)
            local clean, cleanStarted = units(nil, nil, nil)
            local report = Loader.Load({ Context = "AuditSpec", Units = clean, Quiet = true, ContinueOnStartError = true })
            t.expect(#report.StartErrors).toBe(0)
            t.expect(table.concat(cleanStarted, ",")).toBe("AuditA,AuditB,AuditC")
        end)
    end)
end
]==])
if sum(src) ~= 1405256948 then return "MISMATCH " .. sum(src) .. " " .. #src end
assert(loadstring(src), "does not compile")
local gameplay = game.ServerStorage.Tests.Audit.Gameplay
local name = "LoaderStartErrors.spec"
assert(gameplay:FindFirstChild(name) == nil, "exists already")
local m = Instance.new("ModuleScript")
m.Name = name
m.Archivable = true
m.Source = src
m.Parent = gameplay
return "OK " .. m:GetFullName() .. " " .. sum(m.Source) .. " (" .. #m.Source .. " B)"
