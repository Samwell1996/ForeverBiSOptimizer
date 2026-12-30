#!/usr/bin/env bash
set -euo pipefail

fail() { echo "$1" >&2; exit 1; }
version=$(sed -n 's/^## Version: //p' ForeverBiSPlanner/ForeverBiSPlanner.toc)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Invalid TOC version"
case "$GITHUB_REF_NAME" in
  "v$version-alpha") channel=alpha ;;
  "v$version-beta") channel=beta ;;
  "v$version") channel=release ;;
  *) fail "Expected v$version, v$version-alpha or v$version-beta" ;;
esac
[[ ${CF_PROJECT_ID:-} =~ ^[1-9][0-9]*$ ]] || fail "Set CF_PROJECT_ID"
[[ ${CF_GAME_VERSION_ID:-} =~ ^[1-9][0-9]*$ ]] || fail "Set CF_GAME_VERSION_ID for Forever 1.60.1"
: "${CF_API_TOKEN:?Set the CF_API_TOKEN Actions secret}"

api=https://wow.curseforge.com/api
request() {
  curl --silent --show-error --fail --max-time 90 -H "X-Api-Token: $CF_API_TOKEN" "$@"
}
request "$api/game/versions" |
  jq -e --argjson id "$CF_GAME_VERSION_ID" 'any(.[]; .id == $id and .name == "1.60.1")' >/dev/null ||
  fail "Cannot verify WoW 1.60.1 on CurseForge. Check token and version ID."

name="ForeverBiSPlanner-$GITHUB_REF_NAME"
metadata=$(jq -cn --arg name "$name" --arg channel "$channel" \
  --argjson id "$CF_GAME_VERSION_ID" --rawfile notes CHANGELOG.md \
  '{displayName:$name, releaseType:$channel, gameVersions:[$id], changelog:$notes, changelogType:"markdown"}')
request "$api/projects/$CF_PROJECT_ID/upload-file" \
  --form-string "metadata=$metadata" -F "file=@ForeverBiSPlanner.zip;filename=$name.zip" |
  jq -er '.id | select(type == "number") | "Uploaded CurseForge file \(.)"'
