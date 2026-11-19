import json, os, glob
up = {}
for f in sorted(glob.glob("upl_*.json"), key=lambda s: int(s[4:-5])):
    for url, aid in json.load(open(f)).items():
        up[os.path.basename(url)[:-4]] = aid
json.dump(up, open("uploads.json", "w"), indent=1)
todo = [k for k in json.load(open("to_upload.json")) if k not in up]
print(len(up), "uploaded;", len(todo), "left; next:", todo[:5])
