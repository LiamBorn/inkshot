# Pulls the audit workflow's results out of its journal into audit/areas/<KEY>.json + audit/DIGEST.md (readable).
import json, os, sys
J = sys.argv[1]; out = os.path.join(os.path.dirname(__file__), "../audit")
os.makedirs(os.path.join(out, "areas"), exist_ok=True)
areas, verdicts = {}, []
for l in open(J):
    d = json.loads(l)
    if d.get("type") != "result": continue
    r = d.get("result") or d.get("value")
    if isinstance(r, dict) and "findings" in r:
        key = (r.get("key") or r.get("area", "?").split(":")[0].split(" ")[0]).upper()
        areas[key] = r
    elif isinstance(r, dict) and "real" in r:
        verdicts.append(r)
for k, r in areas.items(): json.dump(r, open(os.path.join(out, "areas", k + ".json"), "w"), indent=1)
lines = []
for k, r in areas.items():
    lines.append(f"## {k}: {r.get('area','')}\n")
    for x in r.get("now", []): lines.append(f"- now: {x}")
    lines.append("")
    for f in r.get("findings", []):
        v = f.get("verdict"); vs = "" if not v else (f" **[verified {v['confidence']}→{v['corrected_priority']}]**" if v["real"] else f" **[REFUTED: {v['note'][:160]}]**")
        lines.append(f"- **{f['id']}** {f['kind']} {f['priority']} {f['effort']}: {f['title']}{vs}\n  - {f['detail']}\n  - evidence: {f['evidence']}\n  - testers: {f['why_testers']}")
    lines.append("\nassets:")
    for a in r.get("assets", []): lines.append(f"- {a['type']} | {a['name']} | {a['today']} | {a['priority']} | when: {a['trigger']} | look: {a['look_or_sound']}")
    lines.append("\nquestions:")
    for q in r.get("questions", []): lines.append(f"- {q}")
    lines.append("\n")
open(os.path.join(out, "DIGEST.md"), "w").write("\n".join(lines))
print("areas:", sorted(areas), "| loose verdicts:", len(verdicts))
