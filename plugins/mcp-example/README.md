# mcp-example

Template plugin that wraps a single MCP server. Copy it to `plugins/mcp-<name>/`
(the `scripts/new-mcp.sh` helper does this for you) and edit `.mcp.json`.

## Two ways to define the server

**External command** (what `.mcp.json` ships with) — run a published server via `npx`:

```json
{
  "mcpServers": {
    "example": { "command": "npx", "args": ["-y", "@modelcontextprotocol/server-everything"] }
  }
}
```

**Local server code** — if you write the server yourself inside this plugin, reference it
with `${CLAUDE_PLUGIN_ROOT}` so the path resolves after the plugin is copied to the cache:

```json
{
  "mcpServers": {
    "example": {
      "command": "node",
      "args": ["${CLAUDE_PLUGIN_ROOT}/server/index.js"]
    }
  }
}
```

Put any secrets in an `env` block or reference environment variables the user already has set;
do not commit credentials.
