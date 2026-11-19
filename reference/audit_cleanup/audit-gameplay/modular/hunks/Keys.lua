-- Modular / shared#47 (audit-server's ask): the server-set yes / no "may pick R15" gets a key next to IsAdmin (additive)
return "ReplicatedStorage.Shared.Types.Keys", 3014588491, {
{ [==[        IsAdmin = "IsAdmin", -- boolean: the player's UserId is on the admin list (enables the command bar)
]==], [==[        IsAdmin = "IsAdmin", -- boolean: the player's UserId is on the admin list (enables the command bar)
        CanPickR15 = "CanPickR15", -- boolean: may pick R15 in Settings (AvatarService sets it; the list is server-only) (audit 2026-11-12, shared#47)
]==] },
}
