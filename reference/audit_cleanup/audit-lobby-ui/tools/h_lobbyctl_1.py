# LobbyController: #12 a failed room open is undone (roomOpen / roomBundle / RoomFromShop / cardBundle), #13 skin wears
# and favorites queued (latest value wins, one request a second each; a re-click of the skin just sent sends nothing).
# NOTE: this script's top level holds 199 of Luau's 200 locals: no new top-level locals (state goes in weaponsUi).
import os
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController"
HUNKS = [
    (
        """    Failed = {} :: { [string]: boolean }, -- binder methods that raised (logged once each)
}""",
        """    Failed = {} :: { [string]: boolean }, -- binder methods that raised (logged once each)
    -- (2026-11-12, audit client_ui_lobby#13) skin wears and favorites: latest value wins, one request a second each
    SkinSends = {} :: { [string]: string }, -- gun -> the skin still to send
    SkinSent = {} :: { [string]: string }, -- gun -> the skin last sent (a click on it again sends nothing)
    LastSkinAt = -math.huge,
    FavoriteSends = {} :: { [string]: boolean }, -- gun -> the favorite flag still to send
    LastFavoriteAt = -math.huge,
}""",
    ),
    (
        """    elseif kind == "WearSkinResult" then
        -- (2026-10-30, Lobby Minimal W3) a refused wear: the server re-syncs the profile's skin; the frame says why
        if not ok then""",
        """    elseif kind == "WearSkinResult" then
        -- (2026-10-30, Lobby Minimal W3) a refused wear: the server re-syncs the profile's skin; the frame says why
        if not ok then
            if type(info.ItemId) == "string" then
                weaponsUi.SkinSent[info.ItemId] = nil -- (audit client_ui_lobby#13) that skin may be picked again
            end""",
    ),
    (
        """    local tryOut = (bundle :: any).TryOut == true
    roomOpen = true
    roomBundle = if tryOut then nil else bundle
    cardBundle = if tryOut then cardBundle else cardBundle or bundle""",
        """    local tryOut = (bundle :: any).TryOut == true
    local cardBefore = cardBundle
    roomOpen = true
    roomBundle = if tryOut then nil else bundle
    cardBundle = if tryOut then cardBundle else cardBundle or bundle""",
    ),
    (
        """                Favorite = function(on: boolean)
                    if profileReady() then
                        fire("RequestSetFavorite", { ItemId = first.ItemId, On = on })
                    end
                end,""",
        """                Favorite = function(on: boolean)
                    if profileReady() then
                        weaponsUi.FavoriteSends[first.ItemId] = on -- (audit client_ui_lobby#13) queued, 1 a second
                    end
                end,""",
    ),
    (
        open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_lc_block_old.txt")).read(),
        open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_lc_block_new.txt")).read(),
    ),
    (
        """        fire("RequestSetPassives", { ItemId = itemId, Passives = list })
    end""",
        """        fire("RequestSetPassives", { ItemId = itemId, Passives = list })
    end
    -- (2026-11-12, audit client_ui_lobby#13) skin wears and favorites: at most one request a second each, latest wins
    if next(weaponsUi.SkinSends) ~= nil and now - weaponsUi.LastSkinAt >= SAVE_SPACING then
        local itemId, skinId = next(weaponsUi.SkinSends)
        weaponsUi.SkinSends[itemId :: string] = nil
        weaponsUi.LastSkinAt = now
        weaponsUi.SkinSent[itemId :: string] = skinId :: string
        fire("RequestWearSkin", { ItemId = itemId, SkinId = skinId })
    end
    if next(weaponsUi.FavoriteSends) ~= nil and now - weaponsUi.LastFavoriteAt >= SAVE_SPACING then
        local itemId, on = next(weaponsUi.FavoriteSends)
        weaponsUi.FavoriteSends[itemId :: string] = nil
        weaponsUi.LastFavoriteAt = now
        fire("RequestSetFavorite", { ItemId = itemId, On = on })
    end""",
    ),
    (
        """                    fire("RequestWearSkin", { ItemId = itemId, SkinId = skinId })
                end,
                -- (2026-11-08, the reworked Weapons frame) FAVORITE: saved per gun in the profile (data.Favorites)
                Favorite = function(itemId: string, on: boolean)
                    if profileReady() then
                        fire("RequestSetFavorite", { ItemId = itemId, On = on })
                    end
                end,""",
        """                    -- (2026-11-12, audit client_ui_lobby#13) queued (one a second, the latest pick wins); back to the
                    -- skin just sent = nothing to send
                    if weaponsUi.SkinSent[itemId] == skinId then
                        weaponsUi.SkinSends[itemId] = nil
                        return
                    end
                    weaponsUi.SkinSends[itemId] = skinId
                end,
                -- (2026-11-08, the reworked Weapons frame) FAVORITE: saved per gun in the profile (data.Favorites)
                Favorite = function(itemId: string, on: boolean)
                    if profileReady() then
                        weaponsUi.FavoriteSends[itemId] = on -- (audit client_ui_lobby#13) queued, 1 a second, latest wins
                    end
                end,""",
    ),
]
