# Init container of step "build": check out exactly the commit "check" found, into /workspace/src.
set -euo pipefail
. /scripts/github-auth.sh "$REPO"
git clone --quiet --filter=blob:none --no-checkout --single-branch --branch "$BRANCH" \
  "https://github.com/$REPO.git" /workspace/src
git -C /workspace/src checkout --quiet "$COMMIT"
echo "Checked out $REPO@$COMMIT"
