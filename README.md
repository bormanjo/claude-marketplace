# bormanjo claude-marketplace

A personal [Claude Code plugin marketplace](https://code.claude.com/docs/en/plugin-marketplaces)
for skills and MCP servers. Add it once, then extend it whenever you want new capabilities.

## Layout

```
.claude-plugin/marketplace.json     # the catalog — every plugin is listed here
plugins/
  bormanjo-skills/                  # ONE plugin holding all general skills
    skills/<name>/SKILL.md
  marketplace-authoring/            # skills that scaffold new skills / MCP plugins
    skills/{new-skill,new-mcp}/SKILL.md
  mcp-<name>/                       # ONE plugin per MCP server
    .mcp.json
scripts/                           # new-skill.sh, new-mcp.sh, validate.sh
templates/                         # copy sources used by the scripts
```

Rule: only `plugin.json` goes in a plugin's `.claude-plugin/` directory. `skills/` and
`.mcp.json` live at the plugin **root**.

### Why this split

All plain skills share the single `bormanjo-skills` plugin (namespace `/bormanjo-skills:*`),
while each MCP server is its own plugin so servers can be installed/enabled independently. A
consequence: a skill that depends on a specific server installs separately from that server, so
write such skills to degrade gracefully and document which `mcp-<name>` plugin to enable.

## Consume the marketplace

```shell
/plugin marketplace add ./                     # register it (from this repo root)
/plugin install bormanjo-skills@bormanjo       # install a plugin
/plugin marketplace update                     # pull in changes after you commit
```

Test a single plugin without installing:

```bash
claude --plugin-dir ./plugins/bormanjo-skills
```

## Add a skill

```bash
./scripts/new-skill.sh <skill-name>            # scaffolds plugins/bormanjo-skills/skills/<name>/
```

or ask Claude in-session: `/marketplace-authoring:new-skill`. Then edit the generated
`SKILL.md` (especially its `description:`, which controls when Claude invokes it) and run
`./scripts/validate.sh`. Invoke it as `/bormanjo-skills:<name>`.

## Add an MCP server

```bash
./scripts/new-mcp.sh <name>                    # scaffolds plugins/mcp-<name>/ + registers it
```

or ask Claude in-session: `/marketplace-authoring:new-mcp`. Then edit
`plugins/mcp-<name>/.mcp.json` with the real `command`/`args`. Servers can be external
(`npx ...`) or local code referenced via `${CLAUDE_PLUGIN_ROOT}` — see
`plugins/mcp-example/README.md`. Never commit credentials.

## Validate

```bash
./scripts/validate.sh                          # wraps `claude plugin validate .`
```

## Versioning

Plugins intentionally omit a `version` field, so the git commit SHA is the version and every
commit ships as an update. Add an explicit `version` to a `plugin.json` later only if you want
controlled releases.
