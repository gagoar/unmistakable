#!/usr/bin/env bash
# Builds the zip that ChatGPT takes at Skills > Create > Upload from your computer.
# Run by .github/workflows/chatgpt-zip.yml, so the zip comes from a clean checkout and not from a laptop.
# The zip holds one skill folder at its root: asd-ste100/SKILL.md, with the linter inside it at asd-ste100/scripts/.
# Usage: scripts/build-chatgpt-zip.sh OUT.zip
set -euo pipefail

out_arg="${1:?usage: build-chatgpt-zip.sh OUT.zip}"
root="$(git rev-parse --show-toplevel)"
out="$(cd "$(dirname "$out_arg")" && pwd)/$(basename "$out_arg")"
plugin="plugins/unmistakable"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

# Only committed files go in, so a stray local file never ships.
git -C "$root" archive HEAD \
  "$plugin/skills/asd-ste100" "$plugin/scripts" \
  "$plugin/LICENSE" "$plugin/LICENSE-UPSTREAM" "$plugin/THIRD_PARTY_NOTICES.md" | tar -x -C "$stage"

src="$stage/$plugin"
skill="$stage/asd-ste100"
mkdir -p "$skill"
cp -R "$src/skills/asd-ste100/." "$skill/"
cp -R "$src/scripts" "$skill/scripts"
cp "$src/LICENSE" "$src/LICENSE-UPSTREAM" "$src/THIRD_PARTY_NOTICES.md" "$skill/"

# In the plugin, SKILL.md names the linter two folders above the skill. In the zip, the linter sits inside the skill folder.
# Each replacement must match, or the zip would send the reader to a path that does not exist.
replace() {
  local from="$1" to="$2" file="$skill/SKILL.md"
  grep -qF -- "$from" "$file" || { echo "SKILL.md no longer contains: $from" >&2; exit 1; }
  sed "s#$from#$to#g" "$file" > "$file.new" && mv "$file.new" "$file"
}
replace '<skill-dir>/../../scripts/ste-lint.ts' '<skill-dir>/scripts/ste-lint.ts'
replace 'the `scripts/` folder of the plugin (two folders above this skill)' 'the `scripts/` folder inside this skill'

# Same bytes for the same commit: one time stamp (the commit time), fixed file modes, sorted names.
commit_time="$(git -C "$root" log -1 --format=%ct)"
stamp="$(date -u -d "@$commit_time" +%Y%m%d%H%M.%S 2>/dev/null || date -u -r "$commit_time" +%Y%m%d%H%M.%S)"
find "$skill" -exec touch -t "$stamp" {} +
find "$skill" -type d -exec chmod 755 {} +
find "$skill" -type f -exec chmod 644 {} +

rm -f "$out"
(cd "$stage" && find asd-ste100 | LC_ALL=C sort | zip -X -q "$out" -@)
echo "built $out"
