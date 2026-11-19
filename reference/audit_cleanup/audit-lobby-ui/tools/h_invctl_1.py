# InventoryController (FinalInventory pages' file, its session archived): client_ui_meta#4 an open / a use waits
# ResultTimeout x PaidWaitFactor (30 s) before "Try again" (a slow server's late Ok was ignored as Stale while a second
# press could spend again); client_ui_meta#11 a seen-marks batch whose fire failed goes back to the queue.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController"
HUNKS = [
    (
        """InventoryController.ResultTimeout = 10 -- s without a CrateResult / UseItemResult: refused "Timeout"
""",
        """InventoryController.ResultTimeout = 10 -- s without a CrateResult / UseItemResult: refused "Timeout"
-- (2026-11-12, audit client_ui_meta#4) an open or a use (they spend) waits ResultTimeout x this before "Try again": a
-- slow server's late Ok still plays, and a second press can't spend again meanwhile
InventoryController.PaidWaitFactor = 3
""",
    ),
    (
        """    if current.Phase == "Sent" then
        if now > current.SentAt + InventoryController.ResultTimeout then""",
        """    if current.Phase == "Sent" then
        if now > current.SentAt + InventoryController.ResultTimeout * InventoryController.PaidWaitFactor then -- (meta#4)""",
    ),
    (
        """    if use ~= nil and t > use.SentAt + InventoryController.ResultTimeout then
        pendingUse = nil""",
        """    if use ~= nil and t > use.SentAt + InventoryController.ResultTimeout * InventoryController.PaidWaitFactor then -- (meta#4)
        pendingUse = nil""",
    ),
    (
        """    local sent, problem = env.Fire("RequestMarkSeen", { Keys = batch })
    if not sent then
        warnOnce("FireMarkSeen", "RequestMarkSeen could not be sent: " .. tostring(problem))
    end""",
        """    local sent, problem = env.Fire("RequestMarkSeen", { Keys = batch })
    if not sent then
        warnOnce("FireMarkSeen", "RequestMarkSeen could not be sent: " .. tostring(problem))
        -- (2026-11-12, audit client_ui_meta#11) the batch goes back to the front of the queue (it was lost, no retry)
        for i = #batch, 1, -1 do
            table.insert(queue, 1, batch[i])
        end
    end""",
    ),
]
