# client_ui_lobby#43 (the lazy part), GamemodesController: only a module that loaded is cached; a missing / failing one
# is looked for again after 2 s (one early failure turned queueing off until rejoin).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController"
HUNKS = [
    (
        """local modules: { [string]: any } = {}
local looked: { [string]: boolean } = {}

local function lazy(key: string, find: () -> Instance?): any
    if looked[key] then
        return modules[key]
    end
    looked[key] = true
    local ok, module = pcall(find)
    if ok and module ~= nil and module:IsA("ModuleScript") then
        local loaded, result = pcall(require, module)
        if loaded then
            modules[key] = result
        end
    end
    return modules[key]
end""",
        """local modules: { [string]: any } = {}
local looked: { [string]: boolean } = {}
local lookAgainAt: { [string]: number } = {} -- (audit client_ui_lobby#43) a failed lookup's next try

local function lazy(key: string, find: () -> Instance?): any
    if looked[key] then
        return modules[key]
    end
    -- (2026-11-12, audit client_ui_lobby#43) only a success is cached: a module missing early (or failing to load) is
    -- looked for again 2 s later (one early failure used to turn queueing off until rejoin)
    if os.clock() < (lookAgainAt[key] or -math.huge) then
        return nil
    end
    local ok, module = pcall(find)
    if ok and module ~= nil and module:IsA("ModuleScript") then
        local loaded, result = pcall(require, module)
        if loaded then
            modules[key] = result
            looked[key] = true
            return result
        end
    end
    lookAgainAt[key] = os.clock() + 2
    return nil
end""",
    ),
]
