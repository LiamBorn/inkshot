#!/usr/bin/env python3
"""Build the audit progress page (one self-contained HTML file).

usage: python3 build_page.py OUT.html
Reads: ../findings/findings.json (the audit's 379 findings), status.tsv (one row per finding: area, n, status, title,
note, owed, evidence), sections.py (plan-level rows and the three panels), template.html.
Fails if a finding has no status, a status word is unknown, or a placeholder is left in the plan rows.
"""
import csv, importlib.util, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
STATUSES = {"fixed", "closed", "in_progress", "left_user", "left_later", "open"}
AREA_KEY = {"Server match": "server_match", "Server meta": "server_meta", "Shared": "shared",
            "Client gameplay": "client_gameplay", "Client UI HUD": "client_ui_hud",
            "Client UI lobby": "client_ui_lobby", "Client UI meta": "client_ui_meta"}


def load_sections():
    spec = importlib.util.spec_from_file_location("sections", os.path.join(HERE, "sections.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def clean(text):
    return re.sub(r"\s+", " ", (text or "").replace("`", "")).strip()


def main(out_path):
    findings = json.load(open(os.path.join(ROOT, "findings", "findings.json")))
    status = {}
    problems = []
    with open(os.path.join(HERE, "status.tsv"), newline="") as f:
        for r in csv.DictReader(f, delimiter="\t"):
            key = (r["area"].strip(), int(r["n"]))
            if key in status:
                problems.append(f"duplicate status row {key}")
            if r["status"].strip() not in STATUSES:
                problems.append(f"unknown status {r['status']!r} for {key}")
            status[key] = r

    upd_path = os.path.join(HERE, "updates.tsv")
    if os.path.exists(upd_path):
        with open(upd_path, newline="") as f:
            for u in csv.DictReader(f, delimiter="\t"):
                key = (u["area"].strip(), int(u["n"]))
                if key not in status:
                    problems.append(f"update for an unknown finding {key}")
                    continue
                if u["status"].strip() not in STATUSES:
                    problems.append(f"unknown status {u['status']!r} in updates.tsv for {key}")
                for col in ("status", "note", "owed", "evidence"):
                    v = (u.get(col) or "").strip()
                    if v == "-":
                        status[key][col] = ""
                    elif v:
                        status[key][col] = v

    rows = []
    for x in findings:
        key = (AREA_KEY[x["area"]], int(x["n"]))
        s = status.get(key)
        if s is None:
            problems.append(f"no status for {key}")
            continue
        rows.append({
            "a": key[0], "n": key[1], "s": x["sev"],
            "t": clean(s["title"]) or clean(x["what"])[:80],
            "st": s["status"].strip(),
            "no": clean(s["note"]), "ow": clean(s.get("owed", "")),
            "w": clean(x["where"]), "wh": clean(x["what"]), "fx": clean(x["fix"]),
            "ev": clean(s.get("evidence", "")),
        })
    extra = set(status) - {(AREA_KEY[x["area"]], int(x["n"])) for x in findings}
    for k in sorted(extra):
        problems.append(f"status row for a finding that does not exist: {k}")

    sec = load_sections()
    by_key = {(r["a"], r["n"]): r for r in rows}
    sections = []
    for s in sec.S:
        s = dict(s)
        if s["rows"] == "__FIXFIRST__":
            s["rows"] = sec.fix_first_rows(by_key)
        sections.append(s)
    plan = {
        "planUrl": sec.PLAN_URL, "pausedText": sec.PAUSED_TEXT, "pillClass": getattr(sec, "PILL_CLASS", "paused"), "areas": sec.AREAS, "areaShort": sec.AREA_SHORT,
        "board": sec.BOARD, "sections": sections, "foot": sec.FOOT,
    }
    for s in sections:
        for r in s["rows"]:
            if r["st"] not in STATUSES:
                problems.append(f"plan row {s['id']}/{r['item']}: unknown status {r['st']}")
            for v in r.values():
                if isinstance(v, str) and "__" in v:
                    problems.append(f"plan row {s['id']}/{r['item']}: placeholder left: {v}")

    if problems:
        print("PROBLEMS:\n" + "\n".join(problems))
        sys.exit(1)

    def embed(obj):
        return json.dumps(obj, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")

    html = open(os.path.join(HERE, "template.html")).read()
    html = html.replace("__FINDINGS__", embed(rows)).replace("__PLAN__", embed(plan))
    open(out_path, "w").write(html)

    counts = {}
    for r in rows:
        counts[r["st"]] = counts.get(r["st"], 0) + 1
    print(f"{len(rows)} findings: {counts}; page {len(html):,} bytes -> {out_path}")


if __name__ == "__main__":
    main(sys.argv[1])
