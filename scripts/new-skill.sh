#!/usr/bin/env bash
# Scaffold a new skill inside the bormanjo-skills plugin.
# Usage: scripts/new-skill.sh <skill-name>
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

usage() {
  echo "Usage: $0 <skill-name>   (kebab-case: lowercase letters, digits, hyphens)" >&2
  exit 1
}

[ "$#" -eq 1 ] || usage
NAME="$1"

if ! [[ "$NAME" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
  echo "Error: '$NAME' is not kebab-case." >&2
  usage
fi

DEST_DIR="$REPO_ROOT/plugins/bormanjo-skills/skills/$NAME"
DEST="$DEST_DIR/SKILL.md"
TEMPLATE="$REPO_ROOT/templates/skill/SKILL.md"

if [ -e "$DEST" ]; then
  echo "Error: $DEST already exists." >&2
  exit 1
fi

mkdir -p "$DEST_DIR"
sed "s/<SKILL_NAME>/$NAME/g" "$TEMPLATE" > "$DEST"

echo "Created skill: plugins/bormanjo-skills/skills/$NAME/SKILL.md"
echo "Next:"
echo "  1. Edit the description: and body in $DEST"
echo "  2. Run: scripts/validate.sh"
echo "  3. Invoke as /bormanjo-skills:$NAME (after /reload-plugins or reinstall)"
