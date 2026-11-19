"""Builds page/index.html (the plan page) from PLAN.md + the videos and stills. Run: python3 page/build.py"""
import html, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from md import convert

ROOT = os.path.dirname(HERE)
plan = open(os.path.join(ROOT, "PLAN.md"), encoding="utf-8").read()
plan = "\n".join(l for l in plan.split("\n") if l.strip() != "---")  # horizontal rules: the page's sections already separate

# split PLAN.md into its "## " sections
parts = re.split(r"\n(?=## )", plan)
secs = {}
for p in parts[1:]:
    head = p.split("\n", 1)[0][3:].strip()
    key = head.split(".")[0].strip()
    secs[key] = (head, p.split("\n", 1)[1] if "\n" in p else "")

def chips(h):
    h = h.replace("✅", '<span class="st live" title="live today">✅</span>')
    h = h.replace("🆕", '<span class="st new" title="small client work">🆕</span>')
    h = h.replace("🔧", '<span class="st fix" title="a server change">🔧</span>')
    h = h.replace("⚠", '<span class="st warn" title="live, with a party flaw">⚠</span>')
    h = h.replace("★", '<span class="star">★</span>')
    return h

def section(key, anchor, title=None, intro=""):
    head, body = secs[key]
    t = title or re.sub(r"^\d+[a-z]?\.\s*", "", head)
    return f'<section id="{anchor}"><h2><span class="num">§{key}</span>{html.escape(t)}</h2>{intro}{chips(convert(body, shift=1))}</section>'

VIDEOS = [
    ("tour", "Tour", "22 s", "The lobby → the + → the open → invite two friends → InkDasher accepts (their screen inset) → a decline → ALL → scroll → search → BACK → your party next to PLAY"),
    ("invite", "Getting invited", "18 s", "The notification under the leaderboard → ACCEPT → your row + a news line → DECLINE → PLAY as a member → an invite that runs out"),
    ("party_queue", "Queueing together", "13 s", "Leader and member side by side: PLAY → Gamemodes → JOIN → both Matching Bars → Match found → one teleport, one team"),
    ("members", "Managing the party", "14 s", "A full party → member options → REMOVE → MAKE LEADER (the crown hops) → LEAVE PARTY"),
    ("console", "Console / TV", "19 s", "D-pad to +, A, the focus ring, A invites, LB / RB, Y search, ◀ to your party, B, an invite accepted with Y"),
    ("phone", "Phone", "17 s", "Tap +, the touch layout, tap to invite, swipe, tabs, BACK, the invite under the tucked list, tap ACCEPT"),
    ("scaling", "Scaling", "13 s", "PC 16:9, ultrawide 21:9, TV, tablet 4:3, phone 19.5:9"),
    ("tour_halfspeed", "Tour at half speed", "44 s", "The tour again, slowed down to read every tween"),
]
STILLS = [
    ("figma_vs_preview", "Your frame next to the preview", "Same board, same shapes and colours; the preview uses Roblox's FredokaOne, the live lobby behind an 80 % scrim + blur, and made-up players."),
    ("screen", "FRIENDS, just after an invite", "Friends here first (invite to your party), then friends in a match (grey), then friends elsewhere (your “Click to invite them to the game”). SquidKid_7's tag is green INVITE SENT with its 60 s line."),
    ("all", "ALL: this lobby server", "Everyone here, friends first. The thumb appears once the list is longer than the grid."),
    ("member", "In someone else's party", "The crown is on InkDasher; LEAVE PARTY pops in under the members (hidden until usable)."),
    ("lobby_invite", "The invite, under the leaderboard", "Built from the leaderboard's own bars: a dark header with the countdown, the white “you” bar, green ACCEPT [J] and red DECLINE [N]."),
    ("tv", "TV", "The board at 0.92 inside the safe area, the focus ring, Ⓐ INVITE on every tag, LB / RB on the tabs, Y on search, B on BACK."),
    ("phone", "Phone: the touch layout", "Two columns of 264 × 82 pt cards, 14.5 pt tags, the list fades at its edges; LEAVE goes beside BACK when shown."),
    ("phone_invite", "Phone: the invite", "The leaderboard starts tucked on phones (▶), so the invite sits under the arrow, at the list's ×2 phone size."),
]

