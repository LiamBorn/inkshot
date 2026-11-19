#!/usr/bin/env python3
"""Compare every session's after/ copies with the live checksums printed by the [AUDSUM] scan (newest Studio log).
Prints LIVE / NOT PUSHED / OTHER / MISSING per session and the non-LIVE rows."""
import glob, os, re, sys, collections
root = "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup"
log = max(glob.glob(os.path.expanduser("~/Library/Logs/Roblox/*Studio*_last.log")), key=os.path.getmtime)
live = {}
for line in open(log, "rb"):
    m = re.search(rb"\[AUDSUM\] (\d+) (\d+) (\S+)", line)
    if m:
        live[m.group(3).decode()] = int(m.group(1))
def cs(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h
counts = collections.defaultdict(collections.Counter)
notes = []
# The Gamemode Selector build (a peer, 11-13) records its scripts in its own CHECKSUMS.tsv:
# path, before ("bytes/checksum" or "new"), after ("bytes/checksum"), session, UTC. Last row per path wins.
peer = {}
peer_tsv = "/Users/liamsantos/Roblox Splatoon/reference/gamemode_selector/build/CHECKSUMS.tsv"
if os.path.exists(peer_tsv):
    for line in open(peer_tsv):
        parts = line.rstrip("\n").split("\t")
        if len(parts) < 3 or line.startswith("#") or parts[0] in ("path", "Path"):
            continue
        aft = parts[2].split("/")[-1]
        if aft.isdigit():
            peer[parts[0]] = int(aft)
# Later after-copy folders (argv "session:relative/dir", in order; a later folder's copy of the same script wins), e.g.
#   python3 compare_sums.py audit-server:r5/after37 audit-server:r5/after6 audit-server:r5/after7
extra = collections.defaultdict(list)
for arg in sys.argv[1:]:
    sess_, d = arg.split(":", 1)
    extra[sess_].append(os.path.join(root, sess_, d))
def after_files(sess):
    files = {}
    for f in sorted(glob.glob(os.path.join(root, sess, "after", "*.lua"))):
        files[os.path.basename(f)[:-4]] = f
    for d in extra.get(sess, []):
        for f in sorted(glob.glob(os.path.join(d, "*.lua"))):
            files[os.path.basename(f)[:-4]] = f
    return [files[k] for k in sorted(files)]
for sess in ["audit-server", "audit-gameplay", "audit-hud-ui", "audit-lobby-ui", "lead"]:
    for f in after_files(sess):
        name = os.path.basename(f)[:-4]
        after = cs(open(f, "rb").read())
        before = None
        for cand in [os.path.join(root, sess, d, name + ".lua") for d in ("before", "pull", "tests")]:
            if os.path.exists(cand):
                before = cs(open(cand, "rb").read()); break
        key = "game." + name if not name.startswith("game.") else name
        lv = live.get(name.replace(" ", "_"))
        if lv is None:
            st = "MISSING"
        elif lv == after:
            st = "LIVE"
        elif before is not None and lv == before:
            st = "NOT PUSHED"
        elif peer.get(name) == lv:
            st = "PEER"  # changed after this session by the Gamemode Selector build, as its CHECKSUMS.tsv records
        else:
            st = "OTHER"
        counts[sess][st] += 1
        if st != "LIVE":
            notes.append(f"{st:10s} {sess:15s} {name} live={lv} after={after} before={before}")
print("live scripts in log:", len(live))
for s, c in counts.items():
    print(s, dict(c))
pc = collections.Counter()
for path, aft in peer.items():
    lv = live.get(path.replace(" ", "_"))
    st = "LIVE" if lv == aft else ("MISSING" if lv is None else "OTHER")
    pc[st] += 1
    if st != "LIVE":
        notes.append(f"{st:10s} {'gamemode-sel':15s} {path} live={lv} after={aft}")
if peer:
    print("gamemode-selector (peer)", dict(pc))
print("\n".join(notes))
