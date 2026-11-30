---
name: Code Changes
description: Use every time you write, create, edit, or delete any code in any language or format, including bash, shell, Python, JavaScript, TypeScript, Nix, Lua, JSON, YAML, TOML, CSS, HTML, SQL, config files, and scripts. Requires showing the user every line you wrote, changed, or edited.
---

# Always show the code you changed

This skill applies to **every** code-related write, no matter how small or what language it is in: bash, shell scripts, Python, JS/TS, Nix, Lua, JSON, YAML, TOML, CSS, HTML, SQL, config files, dotfiles, and one-line fixes.

## Rule

After writing, creating, editing, or deleting code, **you must show the user all of the lines you wrote or changed, in the chat response**. Do not just describe the change, and do not leave it only in the file or tool output.

## What to include

For every file you touched, print the exact lines:

- **New file:** show the full file contents (or the whole newly added block if the file is very long — but never omit lines within the changed block).
- **Edited lines:** show each changed line with enough context to identify it, before and after when useful.
- **Deleted lines:** show what was removed.
- **Multiple files:** list each file path and its changed lines separately.

Use a fenced code block with the correct language tag and include the file path above it. Show the real, exact lines — no ellipses, no "..." placeholders, no paraphrasing.

## Format

````markdown
`path/to/file.sh`
```bash
<the exact lines written or changed>
```
````

## Checklist before you finish

- [ ] Every file I wrote or edited is listed by path.
- [ ] Every line I wrote, changed, or deleted is shown in the response.
- [ ] No lines are hidden behind a summary, ellipsis, or "rest unchanged".
- [ ] The shown lines match what is actually in the file.
