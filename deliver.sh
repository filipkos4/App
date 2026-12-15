#!/bin/bash
set -eo pipefail
export previous=$(gh api "repos/$GITHUB_REPOSITORY/contents/$1?ref=ios-build-v2" --jq .sha 2>/dev/null || true)
python3 - "$1" <<'PY' | gh api --method PUT "repos/$GITHUB_REPOSITORY/contents/$1" --input - --jq '.content.path'
import base64,json,sys,os
filename=sys.argv[1]
body=dict(message="Save Luma "+filename,branch="ios-build-v2",content=base64.b64encode(open(filename,'rb').read()).decode())
if len(os.getenv('previous','')) == 40: body['sha']=os.environ['previous']
print(json.dumps(body))
PY
