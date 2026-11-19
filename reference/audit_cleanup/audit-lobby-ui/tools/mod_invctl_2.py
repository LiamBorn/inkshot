# Modular (2026-11-13, client_ui_meta#35), InventoryController, round 2 (after meta#4 / #11): the seen marks' spacing reads
# RequestMarkSeen's own limit from Shared.Networking.Remotes (1 / PerSecond + 0.05 s) instead of a copy; 1.05 s today.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController"
HUNKS = [
    (
        """-- (pages build) s between RequestMarkSeen sends (its rate limit: 4 at once, then 1 a second)
InventoryController.MarkGap = 1.05""",
        """-- (pages build) s between RequestMarkSeen sends (its rate limit: 4 at once, then 1 a second); (2026-11-13, audit Modular
-- client_ui_meta#35) from that limit in Shared.Networking.Remotes: 1 / PerSecond + 0.05 (1.05 s today)
InventoryController.MarkGap = 1 / (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestMarkSeen.RateLimit.PerSecond + 0.05""",
    ),
]
