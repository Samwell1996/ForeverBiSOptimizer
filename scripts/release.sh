#!/usr/bin/env bash
# release.sh status   prints release=true if the TOC version has no tag yet
# release.sh check    checks the version, its notes and the CurseForge settings
# release.sh publish  the same, then publishes the Optimizer package on CurseForge and GitHub
set -euo pipefail

fail() { echo "$1" >&2; exit 1; }
version=$(sed -n 's/^## Version: //p' ForeverBiSPlanner/ForeverBiSPlanner.toc | tr -d '\r')
[[ $version =~ ^([0-9]+\.[0-9]+\.[0-9]+)(-(alpha|beta)[0-9]*)?$ ]] || fail "Invalid TOC version: $version"
number=${BASH_REMATCH[1]}
channel=${BASH_REMATCH[3]:-release}
tag="v$version"

released() {
  local found
  found=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/$tag" --jq '.[].ref') || fail "Could not read the tags"
  grep -qxF "refs/tags/$tag" <<< "$found"
}
if [[ ${1:-} == status ]]; then
  if released; then echo "release=false"; else echo "release=true"; fi
  exit
fi
[[ ${1:-} == check || ${1:-} == publish ]] || fail "Use status, check or publish"

# The part of the changelog about this version. A beta shares the notes of the version it leads to.
notes=$(awk -v title="## $number" '/^## /{on=($0==title); next} on' CHANGELOG.md | sed '/./,$!d')
[[ -n $notes ]] || fail "CHANGELOG.md has nothing under ## $number"

[[ ${CF_PROJECT_ID:-} =~ ^[1-9][0-9]*$ ]] || fail "Set CF_PROJECT_ID"
[[ ${CF_GAME_VERSION_ID:-} =~ ^([1-9][0-9]*)?$ ]] || fail "Invalid CF_GAME_VERSION_ID"
: "${CF_API_TOKEN:?Set the CF_API_TOKEN Actions secret}"
api=https://wow.curseforge.com/api
request() {
  curl --silent --show-error --fail-with-body --max-time 90 -H "X-Api-Token: $CF_API_TOKEN" "$@"
}
versions=$(request "$api/game/versions") || fail "Could not load the CurseForge WoW versions: ${versions:0:300}"
game=$(jq -er --arg override "${CF_GAME_VERSION_ID:-}" '
  [.[] | select(.name == "1.60.1") | .id
   | select(type == "number" and . > 0)
   | select($override == "" or tostring == $override)] | unique
  | if length == 1 then .[0] else error("Missing or ambiguous WoW 1.60.1 ID: \(.)") end
' <<< "$versions") || {
  jq -c '[.[] | select(.name | startswith("1.6"))]' <<< "$versions" >&2 || true
  fail "Cannot verify Forever 1.60.1. Check CF_GAME_VERSION_ID."
}
echo "Version $version ($channel), CurseForge project $CF_PROJECT_ID, WoW 1.60.1 ID $game"
[[ $1 == publish ]] || exit 0

if released; then echo "$tag is already released"; exit 0; fi
file="ForeverBiSOptimizer-$version.zip"
cp ForeverBiSPlanner.zip "$file"
# The GitHub release stays a draft without a tag until CurseForge has the file, so a failed run can be repeated.
gh release delete "$tag" --repo "$GITHUB_REPOSITORY" --yes 2>/dev/null || true
pre=(); [[ $channel == release ]] || pre=(--prerelease)
gh release create "$tag" "$file" --repo "$GITHUB_REPOSITORY" --target "$GITHUB_SHA" --draft \
  --title "Forever BiS Optimizer $version" --notes "$notes" ${pre[@]+"${pre[@]}"}
metadata=$(jq -cn --arg name "Forever BiS Optimizer $version" --arg channel "$channel" --argjson id "$game" --arg notes "$notes" \
  '{displayName:$name, releaseType:$channel, gameVersions:[$id], changelog:$notes, changelogType:"markdown"}')
answer=$(request "$api/projects/$CF_PROJECT_ID/upload-file" --form-string "metadata=$metadata" -F "file=@$file") \
  || fail "CurseForge refused the file: $answer"
jq -er '.id | select(type == "number") | "Uploaded CurseForge file \(.)"' <<< "$answer" || fail "Unexpected answer: $answer"
gh release edit "$tag" --repo "$GITHUB_REPOSITORY" --draft=false
