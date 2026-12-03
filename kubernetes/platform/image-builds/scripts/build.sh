# Step "build": build the Dockerfile (stage $TARGET if set) with BuildKit (rootless, daemonless: buildkitd runs only for this build) and
# push <registry>/<image>:<short commit> and :<branch>. Layer cache: <registry>/<image>:buildcache.
# Writes /tmp/image and /tmp/digest - the step's outputs.
set -eu
tag=$(echo "$COMMIT" | cut -c1-7)
moving=$(echo "$BRANCH" | tr '/' '-')
ctx=/workspace/src/$CONTEXT
dockerfile=$ctx/$DOCKERFILE
# Trust the cluster CA (trust-manager's ConfigMap cluster-ca) for the registry only.
cat > /home/user/buildkitd.toml <<TOML
[registry."$REGISTRY"]
  ca = ["/cluster-ca/ca.crt"]
TOML
export BUILDKITD_FLAGS="--oci-worker-no-process-sandbox --config=/home/user/buildkitd.toml"
buildctl-daemonless.sh build \
  --frontend dockerfile.v0 \
  --local context="$ctx" \
  --local dockerfile="$(dirname "$dockerfile")" \
  --opt filename="$(basename "$dockerfile")"   ${TARGET:+--opt "target=$TARGET"} \
  --opt label:org.opencontainers.image.source="https://github.com/$REPO" \
  --opt label:org.opencontainers.image.revision="$COMMIT" \
  --output "type=image,\"name=$REGISTRY/$IMAGE:$tag,$REGISTRY/$IMAGE:$moving\",push=true" \
  --import-cache "type=registry,ref=$REGISTRY/$IMAGE:buildcache" \
  --export-cache "type=registry,ref=$REGISTRY/$IMAGE:buildcache,mode=max,image-manifest=true,oci-mediatypes=true" \
  --metadata-file /tmp/metadata.json
digest=$(sed -n 's/.*"containerimage.digest" *: *"\([^"]*\)".*/\1/p' /tmp/metadata.json)
echo "$REGISTRY/$IMAGE:$tag" > /tmp/image
echo "$digest" > /tmp/digest
echo "Pushed $REGISTRY/$IMAGE:$tag and :$moving ($digest)"
