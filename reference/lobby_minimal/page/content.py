"""Writes page/content.json (the page's sections). Edit here, then: python3 page/content.py && python3 page/build.py"""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))

SW = [("Surface 1", "#15161C"), ("Surface 2", "#1D1F27"), ("Selected", "#272A35"), ("Text", "#F2F3F5"), ("Text 2", "#A3A8B5"),
      ("Hint", "#6B7080"), ("Accent", "#C5F23A"), ("Coin", "#FFC83D"), ("Gem", "#59C8FF"), ("Error", "#FF5A5F")]
RAR = [("Common", "#9AA0AE"), ("Uncommon", "#5BD77E"), ("Rare", "#4EA8FF"), ("Epic", "#C77DFF"), ("Legendary", "#FFB938"), ("Mythic", "#FF5C8A")]
sw = '<div class="swatches">' + "".join(f'<div class="sw"><i style="background:{c}"></i><span><b>{n}</b><small>{c}</small></span></div>' for n, c in SW) + "</div>"
rar = '<div class="swatches">' + "".join(f'<div class="sw"><i style="background:transparent;border:0;border-top:4px solid {c};border-radius:4px"></i><span><b style="color:{c}">{n}</b><small>edge / dot / label only</small></span></div>' for n, c in RAR) + "</div>"
motion = """<div class="tw"><table><thead><tr><th>Id</th><th>When</th><th>What moves</th><th>Time</th></tr></thead><tbody>
<tr><td>K1</td><td>a frame opens</td><td>lobby blurs + dims; content rises 16 px and fades in, 30 ms apart</td><td>180 / 220 ms</td></tr>
<tr><td>K2</td><td>Back</td><td>content fades and drops 8 px; the lobby comes back</td><td>140 ms</td></tr>
<tr><td>K3</td><td>tab change</td><td>the accent bar slides; content cross-fades with a 12 px shift</td><td>200 / 150 ms</td></tr>
<tr><td>K4</td><td>hover</td><td>fill steps up one surface, buttons lift 2 px</td><td>120 ms</td></tr>
<tr><td>K5</td><td>press</td><td>squeeze to 97 % and back</td><td>80 + 120 ms</td></tr>
<tr><td>K6</td><td>select / gamepad focus</td><td>accent ring fades in, the card darkens</td><td>120 ms</td></tr>
<tr><td>K7</td><td>something happened</td><td>toast rises at the bottom, stays 2.4 s</td><td>200 ms in / out</td></tr>
<tr><td>K8</td><td>a number changes</td><td>counts to the new value</td><td>400 ms</td></tr>
<tr><td>K9</td><td>refused</td><td>±6 px shake + the reason in red words</td><td>240 ms</td></tr>
<tr><td>K10</td><td>confirm / details</td><td>dialog scales 0.98 → 1 and fades in over a dim</td><td>160 ms</td></tr>
</tbody></table></div>"""

def V(file, title, caption): return {"file": file, "title": title, "caption": caption}
def S(file, caption): return {"file": file, "caption": caption}
def D(i, q, rec, alt, short=None): return {"id": i, "q": q, "rec": rec, "alt": alt, "short": short or q}

sections = [
  {"id": "watch", "nav": "Watch first", "eyebrow": "Overview", "title": "Every frame, in a row",
   "lead": "The lobby tour clicks through each hotbar button the way a player would, then the style guide shows every colour, size and motion the frames use.",
   "videos": [V("videos/lobby_tour.mp4", "Lobby tour", "Shop, Pass, Gamemodes, Inventory, crate opening, Weapons"),
              V("videos/style_guide.mp4", "Style guide", "colours, type, buttons, tabs, cards, buy dialog, toast, deny, gamepad focus")]},
  {"id": "style", "nav": "The style", "eyebrow": "One look for every lobby frame", "title": "InkShot Minimal (temp)",
   "points": [
     "**One shell everywhere:** `‹ Back` and the title top-left, tabs beside it, coins and gems top-right (read-only), key hints bottom-right that follow your input. The lobby stays visible behind, blurred and dimmed.",
     "**One accent:** the SPAWN lime marks the main button, the selected thing, the active tab and gamepad focus. Coin and gem colours only appear on their icons and prices; red only on errors.",
     "**Rarity is a hint, not a paint job:** a 3 px edge, a dot or a label.",
     "**Builder Sans** (Roblox's own font): Title 40, H2 28, H3 22, Body 18, Small 15, Label 13.",
     "**Short motion:** everything is 80–250 ms and only moves when the player did something. No goo, drips, glows or splat wipes in these frames.",
     "**Phones get their own stacked layout** at a size where body text is about 14 pt and main buttons about 43 pt; gamepads get a default selection and the accent ring on every frame."],
   "html": "<h3>Colours</h3>" + sw + "<h3>Rarity</h3>" + rar + "<h3>Motion</h3>" + motion},
  # screen sections are filled in below (SCREENS)
]

