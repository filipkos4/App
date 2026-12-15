#!/bin/bash
set -eo pipefail
python3 - "$1" <<'PY' | gh api --method PUT "repos/$GITHUB_REPOSITORY/contents/$1" --input - --jq '.content.path'
import base64,json,sys
filename=sys.argv[1]
print(json.dumps(dict(message="Save Luma "+filename,branch="ios-build-v2",content=base64.b64encode(open(filename,'rb').read()).decode())))
PY
