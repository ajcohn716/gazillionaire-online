#!/usr/bin/env bash
set -euo pipefail
[[ $DRAFT =~ ^[0-9]+$ && $DIGEST =~ ^[0-9a-f]{64}$ ]]
repo="repos/$GITHUB_REPOSITORY"
[[ $GITHUB_REPOSITORY == ajcohn716/gazillionaire-online || $(gh api "$repo" --jq .visibility) == private ]]
release="$repo/releases/$DRAFT"
metadata=$(gh api "$release")
tag=$(jq -er --arg sha "$GITHUB_SHA" '
    select(.draft and .prerelease and .target_commitish == $sha and (.assets|length) == 2)
    | .tag_name' <<< "$metadata")
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+-alpha\.[0-9]+-steam\.[0-9]+$ ]]
exe="gazillionaire-online-${tag#v}-setup.exe"
mkdir -p build/draft
cd build/draft
for name in "$exe" "$exe.sha256"; do
    id=$(jq -er --arg name "$name" '.assets[] | select(.name == $name) | .id' <<< "$metadata")
    gh api "$repo/releases/assets/$id" -H 'Accept: application/octet-stream' > "$name"
done
printf '%s  %s\n' "$DIGEST" "$exe" | cmp - "$exe.sha256"
sha256sum --check "$exe.sha256"
if [[ $1 == publish ]]; then
    gh api --method PATCH "$release" -F draft=false -F prerelease=true --jq .html_url
fi
