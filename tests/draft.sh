#!/usr/bin/env bash
# Exercise the release gate offline with a fake GitHub CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
gate="$PWD/tools/check-draft.sh"
work=$(mktemp -d)
trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$work"' EXIT
cd "$work"
export GITHUB_REPOSITORY=owner/example GITHUB_SHA=abc DRAFT=123
export DIGEST=$(printf fixture | sha256sum | cut -d' ' -f1)
export name_fixture=gazillionaire-online-0.1.0-alpha.1-steam.3-setup.exe
gh() {
    case "$2" in
        repos/owner/example) echo "${visibility:-private}" ;;
        repos/*/*/releases/123)
            printf '{"draft":true,"prerelease":true,"target_commitish":"%s","tag_name":"v0.1.0-alpha.1-steam.3","assets":[{"id":1,"name":"%s"},{"id":2,"name":"%s.sha256"}]}' "${target:-abc}" "$name_fixture" "$name_fixture" ;;
        */assets/1) printf '%s' "${payload:-fixture}" ;;
        */assets/2) printf '%s  %s\n' "$DIGEST" "$name_fixture" ;;
        --method) [[ $3 == PATCH ]] && touch "$work/published" ;;
        *) exit 2 ;;
    esac
}
export -f gh
export work
"$gate" download
test ! -e published
for invalid in visibility=public target=other payload=altered; do
    if env "$invalid" "$gate" publish > negative.log 2>&1; then exit 1; fi
    test ! -e published
done
GITHUB_REPOSITORY=ajcohn716/gazillionaire-online visibility=public "$gate" publish
test -e published
echo 'PASS draft visibility, target and integrity checks'
