# Step "check": is there a commit that isn't built yet?
# The image tag is the (short) commit that last changed the build context or the Dockerfile on the branch, so
# unrelated commits in the same repo don't cause rebuilds. Build if that tag isn't in the registry yet (or force).
# Writes /tmp/build (true/false) and /tmp/commit (full SHA) - the step's outputs.
set -euo pipefail
. /scripts/github-auth.sh "$REPO"
git clone --quiet --filter=blob:none --no-checkout --single-branch --branch "$BRANCH" \
  "https://github.com/$REPO.git" /tmp/src
cd /tmp/src
commit=$(git log -1 --format=%H -- "$CONTEXT" "$CONTEXT/$DOCKERFILE")
if [ -z "$commit" ]; then
  echo "No commit on $BRANCH touches $CONTEXT - check the context parameter." >&2
  exit 1
fi
tag=${commit:0:7}
code=$(curl -sS -o /dev/null -w '%{http_code}' --head --cacert /cluster-ca/ca.crt \
  -H 'Accept: application/vnd.oci.image.index.v1+json,application/vnd.oci.image.manifest.v1+json,application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.docker.distribution.manifest.v2+json' \
  "https://$REGISTRY/v2/$IMAGE/manifests/$tag")
case "$code" in
  200) build=false; echo "$REGISTRY/$IMAGE:$tag exists" ;;
  404) build=true; echo "$REGISTRY/$IMAGE:$tag not built yet" ;;
  *) echo "Unexpected HTTP $code from the registry" >&2; exit 1 ;;
esac
if [ "$FORCE" = true ]; then build=true; echo "force=true: building anyway"; fi
echo "$commit" > /tmp/commit
echo "$build" > /tmp/build