def video_card(v, big=False):
    k, t, d, s = v
    return (f'<figure class="vid{" big" if big else ""}"><video controls playsinline preload="metadata" poster="videos/{k}.jpg" src="videos/{k}.mp4"></video>'
            f'<figcaption><b>{html.escape(t)}</b> <span class="dur">{d}</span><br>{html.escape(s)}</figcaption></figure>')

flow = """<pre class="mermaid">
sequenceDiagram
    participant L as Leader (you)
    participant S as Lobby server (PartyService)
    participant F as Friend (same server)
    L->>S: tag click: RequestPartyAction Invite
    S-->>L: PartyUpdated (party made, INVITE SENT, 60 s)
    S-->>F: PartyUpdated PendingInviteFrom = you
    Note over F: notification under the leaderboard
    F->>S: ACCEPT: RequestPartyAction Accept
    S-->>L: PartyUpdated (2/4)
    S-->>F: PartyUpdated (2/4)
    Note over L,F: heads join the row next to PLAY
    L->>S: PLAY → Gamemodes → RequestJoinQueue
    S-->>L: QueueStatus Searching
    S-->>F: QueueStatus Searching (same bar)
    S-->>L: MATCH FOUND
    S-->>F: MATCH FOUND
    S->>S: one TeleportAsync with the whole party
    Note over L,F: same reserved server, same team
</pre>"""

