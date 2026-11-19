# Modular (2026-11-13, client_ui_meta#35), InventoryController.InventoryScreenPages, round 2 (after meta#16): USE xN paces
# its calls from RequestUseItem's own limit in Shared.Networking.Remotes (the first Burst at once, then 1 / PerSecond +
# 0.05 s apart) instead of copies; the same today (3 at once, then 1.05 s).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenPages"
HUNKS = [
    (
        """InventoryScreenPages.UseGap = 1.05 -- s between USE calls from the 4th on (RequestUseItem: a burst of 3 at 1 / s)
""",
        """-- (2026-11-13, audit Modular client_ui_meta#35) RequestUseItem's own limit (Shared.Networking.Remotes): the first UseBurst
-- calls go at once, then one each UseGap s (1 / PerSecond + 0.05: 1.05 s today, a burst of 3 at 1 / s)
InventoryScreenPages.UseBurst = (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestUseItem.RateLimit.Burst
InventoryScreenPages.UseGap = 1 / (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestUseItem.RateLimit.PerSecond + 0.05
""",
    ),
    (
        """            -- the next call: at once for the first three, then 1.05 s apart (the server's burst of 3 at 1 / s)
            local now = self._k.t
            use.NextAt = if use.Sent >= 3 then math.max(now, use.LastAt + InventoryScreenPages.UseGap) else now""",
        """            -- the next call: at once for the first UseBurst, then UseGap s apart (the server's own limit, Remotes)
            local now = self._k.t
            use.NextAt = if use.Sent >= InventoryScreenPages.UseBurst then math.max(now, use.LastAt + InventoryScreenPages.UseGap) else now""",
    ),
]