def parse_decisions(notes_rel):
    """rows of the first table under '## 9.' in a NOTES.md: Id | Question | ★ pick | other(s)"""
    from md import cells
    p = os.path.join(os.path.dirname(HERE), notes_rel)
    txt = open(p).read()
    m = re.search(r"^## 9\..*?$(.*?)(?=^## 10\.|\Z)", txt, re.S | re.M)
    rows = []
    for ln in (m.group(1) if m else "").split("\n"):
        if not ln.strip().startswith("|"): continue
        c = cells(ln)
        if len(c) < 3 or not re.match(r"^[A-Z]\d+$", c[0].strip("* ")): continue
        if len(c) == 3:  # Id | Question | "**★A** pick · B other · C other"
            parts = re.split(r"\s·\s(?=\**B\b)", c[2], maxsplit=1)
            rec = re.sub(r"^\s*\**★A\**\s*", "", parts[0]); alt = parts[1] if len(parts) > 1 else "—"
            rows.append(D(c[0].strip("* "), c[1], rec, alt)); continue
        rec = re.sub(r"^\s*★\s*", "", c[2]); alt = c[3]
        if len(c) > 4 and c[4].strip() not in ("", "—", "-", "copy only"): rec += f" · *Reverses:* {c[4]}"
        rows.append(D(c[0].strip("* "), c[1], rec, alt))
    return rows

import re
SCREENS = json.load(open(os.path.join(HERE, "screens.json"))) if os.path.exists(os.path.join(HERE, "screens.json")) else []
for s in SCREENS:
    if s.get("final") and s.get("notes"): s["decisions"] = parse_decisions(s["notes"])
sections += SCREENS

