#!/usr/bin/env python3
"""Merge the per-chat status files into status.tsv (one row per audit finding).

usage: python3 merge_status.py DIR   (DIR holds status_server.tsv, status_gameplay.tsv, status_hud.tsv, status_lobby.tsv)
Adds client_ui_meta #7 (Drafts: the lead's) and applies the lead's corrections below (the chats' notes said "staged"
where the records show the work was only planned).
"""
import csv, os, sys

COLS = ["area", "n", "status", "title", "note", "owed", "evidence"]
FILES = ["status_server.tsv", "status_gameplay.tsv", "status_hud.tsv", "status_lobby.tsv"]
EXTRA = [{
    "area": "client_ui_meta", "n": "7", "status": "left_user",
    "title": "Parked draft screens make the place bigger",
    "note": "Kept by your pick for now (12 Nov). The server parks them at start, so players don't download them.",
    "owed": "decide which old designs to keep as fallbacks",
    "evidence": "lead/CHANGES.md:30; RELEASE_CHECKLIST.md step 2",
}]
# (area, n, column) -> (old text, new text): corrections from the chats' own logs, checked 2026-11-13
FIX = {
    ("server_match", "2", "owed"): ("Remove Ranked switch staged, not pushed", ""),
    ("server_match", "18", "note"): ("Remove Ranked (staged)", "Remove Ranked (planned)"),
    ("server_match", "51", "note"): ("Remove Ranked (staged)", "Remove Ranked (planned)"),
    ("shared", "7", "note"): ("filling their ids into the shop configs is staged, not pushed.",
                              "their ids are listed and checked, ready to go into the shop configs."),
    ("shared", "7", "owed"): ("push the 75 ids, rerun LaunchCheck; product icons",
                              "fill the 75 ids and rerun the launch check; product icons are optional"),
}


def main(src):
    rows, seen = [], set()
    for name in FILES:
        with open(os.path.join(src, name), newline="") as f:
            for r in csv.DictReader(f, delimiter="\t"):
                key = (r["area"].strip(), r["n"].strip())
                if key in seen:
                    sys.exit(f"duplicate {key} in {name}")
                seen.add(key)
                rows.append({c: (r.get(c) or "").strip() for c in COLS})
    for r in EXTRA:
        rows.append(r)
    for r in rows:
        for col in ("note", "owed"):
            fix = FIX.get((r["area"], r["n"], col))
            if fix:
                old, new = fix
                if old not in r[col]:
                    sys.exit(f"correction for {r['area']} #{r['n']} {col} no longer matches: {r[col]!r}")
                r[col] = r[col].replace(old, new).strip()
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "status.tsv")
    with open(out, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=COLS, delimiter="\t", lineterminator="\n")
        w.writeheader()
        for r in rows:
            w.writerow(r)
    print(f"{len(rows)} rows -> {out}")


if __name__ == "__main__":
    main(sys.argv[1])
