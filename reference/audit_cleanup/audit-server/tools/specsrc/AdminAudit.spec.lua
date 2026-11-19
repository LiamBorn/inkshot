--!strict
-- Audit/Server (2026-11-12) D3 / server_meta#11: the admin audit is durable. Every entry (a command that ran, or one
-- refused before it ran) waits in the buffer's pending list until AdminService writes it to the profile store in batches
-- (DataService:AppendAdminAudit -> ProfileManager:AppendLogAsync, key DataConfig.AdminAuditPrefix .. the UTC date, the
-- newest AdminAuditKeep kept); a failed write puts the entries back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Admin = ServerScriptService.Server.Services.AdminService
local AdminService = require(Admin) :: any
local Audit = require(Admin.Audit) :: any
local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig) :: any
local MockDataStore = require(ServerScriptService.Server.Services.DataService.MockDataStore)
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ADMIN, GUEST = 1001, 2001
local KEY = "AdminAudit_2026-11-12"
local QUIET = { Debug = function() end, Info = function() end, Warn = function() end, Error = function() end }

local function entry(n: number): any
⇥return {
⇥⇥At = n,
⇥⇥UserId = ADMIN,
⇥⇥Name = "Boss",
⇥⇥Command = "give",
⇥⇥Args = { "Guest", "coins", tostring(n) },
⇥⇥Ok = true,
⇥⇥Text = "ok",
⇥⇥DryRun = false,
⇥}
end

local function sharedModule(name: string): any
⇥local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
⇥local module = if folder then folder:FindFirstChild(name) else nil
⇥if module == nil then
⇥⇥return nil
⇥end
⇥local ok, value = pcall(require, module)
⇥return if ok then value else nil
end

local function fakePlayer(userId: number, name: string): any
⇥local attributes: { [string]: any } = { Deployed = true }
⇥return {
⇥⇥Name = name,
⇥⇥DisplayName = name,
⇥⇥UserId = userId,
⇥⇥GetAttribute = function(_self: any, key: string): any
⇥⇥⇥return attributes[key]
⇥⇥end,
⇥⇥SetAttribute = function(_self: any, key: string, value: any)
⇥⇥⇥attributes[key] = value
⇥⇥end,
⇥}
end

-- An isolated runtime with one test command ("poke") and one admin.
local function runtime(): (any, any)
⇥local admin = fakePlayer(ADMIN, "Boss")
⇥local rt = AdminService.new({
⇥⇥Admins = { ADMIN },
⇥⇥Commands = {
⇥⇥⇥{
⇥⇥⇥⇥Name = "poke",
⇥⇥⇥⇥Group = "Players",
⇥⇥⇥⇥Description = "test command poke",
⇥⇥⇥⇥Args = {},
⇥⇥⇥⇥Run = function(ctx: any): any
⇥⇥⇥⇥⇥return ctx.Ok("ran poke")
⇥⇥⇥⇥end,
⇥⇥⇥},
⇥⇥},
⇥⇥ArgTypes = sharedModule("ArgTypes"),
⇥⇥ArgWalk = sharedModule("ArgWalk"),
⇥⇥Services = {
⇥⇥⇥CharacterService = {
⇥⇥⇥⇥GetCombatantByPlayer = function(): any
⇥⇥⇥⇥⇥return nil
⇥⇥⇥⇥end,
⇥⇥⇥},
⇥⇥⇥MatchService = {
⇥⇥⇥⇥GetMatchSettings = function(_self: any): any
⇥⇥⇥⇥⇥return { Ranked = false }
⇥⇥⇥⇥end,
⇥⇥⇥},
⇥⇥},
⇥⇥Actions = false,
⇥⇥Logger = QUIET,
⇥⇥Warn = function(_message: string) end,
⇥⇥Effects = {
⇥⇥⇥IsStudio = function(): boolean
⇥⇥⇥⇥return true
⇥⇥⇥end,
⇥⇥⇥Now = function(): number
⇥⇥⇥⇥return 5000
⇥⇥⇥end,
⇥⇥⇥Fire = function(_target: any, _payload: any) end,
⇥⇥⇥FireAll = function(_payload: any) end,
⇥⇥⇥GetEnv = function(caller: any): { [string]: any }
⇥⇥⇥⇥return { Caller = caller, Players = { admin }, Teams = {}, Bots = {} }
⇥⇥⇥end,
⇥⇥},
⇥})
⇥return rt, admin
end

