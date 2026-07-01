---
description: Scaffold a new MCP server plugin in this marketplace repo. Use when the user wants to add an MCP server (or asks to "add an MCP", "wrap a server", "create an mcp plugin").
---

# Add an MCP server plugin

Each MCP server is its own plugin under `plugins/mcp-<name>/`, and it must also be listed in the
root `marketplace.json`.

## Steps

1. Pick a kebab-case server name, e.g. `github`. The plugin becomes `mcp-github`.
2. Prefer the script when a shell is available — it copies the template, sets the plugin name,
   appends the marketplace entry, and validates:

   ```bash
   ./scripts/new-mcp.sh <name>
   ```

3. If scaffolding by hand instead:
   - Copy `templates/mcp-plugin/` to `plugins/mcp-<name>/`.
   - In `plugins/mcp-<name>/.claude-plugin/plugin.json`, set `"name": "mcp-<name>"` and a real description.
   - In `plugins/mcp-<name>/.mcp.json`, replace `<SERVER_NAME>` and set the real `command`/`args`.
     Use `${CLAUDE_PLUGIN_ROOT}` for any path into the plugin's own files (see `plugins/mcp-example/README.md`).
   - Add an entry to the `plugins` array in `.claude-plugin/marketplace.json`:

     ```json
     { "name": "mcp-<name>", "source": "./plugins/mcp-<name>", "description": "..." }
     ```

     `source` is a relative path from the repo root and must start with `./`.
4. Validate: `./scripts/validate.sh` (or `claude plugin validate .`).
5. Install/enable with `/plugin install mcp-<name>@bormanjo` (after `/plugin marketplace update`).

Never commit credentials; reference environment variables or an `env` block for secrets.
