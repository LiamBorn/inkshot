#!/bin/zsh
# rebuild the page and print the artifact `files` list
cd "$(dirname "$0")"
python3 content.py >/dev/null && python3 build.py
python3 -c "
import os,json
fs=['fonts/'+f for f in sorted(os.listdir('fonts'))]+['media/'+f for f in sorted(os.listdir('media'))]
print(json.dumps([{'path':f} for f in fs]))"
