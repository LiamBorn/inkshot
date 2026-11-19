#!/usr/bin/env python3
"""Draft R8A (round 6, ROUND6.md "audit-server" item 3): client_ui_meta #32, the server half: the crate open answer carries
the opener's coin balance after the open.

findings/client_ui_meta.md #32: the crate show's coin chip counts up to the passed-in coins plus the sum of the server's
refunds (a client-side sum shown as the balance). Fix: use the balance from the server's answer. CrateCore's
HandleOpenRequest answer (Notify CrateResult, Data = result) gains `Balance` on a successful open: the player's coins
after the open, its duplicate refunds included (read from the profile after the open's one write). Additive: every other
field is unchanged; refusals are unchanged (nothing was spent, no show). audit-lobby-ui's client half reads it.
The Inventory/RequestOpenCrate spec pins the answer's keys: it now lists Balance and checks it equals the stored coins.
Bases: CrateCore after/ (1656282736), CrateService r5/after6/ (903765179, header only), the spec tests/ (349843195).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r8a_cratebalance.py
"""

NAME = "R8A"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-14, round 6: client_ui_meta#32)"

JOBS = [
    (S + "CrateService.CrateCore", "after", [
        ("⇥      opener; result = { Ok, Reason?, CrateId?, Count?, SessionId?, StartAt?, End? } where StartAt / End are server\n",
         "⇥      opener; result = { Ok, Reason?, CrateId?, Count?, SessionId?, StartAt?, End?, Balance? } where StartAt / End are server\n"),
        ("⇥      broadcast itself is unchanged (it goes out first).\n",
         "⇥      broadcast itself is unchanged (it goes out first).\n"
         f"⇥      {NOTE} Balance (a successful open only): the opener's coins after the open, its\n"
         "⇥      duplicate refunds included, so the crate show's coin chip shows the real balance, not a client-side sum.\n"),
        ("⇥⇥result.End = outcome.StartAt + CrateMath.duration(#outcome.Items, outcome.Best, outcome.CrateId)\n",
         "⇥⇥result.End = outcome.StartAt + CrateMath.duration(#outcome.Items, outcome.Best, outcome.CrateId)\n"
         f"⇥⇥-- {NOTE} the coins after the open (the open's one write has landed)\n"
         "⇥⇥local after = self._deps.Data.GetData(player)\n"
         "⇥⇥if type(after) == \"table\" and type(after.Currency) == \"number\" then\n"
         "⇥⇥⇥result.Balance = after.Currency\n"
         "⇥⇥end\n"),
    ]),
    (S + "CrateService", "r5/after6", [
        ("⇥{ Kind = \"CrateResult\", Text, Data = { Ok, Reason?, CrateId, Count, SessionId?, StartAt?, End? } } to the opener\n",
         "⇥{ Kind = \"CrateResult\", Text, Data = { Ok, Reason?, CrateId, Count, SessionId?, StartAt?, End?, Balance? } } to the opener\n"
         f"⇥{NOTE} Balance: the opener's coins after a successful open (duplicate refunds included).\n"),
    ]),
    ("ServerStorage.Tests.Inventory.RequestOpenCrate.spec", "tests", [
        ("⇥⇥⇥t.expect(keysOf(result)).toEqual({ \"Count\", \"CrateId\", \"End\", \"Ok\", \"SessionId\", \"StartAt\" })\n",
         f"⇥⇥⇥-- {NOTE} Balance: the coins after the open\n"
         "⇥⇥⇥t.expect(keysOf(result)).toEqual({ \"Balance\", \"Count\", \"CrateId\", \"End\", \"Ok\", \"SessionId\", \"StartAt\" })\n"),
        ("⇥⇥⇥t.expect(w.Profiles[w.A].Crates.StreetPaint).toBe(7)\n",
         "⇥⇥⇥t.expect(w.Profiles[w.A].Crates.StreetPaint).toBe(7)\n"
         f"⇥⇥⇥-- {NOTE} the balance is the stored coins after the open, duplicate refunds included\n"
         "⇥⇥⇥t.expect(result.Balance).toBe(w.Profiles[w.A].Currency)\n"
         "⇥⇥⇥t.expect(result.Balance >= 100).toBe(true)\n"),
    ]),
]

NEW_MODULES: list = []
