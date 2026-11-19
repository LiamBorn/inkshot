#!/bin/zsh
# upl.sh file:uuid ... — one at a time with a timeout and up to 3 tries each
for arg in "$@"; do f=${arg%%:*}; u=${arg##*:}; ok=0
  for t in 1 2 3; do r=$(curl -s -m 60 -X POST -F "file=@$f;type=image/png" "https://mcp.figma.com/mcp/upload/$u/submit?scaleMode=FILL&currentPageId=863%3A146"); if echo "$r" | grep -q '"success":true'; then ok=1; break; fi; done
  echo "$f $([ $ok = 1 ] && echo ok || echo FAIL)"; done