return function(t: TestKit.Context)
⇥t.describe("the audit buffer's pending list", function()
⇥⇥t.it("keeps every entry until it is taken, oldest first; a failed write puts them back; Clear keeps them", function()
⇥⇥⇥local buffer = Audit.new(2)
⇥⇥⇥buffer:Add(entry(1))
⇥⇥⇥buffer:Add(entry(2))
⇥⇥⇥buffer:Add(entry(3))
⇥⇥⇥t.expect(buffer:Count()).toBe(2) -- the on-server list is unchanged (newest 2)
⇥⇥⇥local first = buffer:TakePending(2)
⇥⇥⇥t.expect(#first).toBe(2)
⇥⇥⇥t.expect(first[1].At).toBe(1)
⇥⇥⇥t.expect(first[2].At).toBe(2)
⇥⇥⇥buffer:Requeue(first)
⇥⇥⇥buffer:Clear()
⇥⇥⇥local all = buffer:TakePending()
⇥⇥⇥t.expect(#all).toBe(3)
⇥⇥⇥t.expect(all[1].At).toBe(1)
⇥⇥⇥t.expect(all[3].At).toBe(3)
⇥⇥⇥t.expect(#buffer:TakePending()).toBe(0)
⇥⇥end)

⇥⇥t.it("keeps at most 1000 waiting (the oldest go first)", function()
⇥⇥⇥local buffer = Audit.new(10)
⇥⇥⇥for n = 1, 1005 do
⇥⇥⇥⇥buffer:Add(entry(n))
⇥⇥⇥end
⇥⇥⇥local all = buffer:TakePending()
⇥⇥⇥t.expect(#all).toBe(1000)
⇥⇥⇥t.expect(all[1].At).toBe(6)
⇥⇥⇥t.expect(all[1000].At).toBe(1005)
⇥⇥end)
⇥end)

⇥t.describe("refused attempts", function()
⇥⇥t.it("are audited (Refused, not Ok) next to the commands that ran", function()
⇥⇥⇥local rt, admin = runtime()
⇥⇥⇥local guest = fakePlayer(GUEST, "Guest")
⇥⇥⇥t.expect(rt:Dispatch(admin, "poke", {}).Ok).toBe(true)
⇥⇥⇥t.expect(rt:Dispatch(admin, "nosuchcommand", { "x" }).Ok).toBe(false)
⇥⇥⇥t.expect(rt:Dispatch(guest, "poke", {}).Ok).toBe(false) -- not an admin
⇥⇥⇥local list = rt:GetAudit():List(3) -- newest first
⇥⇥⇥t.expect(list[1].Refused).toBe(true)
⇥⇥⇥t.expect(list[1].UserId).toBe(GUEST)
⇥⇥⇥t.expect(list[1].Ok).toBe(false)
⇥⇥⇥t.expect(list[2].Refused).toBe(true)
⇥⇥⇥t.expect(list[2].Command).toBe("nosuchcommand")
⇥⇥⇥t.expect(list[2].UserId).toBe(ADMIN)
⇥⇥⇥t.expect(list[3].Refused).toBeNil()
⇥⇥⇥t.expect(list[3].Ok).toBe(true)
⇥⇥⇥t.expect(list[3].Command).toBe("poke")
⇥⇥⇥t.expect(#rt:GetAudit():TakePending()).toBe(3) -- all three wait for the store
⇥⇥end)
⇥end)

⇥t.describe("the store write", function()
⇥⇥t.it("appends each batch to the day's key and keeps the newest N", function()
⇥⇥⇥t.expect(DataConfig.AdminAuditPrefix).toBe("AdminAudit_")
⇥⇥⇥t.expect(DataConfig.AdminAuditKeep).toBe(2000)
⇥⇥⇥local h = Support.harness({ Store = MockDataStore.new("Audit") })
⇥⇥⇥t.expect((h.Manager :: any):AppendLogAsync(KEY, { entry(1), entry(2), entry(3) }, 4)).toBe(true)
⇥⇥⇥t.expect((h.Manager :: any):AppendLogAsync(KEY, { entry(4), entry(5) }, 4)).toBe(true)
⇥⇥⇥local stored = h.Store:Peek(KEY)
⇥⇥⇥t.expect(#stored).toBe(4)
⇥⇥⇥t.expect(stored[1].At).toBe(2)
⇥⇥⇥t.expect(stored[4].At).toBe(5)
⇥⇥⇥t.expect(stored[4].Args).toEqual({ "Guest", "coins", "5" })
⇥⇥⇥t.expect((h.Manager :: any):AppendLogAsync(KEY, {}, 4)).toBe(true)
⇥⇥end)

⇥⇥t.it("a failed write answers Failed and leaves the stored list as it was", function()
⇥⇥⇥local h = Support.harness({ Store = MockDataStore.new("Audit") })
⇥⇥⇥t.expect((h.Manager :: any):AppendLogAsync(KEY, { entry(1) }, 4)).toBe(true)
⇥⇥⇥h.Store:FailNext(20)
⇥⇥⇥local ok, reason = (h.Manager :: any):AppendLogAsync(KEY, { entry(2) }, 4)
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("Failed")
⇥⇥⇥t.expect(#h.Store:Peek(KEY)).toBe(1)
⇥⇥end)
⇥end)
end
