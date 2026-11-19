#!/usr/bin/env python3
"""Draft R4E (round 4, item 4; the lead's ROUND4.md): LaunchCheck's two "test" names.

BundleCatalog.Bundles.TestBundle.DisplayName "TEST BUNDLE" (the 10-08 S10 placeholder) becomes the player-facing
"KOI SKIN BUNDLE" (the Shop page's own words: PageTitle KOI / PageSubtitle SKIN BUNDLE). ShopCatalog.Featured.Title is
upper(bundle.DisplayName), so the one line fixes both LaunchCheck errors. The Id "TestBundle" stays (saved data, receipts,
gift tokens). Specs that pin the old name through the real catalog are moved in the same window (found by running them).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r4e_bundle.py
"""

NAME = "R4E"

JOBS = [
    ("ReplicatedStorage.Shared.Config.BundleCatalog", "pull", [
        ("⇥⇥DisplayName = \"TEST BUNDLE\",\n",
         "⇥⇥DisplayName = \"KOI SKIN BUNDLE\", -- (audit 2026-11-13, round 4) the player-facing name (was the 10-08 placeholder \"TEST BUNDLE\"; the Id stays)\n"),
    ]),
]

NEW_MODULES: list = []
