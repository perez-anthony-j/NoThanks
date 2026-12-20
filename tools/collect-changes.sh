#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
shopt -s nullglob
FILES=(changes/*.md)
(( ${#FILES[@]} )) || { echo "changes/ has no change files" >&2; exit 1; }
LEVEL=0
for f in "${FILES[@]}"; do
  case "$(head -n 1 "$f")" in
    "bump: patch") n=1 ;;
    "bump: minor") n=2 ;;
    "bump: major") n=3 ;;
    *) echo "$f: the first line must be 'bump: patch', 'bump: minor' or 'bump: major'" >&2; exit 1 ;;
  esac
  tail -n +2 "$f" | grep -q '[^[:space:]]' || { echo "$f: no change details after the bump line" >&2; exit 1; }
  (( n > LEVEL )) && LEVEL=$n
done
CURRENT="$(sed -n 's/^## \([0-9]\+\.[0-9]\+\.[0-9]\+\)$/\1/p' CHANGELOG.md | head -n 1)"
[[ -n "$CURRENT" ]] || { echo "CHANGELOG.md has no '## X.Y.Z' heading" >&2; exit 1; }
IFS=. read -r MAJOR MINOR PATCH <<< "$CURRENT"
case "$LEVEL" in
  3) VERSION="$((MAJOR + 1)).0.0" ;;
  2) VERSION="$MAJOR.$((MINOR + 1)).0" ;;
  1) VERSION="$MAJOR.$MINOR.$((PATCH + 1))" ;;
esac
NOTES="$(for f in "${FILES[@]}"; do printf '%s\n' "$(tail -n +2 "$f" | sed '/./,$!d')"; done)"
NOTES="$NOTES" awk -v v="$VERSION" '
  !done && /^## / { print "## " v "\n\n" ENVIRON["NOTES"] "\n"; done = 1 }
  { print }' CHANGELOG.md > CHANGELOG.md.tmp
mv CHANGELOG.md.tmp CHANGELOG.md
rm "${FILES[@]}"
echo "Moved ${#FILES[@]} change file(s) into CHANGELOG.md as $VERSION" >&2
echo "$VERSION"