sections += [
  {"id": "shoppass", "nav": "Shop + Pass", "eyebrow": "Coming soon", "title": "Shop and Pass",
   "lead": "Both open one quiet coming-soon frame instead of a fake working screen: what's coming, and the one place you can act today.",
   "points": [
     "**Shop** replaces WeaponShopScreen on the hotbar: “The Shop is on its way”, three rows of what's coming, and **Open Loadout →** (guns can already be bought with coins there).",
     "**Pass** replaces this week's quests (your 10-19 pick D2, reversed because you asked for coming soon): “The Pass is on its way” and a line saying weekly quests are on the Tab board in a match.",
     "One template (`SoonScreen`) with a `Topic` attribute serves both. WeaponShopScreen and PassScreen stay in the place as the rollback.",
     "Phones keep the headline, one line and the action; the rows drop."],
   "videos": [V("screens/shoppass/videos/shop_soon.mp4", "Shop", "lobby → Shop → hover Open Loadout → Back"),
              V("screens/shoppass/videos/pass_soon.mp4", "Pass", "lobby → Pass → Backspace")],
   "stills": [S("screens/shoppass/stills/shop_phone.jpg", "Shop on a phone (844 × 390 pt)"), S("screens/shoppass/stills/shop_gamepad.jpg", "Gamepad: focus starts on Open Loadout"),
              S("screens/shoppass/stills/pass_phone.jpg", "Pass on a phone"), S("screens/shoppass/stills/pass_quests_alt.jpg", "S3 other choice: Pass keeps this week's quests under the message")],
   "decisions": [
     D("S1", "What the hotbar Shop opens", "the coming-soon frame (your ask)", "keep WeaponShopScreen"),
     D("S2", "The bundle card that pops on every join", "keep it (the only place bundles show)", "stop the auto-pop while the Shop is coming soon", "Bundle card on join"),
     D("S3", "Pass", "coming soon + “quests are on Tab in a match” (reverses 10-19 D2, as you asked)", "coming soon + this week's 3 quests under it"),
     D("S4", "Shop's one action", "Open Loadout →", "no action, Back only"),
     D("S5", "Shop and Pass share one frame", "one `SoonScreen` with a Topic", "two templates", "One frame for both")]},
  {"id": "changes", "nav": "Changes to your picks", "eyebrow": "Read before you pick", "title": "What this changes from your earlier picks",
   "lead": "Every ★ recommendation that undoes something you chose before, in one place. Each one sits behind a switch, so today's behaviour is one setting away.",
   "html": """<div class="tw"><table><thead><tr><th>Id</th><th>Your earlier pick</th><th>★ Now</th><th>Switch back</th></tr></thead><tbody>
<tr><td>D2</td><td>10-13: every menu opens with the SPAWN splat wipe</td><td>these frames open with a 0.25 s fade + rise</td><td><code>LobbyStyle = "Current"</code> or the screen's OpenWipe flag</td></tr>
<tr><td>S3</td><td>10-19 D2: Pass shows this week's quests</td><td>Pass is coming soon (your ask); quests stay on the Tab board in a match</td><td>the S3 other choice keeps the quests under the message</td></tr>
<tr><td>S1</td><td>Shop opens the bundle shop (WeaponShopScreen)</td><td>coming soon (your ask) + Open Loadout</td><td><code>LobbyStyle</code></td></tr>
<tr><td>W1</td><td>10-15: Loadout Home page of slot cards, then a Select page</td><td>one page: slot tabs, list, details</td><td>the 10-15 Loadout stays parked (V2 dispatcher)</td></tr>
<tr><td>W14</td><td>10-15 D17: version line on the Loadout</td><td>dropped here (the lobby HUD already shows it)</td><td>V2</td></tr>
<tr><td>I1 · I2</td><td>10-14 D1 / D4: one grid + a pop-up card</td><td>two panes + Crates / Consumables tabs</td><td>V2 dispatcher</td></tr>
<tr><td>I8</td><td>10-14 D5: no coins on the Inventory</td><td>coins and gems in the top bar (same on every frame)</td><td>V2</td></tr>
<tr><td>I9 · C3</td><td>10-14 D3: the Inventory comes back by itself after a crate show</td><td>the results frame's Done brings you back</td><td><code>InventoryController.CrateHandoff = "Wipe"</code></td></tr>
<tr><td>C4</td><td>10-13: walk during the crate show</td><td>no walking while the results frame is up; walk again after Back</td><td><code>CrateHandoff = "Wipe"</code></td></tr>
<tr><td>I6</td><td>10-13: Quest Reroll swaps your first unfinished quest</td><td>you choose which quest</td><td>the old rule stays as the fallback</td></tr>
<tr><td>G4</td><td>10-20: Gamemodes closes 0.25 s after you queue</td><td>stays open and shows the search (clock + Cancel)</td><td><code>BackAfterQueue</code></td></tr>
<tr><td>G6</td><td>10-20 D8: the matchmaking banner docks over every menu</td><td>hidden while Gamemodes is open (the screen shows the same state)</td><td><code>HideUnder</code></td></tr>
<tr><td>G7</td><td>10-20: gamepad focus starts on 1v1</td><td>the mode you're searching / last queued / Team Deathmatch</td><td><code>GamemodesModel.DefaultCard</code></td></tr>
<tr><td>G9 · G10</td><td>10-19: party row + version line on Gamemodes</td><td>dropped here (the lobby HUD has both)</td><td><code>LobbyStyle</code></td></tr>
</tbody></table></div>
<p><strong>Kept as you set them:</strong> no Equip button anywhere (10-29); crates open ×1 / ×5 / ×10 with your max; all crates open together, no Mythic, half-value duplicate refunds, no pity, lobby only, the 3D plate show for everyone else; Arcade / Duels vs bots / Ranked at level 100; the party bar stays hidden; gems and coin top-ups stay Soon; the whole match HUD, the join loadout pick, the death screen and the lobby HUD.</p>
<p><strong>Not touched:</strong> the Figma Weapons frame plan (1404:444, v3.2) stays on hold as a candidate for your final style.</p>"""},
  {"id": "global", "nav": "Global decisions", "eyebrow": "For all frames", "title": "Global decisions",
   "decisions": [
     D("D1", "The lobby HUD (hotbar, SPAWN, coins/gems, party row)", "unchanged (not in your list)", "give it the minimal look too", "Lobby HUD"),
     D("D2", "Opening a frame", "the quick K1 rise + fade (≈ 0.25 s). **Reverses your 10-13 pick** (the SPAWN splat wipe on every frame) for these frames only, behind the style switch", "keep the splat wipe (≈ 2.5 s) or its Reveal style (≈ 0.9 s)", "Open transition"),
     D("D3", "Font", "Builder Sans", "Fredoka (the gameplay font)"),
     D("D4", "Accent colour", "InkShot lime `#C5F23A` (= SPAWN)", "your team ink colour, or white", "Accent"),
     D("D5", "What's behind a frame", "the lobby, blurred and 78 % dark", "an opaque dark background", "Background"),
     D("D6", "Switching", "one switch `LobbyStyle = \"Minimal\" / \"Current\"` flips every frame together (each screen keeps its Version dispatcher)", "a switch per screen", "One switch"),
     D("D7", "Settings (also opened in the lobby)", "unchanged (not in your list)", "same shell later", "Settings"),
     D("D8", "Sounds", "today's UiHover / UiClick / UiConfirm / UiBack / UiError / UiOpen / UiClose", "a quieter set"),
     D("D9", "Hotbar badges on Shop / Pass", "none while they're coming soon", "keep the Shop bundle badge", "Badges"),
     D("D10", "Rarity colours on lobby frames", "the game's `ItemRarity` colours that the weapon cards already use (Legendary gold, Epic purple). The crate show's older `Shared.Config.Rarity` (Legendary red, Mythic gold) is left as is and noted as a mismatch to fix later", "follow `Shared.Config.Rarity` everywhere (Legendary red)", "Rarity colours")]},
  {"id": "build", "nav": "Build plan", "eyebrow": "When you say build", "title": "How it gets built",
   "lead": "All new code behind switches; today's frames stay in the place as the rollback. Templates are built by code from one style module (there is no Figma design to import), scaled with one rule and anchored 0.5 / 0.5.",
   "html": """<div class="tw"><table><thead><tr><th>Step</th><th>What</th><th>Why this order</th></tr></thead><tbody>
<tr><td>B0</td><td><code>Shared.Config.MinimalStyle</code> (tokens) + <code>Client.UI.MinimalKit</code>: Shell, Button, Tabs, Card, Chip, Price, Toast, Popover, ComingSoon, KeyHints, the K1–K10 tweens, the lobby blur, input-mode hints</td><td>every frame builds on it</td></tr>
<tr><td>B1</td><td>Shop + Pass <code>SoonScreen</code>, LobbyFlow routing under <code>LobbyStyle</code></td><td>smallest frame; proves the kit and the switch</td></tr>
<tr><td>B2</td><td>Gamemodes (new template + binder behind GamemodesController)</td><td>one screen, existing queue code</td></tr>
<tr><td>B3</td><td>Inventory V3 + the crate-opening UI</td><td>they hand off to each other</td></tr>
<tr><td>B4</td><td>Weapons V3 (no Equip anywhere)</td><td>largest screen</td></tr>
<tr><td>B5</td><td>park today's templates in <code>Drafts</code>, <code>LobbyStyle = "Minimal"</code>, device check at 11 sizes, gamepad paths, suites, one live playtest</td><td>one swap, one rollback</td></tr>
</tbody></table></div><p>Rollback: set <code>LobbyStyle = "Current"</code>. No code change, and each screen's <code>Version</code> dispatcher still picks today's binder.</p>
<h3>Server work (only two, both optional)</h3><ul class="points"><li><strong>W3</strong> skins worn per gun: <code>SkinByGun</code> in the profile (schema v13) + <code>RequestWearSkin</code>; the join-time pick applies it. Without it, skins can only be put on the gun that's in your loadout.</li>
<li><strong>C11</strong> crate shows queue: opening again while your show plays waits (up to 12 s) instead of being refused. Without it, the button says “Ready in 6 s”.</li></ul>
<h3>Later ideas (not in this plan)</h3><ul class="points"><li>A boost timer chip on the lobby HUD (today boost timers show only in the Inventory).</li><li>Live counts on Gamemodes (players searching, open Arcade matches) need a server broadcast.</li>
<li>One rarity colour table for the crate show and the lobby frames (D10).</li><li>Rename the hotbar's “Loadout” to “Weapons” (W18) if you open up the lobby HUD.</li></ul>"""},
]
json.dump({"status": "Built + live in WIP (2026-10-30) with every ★ pick; one switch rolls it back (MinimalStyle LobbyStyle = \"Current\"). Live playtest passed 2026-10-30 (every frame, the crate round trip, queue + Cancel, phone and gamepad).", "sections": sections},
          open(os.path.join(HERE, "content.json"), "w"), indent=1)
print("content.json:", len(sections), "sections")
