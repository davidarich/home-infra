# Sourced: . /scripts/github-auth.sh <owner/name>
# Gets a 1-hour GitHub token, read-only and limited to that one repo, from the GitHub App (Secret github-app at
# /github-app) and configures git to send it - via environment variables, so it never appears in a command line,
# a URL or the workflow's outputs.
_repo=${1:?usage: . github-auth.sh <owner/name>}
_b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }
_now=$(date +%s)
_header=$(printf '{"alg":"RS256","typ":"JWT"}' | _b64url)
_payload=$(printf '{"iat":%d,"exp":%d,"iss":"%s"}' $((_now - 60)) $((_now + 540)) "$(cat /github-app/app-id)" | _b64url)
_sig=$(printf '%s.%s' "$_header" "$_payload" | openssl dgst -sha256 -sign /github-app/private-key.pem -binary | _b64url)
_token=$(curl -fsS -X POST \
  -H "Authorization: Bearer $_header.$_payload.$_sig" -H "Accept: application/vnd.github+json" \
  -d "{\"repositories\":[\"${_repo#*/}\"],\"permissions\":{\"contents\":\"read\"}}" \
  "https://api.github.com/app/installations/$(cat /github-app/installation-id)/access_tokens" \
  | sed -n 's/.*"token" *: *"\([^"]*\)".*/\1/p')
if [ -z "$_token" ]; then
  echo "No GitHub token for $_repo - is the GitHub App installed on it?" >&2
  exit 1
fi
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0=http.https://github.com/.extraheader
GIT_CONFIG_VALUE_0="Authorization: Basic $(printf 'x-access-token:%s' "$_token" | base64 -w0)"
export GIT_CONFIG_VALUE_0
unset _repo _now _header _payload _sig _token
