# D5 (the user's decision 2026-11-12, relayed by the audit lead; client_ui_meta#6), LobbyController.Screens.ShopPage
# (Shop v2's file, its session archived), round 2 after #15 / #38: the BUY WITH GEMS confirm shows each skin's chance and
# the duplicate refund in its EXISTING parts (no new design; sizes measured in Studio 22:32Z): a tier row reads
# "Common ×4" with each skin's chance in its % column (rounded to 2 places), the bar stays the tier's share, and the
# sub-line gains " · duplicate +750 coins". Rows without Skins / Each and a confirm without Refund look as before.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage"
HUNKS = [
    (
        """    setText(cp.Sub, if type(info.Sub) == "string" then info.Sub elseif cardSub ~= nil then rarity .. " · " .. cardSub else rarity)""",
        """    local subText = if type(info.Sub) == "string" then info.Sub elseif cardSub ~= nil then rarity .. " · " .. cardSub else rarity
    -- (2026-11-12, audit D5) the duplicate refund once, on the sub-line ("Epic · Weapon Skin Crate · duplicate +750 coins")
    local refund = tonumber(info.Refund)
    if refund ~= nil and refund > 0 then
        subText ..= " · duplicate +" .. groups(refund) .. " coins"
    end
    setText(cp.Sub, subText)""",
    ),
    (
        """    -- the odds rows (crates only): Templates.OddsRow per rarity, top-down in Odds.List
    local odds = if type(info.Odds) == "table" then info.Odds else {}""",
        """    -- (2026-11-12, audit D5) a percent with at most 2 places ("8.75%", "28%"); a tier row from the roll's table reads its
    -- skins ("Common ×4") and each skin's chance in the % column; rows without them read as before
    local function pctText(n: number): string
        local text = string.format("%.2f", math.floor(n * 100 + 0.5) / 100)
        text = string.gsub(text, "0+$", "")
        text = string.gsub(text, "%.$", "")
        return text .. "%"
    end
    -- the odds rows (crates only): Templates.OddsRow per rarity, top-down in Odds.List
    local odds = if type(info.Odds) == "table" then info.Odds else {}""",
    ),
    (
        """            setText(row:FindFirstChild("Rarity"), r)
            setText(row:FindFirstChild("Percent"), tostring(percent) .. "%")""",
        """            -- (audit D5) "Common ×4" and each skin's chance; the bar stays the tier's share
            local skins, each = tonumber(entry.Skins), tonumber(entry.Each)
            setText(row:FindFirstChild("Rarity"), if skins ~= nil and skins >= 1 then r .. " ×" .. skins else r)
            setText(row:FindFirstChild("Percent"), pctText(if each ~= nil then each else percent))""",
    ),
]
