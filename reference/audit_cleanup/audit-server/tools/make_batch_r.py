#!/usr/bin/env python3
"""Rules + scale batches (RULES_AND_SCALE.md, 2026-11-13), same format and checks as make_batch_m.py (its build()).

R1  the team-rule specs: Audit/Server/ServerOnly.spec ("server-only numbers stay on the server") and
    Audit/Server/HooksStudioOnly.spec (server_match#54 pinned)                                   LIVE 04:32Z
R2  update day (+ overnight decision 11): Bootstrap's BindToClose reads Roblox's close reason; on a developer update or
    shutdown every player gets the admin banner (new AdminService/ShutdownNotice) before the services stop
    (DataService:Stop flushes the saves, unchanged); no soft-shutdown teleport (the user's decision)
usage: make_batch_r.py R2 [R3 ...]   (no argument: every batch)
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
src = open(os.path.join(HERE, "make_batch_m.py"), encoding="utf-8").read()
ns: dict = {"__file__": os.path.join(HERE, "make_batch_m.py")}
exec(src[: src.index('\nif __name__ == "__main__":')], ns)
build = ns["build"]
from r_specs import HOOKS_SPEC, SERVER_ONLY_SPEC  # noqa: E402

T = "ServerStorage.Tests."

BATCHES = [
    ("R1", "staged_r1", "batch_R1_rules.lua", [], [
        (T + "Audit.Server", "ServerOnly.spec", SERVER_ONLY_SPEC),
        (T + "Audit.Server", "HooksStudioOnly.spec", HOOKS_SPEC),
    ], []),
]

S = "ServerScriptService.Server.Services."

SHUTDOWN_NOTICE = """--!strict
--[[
⇥ShutdownNotice — (audit 2026-11-13, rules + scale "Update day" / overnight decision 11) what a closing server tells its
⇥players. Bootstrap's BindToClose passes Roblox's close reason here: on a developer update or a developer shutdown every
⇥player gets the admin banner (Notify "AdminAnnouncement", the path the admin `shutdown` command uses) before the
⇥services stop; DataService:Stop then flushes the saves as before. Other reasons (empty server, Roblox's own) say nothing.
⇥No soft-shutdown teleport: that is a decision for the user.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminProtocol = require(ReplicatedStorage.Shared.Admin.AdminProtocol)

local ShutdownNotice = {}

ShutdownNotice.From = "INKSHOT"
ShutdownNotice.Texts = table.freeze({
⇥DeveloperUpdate = "Server restarting for an update. Your progress is being saved.",
⇥DeveloperShutdown = "Server shutting down. Your progress is being saved.",
})

-- The close reason's name ("Unknown" when the runtime passes none).
function ShutdownNotice.reasonName(reason: any): string
⇥return if typeof(reason) == "EnumItem" then reason.Name else "Unknown"
end

-- The Notify payload for a close reason, or nil when the players are not told.
function ShutdownNotice.payload(reason: any): { [string]: any }?
⇥local name = ShutdownNotice.reasonName(reason)
⇥local text = ShutdownNotice.Texts[name]
⇥if text == nil then
⇥⇥return nil
⇥end
⇥return {
⇥⇥Kind = AdminProtocol.Notify.Announcement,
⇥⇥Text = text,
⇥⇥Data = { From = ShutdownNotice.From, Shutdown = true, Reason = name },
⇥}
end

return table.freeze(ShutdownNotice)
"""

SHUTDOWN_SPEC = """--!strict
-- Audit/Server (2026-11-13) update day (RULES_AND_SCALE.md, decision 11): on a developer update or shutdown the closing
-- server tells every player through the admin banner before its services stop; other close reasons say nothing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AdminProtocol = require(ReplicatedStorage.Shared.Admin.AdminProtocol)
local ShutdownNotice = require(ServerScriptService.Server.Services.AdminService.ShutdownNotice)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local TOLD = { DeveloperUpdate = true, DeveloperShutdown = true }

return function(t: TestKit.Context)
⇥t.describe("update day notice (rules + scale)", function()
⇥⇥t.it("Roblox's close reasons include the two this reacts to", function()
⇥⇥⇥local names = {}
⇥⇥⇥for _, item in (Enum :: any).CloseReason:GetEnumItems() do
⇥⇥⇥⇥names[item.Name] = item
⇥⇥⇥end
⇥⇥⇥t.expect(names.DeveloperUpdate ~= nil).toBe(true)
⇥⇥⇥t.expect(names.DeveloperShutdown ~= nil).toBe(true)
⇥⇥end)

⇥⇥t.it("a developer update or shutdown gives the banner payload; every other reason gives nothing", function()
⇥⇥⇥for _, item in (Enum :: any).CloseReason:GetEnumItems() do
⇥⇥⇥⇥local notice = ShutdownNotice.payload(item)
⇥⇥⇥⇥if TOLD[item.Name] then
⇥⇥⇥⇥⇥t.expect(notice ~= nil).toBe(true)
⇥⇥⇥⇥⇥local payload = notice :: any
⇥⇥⇥⇥⇥t.expect(payload.Kind).toBe(AdminProtocol.Notify.Announcement)
⇥⇥⇥⇥⇥t.expect(payload.Text).toBe(ShutdownNotice.Texts[item.Name])
⇥⇥⇥⇥⇥t.expect(payload.Data.From).toBe(ShutdownNotice.From)
⇥⇥⇥⇥⇥t.expect(payload.Data.Shutdown).toBe(true)
⇥⇥⇥⇥⇥t.expect(payload.Data.Reason).toBe(item.Name)
⇥⇥⇥⇥else
⇥⇥⇥⇥⇥t.expect(notice).toBeNil()
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(ShutdownNotice.payload(nil)).toBeNil()
⇥⇥⇥t.expect(ShutdownNotice.reasonName(nil)).toBe("Unknown")
⇥⇥end)

⇥⇥t.it("Bootstrap's BindToClose sends it before the services stop", function()
⇥⇥⇥local ok, source = pcall(function()
⇥⇥⇥⇥return (ServerScriptService.Server.Bootstrap :: any).Source
⇥⇥⇥end)
⇥⇥⇥if not ok or type(source) ~= "string" then
⇥⇥⇥⇥return -- Source is readable only from a plugin / command-bar context
⇥⇥⇥end
⇥⇥⇥local notice = string.find(source, "AdminService.ShutdownNotice).payload(reason)", 1, true)
⇥⇥⇥local stop = string.find(source, "Loader.Stop(report, loaderLogger)", 1, true)
⇥⇥⇥t.expect(notice ~= nil and stop ~= nil and notice < stop).toBe(true)
⇥⇥end)
⇥end)
end
"""

BATCHES.append(("R2", "staged_r2", "batch_R2_update_day.lua", [
    ("ServerScriptService.Server.Bootstrap", "after", [
        ("game:BindToClose(function()\n⇥Loader.Stop(report, loaderLogger)\nend)",
         "game:BindToClose(function(reason: any)\n"
         "⇥-- (audit 2026-11-13, rules + scale / decision 11) update day: on a developer update or shutdown every player first gets\n"
         "⇥-- the admin banner (AdminService/ShutdownNotice); then the services stop and DataService:Stop flushes the saves.\n"
         "⇥pcall(function()\n"
         "⇥⇥local notice = require(serverRoot.Services.AdminService.ShutdownNotice).payload(reason)\n"
         "⇥⇥if notice ~= nil then\n"
         "⇥⇥⇥Net.Server.FireAll(\"Notify\", notice)\n"
         "⇥⇥end\n"
         "⇥end)\n"
         "⇥Loader.Stop(report, loaderLogger)\nend)"),
    ]),
], [
    (S + "AdminService", "ShutdownNotice", SHUTDOWN_NOTICE),
    (T + "Audit.Server", "ShutdownNotice.spec", SHUTDOWN_SPEC),
], []))

if __name__ == "__main__":
    wanted = set(sys.argv[1:])
    for batch in BATCHES:
        if not wanted or batch[0] in wanted:
            build(*batch)
