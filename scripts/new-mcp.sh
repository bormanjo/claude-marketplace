#!/usr/bin/env bash
# Scaffold a new MCP server plugin (plugins/mcp-<name>/) and register it in marketplace.json.
# Usage: scripts/new-mcp.sh <name>
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

usage() {
  echo "Usage: $0 <name>   (kebab-case; plugin becomes mcp-<name>)" >&2
  exit 1
}

[ "$#" -eq 1 ] || usage
NAME="$1"

if ! [[ "$NAME" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
  echo "Error: '$NAME' is not kebab-case." >&2
  usage
fi

PLUGIN="mcp-$NAME"
DEST="$REPO_ROOT/plugins/$PLUGIN"
TEMPLATE="$REPO_ROOT/templates/mcp-plugin"
MARKETPLACE="$REPO_ROOT/.claude-plugin/marketplace.json"

if [ -e "$DEST" ]; then
  echo "Error: $DEST already exists." >&2
  exit 1
fi

# Copy the template and substitute placeholders.
cp -R "$TEMPLATE" "$DEST"
sed -i "s/<PLUGIN_NAME>/$PLUGIN/g" "$DEST/.claude-plugin/plugin.json"
sed -i "s/<SERVER_NAME>/$NAME/g" "$DEST/.mcp.json"

# Register the plugin in marketplace.json (JSON round-trip preserves existing fields).
if command -v python3 >/dev/null 2>&1; then
  PLUGIN="$PLUGIN" NAME="$NAME" python3 - "$MARKETPLACE" <<'PY'
import json, os, sys
path = sys.argv[1]
plugin, name = os.environ["PLUGIN"], os.environ["NAME"]
with open(path) as f:
    data = json.load(f)
plugins = data.setdefault("plugins", [])
if any(p.get("name") == plugin for p in plugins):
    sys.exit(f"Error: '{plugin}' is already listed in marketplace.json")
plugins.append({
    "name": plugin,
    "source": f"./plugins/{plugin}",
    "description": f"MCP server: {name}.",
})
with open(path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PY
  echo "Registered $PLUGIN in .claude-plugin/marketplace.json"
else
  echo "python3 not found; add this entry to the 'plugins' array in marketplace.json manually:" >&2
  echo "  { \"name\": \"$PLUGIN\", \"source\": \"./plugins/$PLUGIN\", \"description\": \"MCP server: $NAME.\" }" >&2
fi

echo "Created MCP plugin: plugins/$PLUGIN/"
echo "Next:"
echo "  1. Edit plugins/$PLUGIN/.mcp.json (set the real command/args)"
echo "  2. Edit the description in plugins/$PLUGIN/.claude-plugin/plugin.json"
echo "  3. Install with /plugin install $PLUGIN@bormanjo (after /plugin marketplace update)"

# Validate the result.
"$SCRIPT_DIR/validate.sh"
