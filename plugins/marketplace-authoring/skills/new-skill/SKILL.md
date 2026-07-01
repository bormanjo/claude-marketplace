---
description: Scaffold a new skill in this marketplace repo. Use when the user wants to add a skill to the bormanjo-skills plugin (or asks to "create a skill", "add a new skill").
---

# Add a skill to `bormanjo-skills`

Create a new skill inside the existing `bormanjo-skills` plugin. Because the skill lives in a
plugin that is already listed in `marketplace.json`, **no marketplace edit is needed**.

## Steps

1. Pick a kebab-case skill name (letters, digits, hyphens only), e.g. `commit-msg`.
2. Prefer the script when a shell is available — it copies the template and substitutes the name:

   ```bash
   ./scripts/new-skill.sh <skill-name>
   ```

3. If scaffolding by hand instead, create `plugins/bormanjo-skills/skills/<skill-name>/SKILL.md`
   by copying `templates/skill/SKILL.md`, then:
   - Replace every `<SKILL_NAME>` placeholder with the real name.
   - Write a specific, trigger-oriented `description:` in the frontmatter — this is what tells
     Claude when to invoke the skill, so name the situations/keywords that should trigger it.
   - Fill the body with the actual instructions for the skill.
4. Validate: `./scripts/validate.sh` (or `claude plugin validate .`).
5. The skill is invoked as `/bormanjo-skills:<skill-name>` once the plugin is (re)installed or
   `/reload-plugins` is run.

Do not create a separate plugin for a plain skill — only MCP servers get their own plugin here.
