# EquipController: client_ui_meta#10 a refusal that lands after the lock (the frame already closed) is said on the HUD's
# notice pill with the error sound; client_ui_meta#12 the spawn waits (at most SpawnWait s) for a rate-limited equip /
# save still pending, so the picks go before the deploy.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController"
HUNKS = [
    (
        """EquipController.AutoDeployDelay = 0.6 -- (2026-10-17, LoadoutSelect D4 A) the join screen deploys this long after its last pick
""",
        """EquipController.AutoDeployDelay = 0.6 -- (2026-10-17, LoadoutSelect D4 A) the join screen deploys this long after its last pick
-- (2026-11-12, audit client_ui_meta#12) the most a spawn waits for picks still held by the rate limits (they go first)
EquipController.SpawnWait = 2
""",
    ),
    (
        """        finishClose(s)
        if reason == "Spawn" and s.Actions ~= nil and s.Actions.Spawn ~= nil then
            task.spawn(s.Actions.Spawn :: () -> ())
        end
        return
    end""",
        """        finishClose(s)
        if reason == "Spawn" and s.Actions ~= nil and s.Actions.Spawn ~= nil then
            spawnAfterSends(out, s.Actions.Spawn :: () -> ()) -- (audit client_ui_meta#12)
        end
        return
    end""",
    ),
    (
        """    finishClose(s)
    if reason == "Spawn" and s.Actions ~= nil and s.Actions.Spawn ~= nil then
        task.spawn(s.Actions.Spawn :: () -> ())
    end
end""",
        """    finishClose(s)
    if reason == "Spawn" and s.Actions ~= nil and s.Actions.Spawn ~= nil then
        spawnAfterSends(out, s.Actions.Spawn :: () -> ()) -- (audit client_ui_meta#12)
    end
end""",
    ),
    (
        """lock = function(reason: string)""",
        """-- (2026-11-12, audit client_ui_meta#12) the deploy goes once the picks have left: a player who picks faster than the
-- rate limits had the equip sent after the deploy (the server spawned the previous loadout). onStep keeps sending as
-- the buckets refill; at most SpawnWait s.
local function spawnAfterSends(out: EquipSender.Sender?, spawn: () -> ())
    task.spawn(function()
        local until_ = now() + EquipController.SpawnWait
        while out ~= nil and out:Pending() > 0 and now() < until_ do
            task.wait()
        end
        spawn()
    end)
end

lock = function(reason: string)""",
    ),
    (
        """        UiFx.PlaySound(UiFx.Sounds.Error)
    end
end

------------------------------------------------------------------------------------------------
-- Dev bridge (Studio)""",
        """        UiFx.PlaySound(UiFx.Sounds.Error)
    else
        -- (2026-11-12, audit client_ui_meta#10) the refusal came after the lock (the frame had already closed, so the
        -- player spawned with another loadout than the one on screen, unwarned): the HUD's notice pill says so
        local okUi, ui = pcall(function(): any
            return require(Controllers:FindFirstChild("UIController") :: ModuleScript)
        end)
        if okUi and type(ui) == "table" and type(ui.ShowCallout) == "function" then
            pcall(ui.ShowCallout, ui, "Toast", {
                Text = if info.Action == "Equip" then "Loadout not applied - you spawn with your saved one" else "Loadout not saved",
            })
        end
        UiFx.PlaySound(UiFx.Sounds.Error)
    end
end

------------------------------------------------------------------------------------------------
-- Dev bridge (Studio)""",
    ),
]