page = f"""<title>PartyUI Plan</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700&family=Nunito+Sans:opsz,wght@6..12,400;6..12,600;6..12,800&family=JetBrains+Mono:wght@500&display=swap">
<style>
/* Layout: one reading column; videos lead; dark game panels for the screens' own colours. */
:root {{
  --bg: #f4f5f7; --panel: #ffffff; --well: #e9ebef; --fg: #15171a; --muted: #5b626c; --line: rgba(20,22,26,.12);
  --red: #d62a4c; --green: #11843a; --crown: #9a7300; --ink: #141418;
  --display: "Fredoka", "Trebuchet MS", sans-serif; --body: "Nunito Sans", system-ui, sans-serif; --mono: "JetBrains Mono", ui-monospace, monospace;
}}
@media (prefers-color-scheme: dark) {{ :root:not([data-theme="light"]) {{
  --bg: #101114; --panel: #191b1f; --well: #23262b; --fg: #eceef1; --muted: #a2a8b1; --line: rgba(255,255,255,.09);
  --red: #ff4f6d; --green: #49f365; --crown: #ffd21f; --ink: #141418; color-scheme: dark; }} }}
:root[data-theme="dark"] {{ --bg: #101114; --panel: #191b1f; --well: #23262b; --fg: #eceef1; --muted: #a2a8b1; --line: rgba(255,255,255,.09);
  --red: #ff4f6d; --green: #49f365; --crown: #ffd21f; --ink: #141418; color-scheme: dark; }}
body {{ background: var(--bg); color: var(--fg); font: 400 16px/1.6 var(--body); }}
.wrap {{ max-width: 1120px; margin: 0 auto; padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px)); padding-block: 28px 80px; }}
h1, h2, h3, h4 {{ font-family: var(--display); font-weight: 700; text-wrap: balance; line-height: 1.15; }}
h1 {{ font-size: clamp(34px, 6vw, 58px); margin: 6px 0 12px; letter-spacing: -.01em; }}
h2 {{ font-size: clamp(24px, 3.4vw, 32px); margin: 0 0 14px; display: flex; gap: 12px; align-items: baseline; flex-wrap: wrap; }}
h3 {{ font-size: 21px; margin: 26px 0 10px; }} h4 {{ font-size: 18px; margin: 20px 0 8px; }}
h2 .num {{ font: 600 14px var(--mono); color: var(--muted); }}
.eyebrow {{ font: 600 13px var(--mono); letter-spacing: .08em; text-transform: uppercase; color: var(--muted); }}
.lede {{ font-size: 19px; max-width: 70ch; }}
.lede b {{ color: var(--fg); }}
.facts {{ display: flex; flex-wrap: wrap; gap: 10px; margin: 18px 0 8px; padding: 0; list-style: none; }}
.facts li {{ background: var(--panel); border: 1px solid var(--line); border-radius: 10px; padding: 8px 12px; font-size: 14px; }}
.facts b {{ font-family: var(--mono); font-weight: 500; }}
section {{ margin-top: 52px; }}
p, li {{ max-width: 78ch; }}
code {{ font: 500 .86em var(--mono); background: var(--well); padding: 1px 5px; border-radius: 5px; }}
pre.code {{ font: 500 12.5px/1.55 var(--mono); background: var(--panel); border: 1px solid var(--line); border-radius: 10px; padding: 14px 16px; overflow-x: auto; }}
.tw {{ overflow-x: auto; border: 1px solid var(--line); border-radius: 10px; background: var(--panel); margin: 12px 0 18px; }}
table {{ border-collapse: collapse; width: 100%; font-size: 14px; }}
th, td {{ text-align: left; vertical-align: top; padding: 9px 12px; border-bottom: 1px solid var(--line); }}
th {{ font: 600 12px var(--mono); text-transform: uppercase; letter-spacing: .05em; color: var(--muted); background: var(--well); }}
tr:last-child td {{ border-bottom: 0; }}
td:first-child {{ white-space: nowrap; font-weight: 700; }}
.st {{ font-size: 15px; }} .star {{ color: var(--green); font-weight: 800; }}
.vids {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(min(100%, 330px), 1fr)); gap: 18px; }}
.vid {{ margin: 0; background: var(--panel); border: 1px solid var(--line); border-radius: 12px; overflow: hidden; min-width: 0; }}
.vid.big {{ grid-column: 1 / -1; }}
.vid video {{ display: block; width: 100%; aspect-ratio: 16 / 9; background: #000; }}
.vid figcaption {{ padding: 10px 14px 12px; font-size: 14px; color: var(--muted); }}
.vid figcaption b {{ color: var(--fg); font-family: var(--display); font-size: 17px; font-weight: 600; }}
.dur {{ font: 500 12px var(--mono); color: var(--muted); }}
.stills {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(min(100%, 480px), 1fr)); gap: 18px; }}
.still {{ margin: 0; min-width: 0; }}
.still img {{ display: block; width: 100%; border-radius: 10px; border: 1px solid var(--line); }}
.still figcaption {{ font-size: 14px; color: var(--muted); padding-top: 6px; }}
.still figcaption b {{ color: var(--fg); }}
.wide {{ grid-column: 1 / -1; }}
.callout {{ background: var(--panel); border: 1px solid var(--line); border-left: 4px solid var(--green); border-radius: 10px; padding: 14px 16px; margin: 16px 0; }}
.mermaid {{ background: var(--panel); border: 1px solid var(--line); border-radius: 10px; padding: 12px; overflow-x: auto; }}
.toc {{ display: flex; flex-wrap: wrap; gap: 8px 14px; font-size: 14px; margin-top: 18px; }}
.toc a {{ color: var(--fg); }}
a {{ color: var(--green); }}
blockquote {{ margin: 12px 0; padding: 8px 14px; border-left: 3px solid var(--line); color: var(--muted); }}
@media (prefers-reduced-motion: reduce) {{ * {{ scroll-behavior: auto; }} }}
</style>
<div class="wrap">
<header>
  <div class="eyebrow">InkShot · PartyUI · plan 2026-11-08 · every ★ pick built in Studio 2026-11-08 (not published)</div>
  <h1>PartyUI in Roblox</h1>
  <p class="lede">Your Figma party frame (<code>1761:1812</code>) as it will look and move in the game, how inviting and queueing together works,
  and the invite notification under the leaderboard you asked for. <b>The party rules already exist on the server</b>
  (invites, accept, leave, kick, promote, 60 s invites, 4 players): the game just has no screen for them yet, so this plan is mostly the screen,
  plus a short list of server fixes. <b>Every recommended pick is built in the WIP place in Studio, not published</b>: what is in, what differs from this plan and what is still owed are in <a href="#built">Built</a>.</p>
  <ul class="facts">
    <li><b>8</b> videos</li><li><b>19</b> motions (M1–M19)</li><li><b>5</b> ink splats, left end, on click</li>
    <li><b>≤ 0.3 s</b> every tween</li><li><b>≈ 0.5 s</b> list ready after the wipe</li><li><b>5</b> device layouts</li><li><b>27</b> decisions, ★ picked</li>
  </ul>
  <nav class="toc">
    <a href="#built">Built</a><a href="#watch">Videos</a><a href="#how">How it works</a><a href="#stills">Stills</a><a href="#s1">The Kart recording</a><a href="#s2">Your picks kept</a>
    <a href="#s3">Roblox look</a><a href="#s4">Element map</a><a href="#s5">Every tween</a><a href="#s6">Devices</a><a href="#s8">Decisions</a><a href="#s7">Building it</a><a href="#s9">Files</a>
  </nav>
</header>

<section id="built"><h2>Built in Studio <span class="num">2026-11-08</span></h2>
<div class="callout"><b>Every recommended pick is in the WIP place in Studio. Nothing is published.</b> In a Studio playtest, press the <b>+</b> next to PLAY. Nothing reaches players until you publish the place. Full record: <code>reference/party_ui/build/CHANGES.md</code> (§7 is the recommended-picks round); rollback: <code>build/rollback_r2.lua</code> (that round, or one pick at a time) and <code>build/rollback.lua</code> (the whole party system).</div>
<h3>What's in</h3>
<ul>
<li>The party screen from your frame: the + next to PLAY or <b>P</b> opens it (the menu splat wipe, then the entrance); BACK, <b>B</b> or <b>Backspace</b> closes it. FRIENDS and ALL, search, and the invite tags. Any member can invite (D4).</li>
<li>The invite under the leaderboard: ACCEPT / DECLINE, <b>J</b> / <b>N</b>, pad <b>Y</b> accepts and the pad's selection reaches DECLINE (D17), one invite at a time (D13), plus the news lines. It also shows over other menus (D11), but never during a search, where accepting would cancel it.</li>
<li>Every member's head next to PLAY with the crown on the leader (D15). <b>This reverses your 11-02 "limited to 2" row, as you asked</b>; <code>RowStyle = "Two"</code> brings your row back.</li>
<li>MAKE LEADER, REMOVE, LEAVE PARTY. The leader's PLAY takes the whole party, with no ready check (D5). A member's PLAY shows "Your party leader starts the match" (D7). <b>PARTY · 3 PLAYERS</b> under the Matching Bar (D26).</li>
<li>Parties can play Free-for-all (D8), and a party dropping into a running TDM / CTF match lands on one team (D10).</li>
<li><b>The party comes back together after a match</b> (D9): each party travels home in one trip, the leader's LOBBY takes everyone present along, and the lobby rebuilds the party. A member who leaves alone drops out.</li>
<li><b>Settings › GENERAL › PARTY INVITES</b>: EVERYONE, FRIENDS or NOBODY (D18), enforced by the server. A friend who joins from your Roblox invite lands in your party (D19), when Roblox puts them in your server.</li>
<li>The phone, tablet and TV layouts of the screen (§6), with the focus ring and button icons on a pad.</li>
</ul>
<div class="stills"><figure class="still"><img src="stills/studio_screen.jpg" alt="The party screen, in Studio" loading="lazy"><figcaption><b>The party screen, in Studio.</b> A party of 3: the crown on the leader, LEAVE PARTY under the last member, your frame on the right.</figcaption></figure><figure class="still"><img src="stills/studio_invite.jpg" alt="The invite under the leaderboard" loading="lazy"><figcaption><b>The invite under the leaderboard.</b> ACCEPT and DECLINE, with the 60 s countdown in its header.</figcaption></figure><figure class="still"><img src="stills/studio_phone.jpg" alt="Phone layout" loading="lazy"><figcaption><b>Phone layout.</b> Two card columns, LEAVE beside BACK, the list fading at its edges.</figcaption></figure><figure class="still"><img src="stills/studio_tablet.jpg" alt="Tablet layout" loading="lazy"><figcaption><b>Tablet layout.</b> The wider party column, and the INVITE PLAYERS label stays.</figcaption></figure><figure class="still"><img src="stills/studio_tv.jpg" alt="TV layout" loading="lazy"><figcaption><b>TV layout.</b> The board inside the safe area, L1 / R1 / Y / B button icons, the white focus ring on the first card.</figcaption></figure><figure class="still"><img src="stills/studio_heads.jpg" alt="Every head next to PLAY" loading="lazy"><figcaption><b>Every head next to PLAY.</b> You first, then the party, the crown on the leader.</figcaption></figure><figure class="still"><img src="stills/studio_bubble.jpg" alt="A member presses PLAY" loading="lazy"><figcaption><b>A member presses PLAY.</b> The bubble, and Gamemodes stays shut.</figcaption></figure><figure class="still"><img src="stills/studio_partyline.jpg" alt="The party line" loading="lazy"><figcaption><b>The party line.</b> PARTY · 3 PLAYERS under the Matching Bar.</figcaption></figure><figure class="still"><img src="stills/studio_settings.jpg" alt="Settings › GENERAL" loading="lazy"><figcaption><b>Settings › GENERAL.</b> PARTY INVITES: EVERYONE, FRIENDS or NOBODY.</figcaption></figure></div>
<h3>Different from this plan</h3>
<ul>
<li>The invite never shows during a search (accepting would cancel the search).</li>
<li>No key hints on the invite (your "keys work with no hint" picks: <code>KeyHints</code>), no grey IN A MATCH tags, and no Roblox invite for friends already in InkShot (it would pull them out of their match).</li>
</ul>
<h3>Checks</h3>
<ul>
<li>On screen in a Studio playtest: real clicks and keys, hover, search, member options, the heads row, the member's bubble, the party line, the settings row, and all three device layouts. It caught and fixed the invite card sitting <i>on</i> the leaderboard instead of below it, and the TV focus missing the first card.</li>
<li>An independent review of the new server code found no crash bugs, but two trust gaps (a kicked player replaying the trip back in; privacy not covering Roblox-invite joins) and three timing issues in the trip home. All are fixed and specced.</li>
<li>Specs on the final code: Social 450 / 0, MatchEnd 285 / 0, Match 308 / 0, Rotation 152 / 0, Bots 118 / 0. Before the review fixes: Lobby 987 / 0, Menus 271 / 0 and others; two old failures outside the party (a UI timing flake, an old HUD gradient). The full 7,800-spec run was skipped this time because the Mac was nearly out of memory.</li>
</ul>
<h3>Still owed</h3>
<ul><li>A published two-account test: invite, queue together, one team, drop-ins, back together after a match, FRIENDS / NOBODY, a real Roblox invite. Studio's one-player playtest can't show another player's side.</li><li>A real phone and a real controller.</li><li>Publishing the place, which is yours.</li></ul>
</section>

<section id="watch"><h2>Watch it</h2>
<div class="vids">{video_card(VIDEOS[0], True)}{"".join(video_card(v) for v in VIDEOS[1:])}</div></section>

<section id="how"><h2><span class="num">§0</span>How the party works</h2>
<div class="callout">Your five asks: <b>1</b> all devices (§6) · <b>2</b> animations, tweens and effects (§5) · <b>3</b> how it works (here) ·
<b>4</b> the leader queues and the party joins together (step 5 below) · <b>5</b> the invite notification under the leaderboard (step 3).</div>
{chips(convert(secs["0"][1], shift=1))}
<h3>The messages behind it (all live on the server today)</h3>
{flow}
</section>

<section id="stills"><h2>Stills</h2><div class="stills">
{"".join(f'<figure class="still{" wide" if k == "figma_vs_preview" else ""}"><img src="stills/{k}.jpg" alt="{html.escape(t)}" loading="lazy"><figcaption><b>{html.escape(t)}.</b> {html.escape(c)}</figcaption></figure>' for k, t, c in STILLS)}
</div></section>

{section("1", "s1", intro='<figure class="still"><img src="stills/reference_open.jpg" alt="The Kart party screen opening, 1/30 s apart" loading="lazy"><figcaption><b>Open, 1/30 s apart.</b> A cut, then a ≈ 0.1 s fade.</figcaption></figure><figure class="still"><img src="stills/reference_friends.jpg" alt="FRIENDS clicked, 1/30 s apart" loading="lazy"><figcaption><b>FRIENDS clicked.</b> The list is there within two frames; headshots stream in after.</figcaption></figure>')}
{section("2", "s2")}
{section("3", "s3")}
{section("4", "s4")}
{section("5", "s5")}
{section("6", "s6")}
{section("8", "s8", "Decisions (★ = recommended; the videos show the ★ choices)")}
{section("7", "s7")}
{section("9", "s9")}
</div>
"""
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(page)
print("wrote", os.path.join(HERE, "index.html"), len(page), "bytes")
