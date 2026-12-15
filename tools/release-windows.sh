#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=${1:?Pass the GitHub owner/repository}
[[ $repo =~ ^[a-zA-Z0-9-]+/[a-zA-Z0-9_.-]+$ ]]
sha=$(git rev-parse HEAD)
[[ -z $(git status --porcelain) ]] || { echo "Commit changes before releasing"; exit 1; }
runtime=--private-runtime
if [[ $repo == ajcohn716/gazillionaire-online && ${2:-} == --public ]]; then
    runtime=--public-runtime
elif [[ $(gh api "repos/$repo" --jq .visibility) != private ]]; then
    echo "Public releases require ajcohn716/gazillionaire-online and --public"; exit 1
fi
[[ $(gh api "repos/$repo/commits/main" --jq .sha) == "$sha" ]] || { echo "Push HEAD to main first"; exit 1; }
python3 tools/package_windows.py --steam build/valve/sdk "$runtime" \
    --compiler build/llvm-mingw/bin/x86_64-w64-mingw32-clang++ | tee build/windows-build.log
read -r digest exe < <(tail -1 build/windows-build.log)
name=$(basename "$exe")
tag="v${name#gazillionaire-online-}"
tag=${tag%-setup.exe}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+-alpha\.[0-9]+-steam\.[0-9]+$ ]]
tests/ci.sh "$exe"
gh release create "$tag" --repo "$repo" --target "$sha" --draft --prerelease \
    --title "Windows Steam playtest $tag" --notes-file docs/windows-release.md "$exe" "$exe.sha256"
draft=$(gh api "repos/$repo/releases" --jq ".[] | select(.draft and .tag_name == \"$tag\") | .id")
[[ $draft =~ ^[0-9]+$ ]]
gh workflow run windows.yml --repo "$repo" --ref main -f draft="$draft" -f digest="$digest"
