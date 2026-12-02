---
name: Config Repo
description: Use whenever creating, editing, moving, or linking any config for this machine, especially anything in ~/config, ~/.config, /etc, or /etc/nixos. Explains that ~/config only holds symlinks to the real live configs and how to register new links in script.sh.
---

# ~/config is a link farm, not a config directory

`~/config` is a git-tracked dotfiles repo (`https://github.com/LJK2git/dot-files.nix`). It is a **backup and browse point**, not where configs actually live. Almost every top-level entry is a symlink to the real live file or directory that the program reads.

```
~/config/hypr      -> ~/.config/hypr
~/config/kitty     -> ~/.config/kitty
~/config/flake.nix -> /etc/nixos/flake.nix
~/config/.bashrc   -> ~/.bashrc
```

Because they are symlinks, editing through `~/config/...` edits the real config. That is intended.

## The rules

### 1. Search before you create

Before adding a config, look for the real one:

- `~/.config/<name>/` (most user configs)
- `/etc/nixos/` (NixOS)
- `/etc/` (system configs, e.g. `/etc/tlp.conf`)
- `$HOME` (dotfiles like `~/.bashrc`)

If a config already exists, **do not create a new one inside `~/config`**. Link the existing one.

### 2. Add existing configs as symlinks

```sh
ln -s ~/.config/dunst ~/config/dunst
```

- The source is the real live path; the repo entry is the symlink.
- The repo entry's name must be the **basename** of the source (`~/.config/dunst` -> `dunst`). `script.sh` derives entry names with `basename`.
- Prefer linking a whole config directory over individual files, so the entry names stay aligned with `script.sh`.
- Do **not** copy the config into `~/config` with `cp`, and do not create a regular file there.

### 3. Register the source in script.sh

`~/config/script.sh` backs the repo up. Its `SOURCES` array lists the **real live locations**:

```sh
SOURCES=(
  ...
  "$HOME/.config/dunst"
)
```

Every new symlink needs its live source added to `SOURCES`. The backup only knows about paths listed there. Without the entry, the new config is skipped, not backed up, and the symlink may be lost when the script rebuilds the repo.

What the script does, so this makes sense:

1. For each source, it removes the repo entry and `cp -rL` copies the real content in (the `-L` follows links, so real content is copied).
2. It then runs `git add -A`, commits, and pushes.
3. On exit, a trap deletes the copied content and recreates every repo entry as a symlink back to its source.

That also means:

- Never run `script.sh` just to "test" a link: it commits and pushes. Run it only when a backup is wanted or the user asks.
- Two sources with the same basename collide in the repo; link a directory or rename so basenames are unique.
- Do not add `~/.config/dunst` as a source while `~/.config/dunst` is itself a symlink to `~/config/dunst`; that creates a symlink cycle.

### 4. Only create a brand-new config when nothing exists

If the user asks for something with no config anywhere:

- Create it at the live location that reads it (e.g. `~/.config/dunst/dunstrc`), never as a regular file in `~/config`.
- Link it into `~/config` and add the source to `SOURCES`.
- Repo-only artifacts are the exception and stay as regular files: `script.sh`, `README.md`, docs, notes, and skills.

### 5. Finding a real file that should be a link

If a top-level `~/config` entry is a real file or directory instead of a symlink, it is out of pattern. Reconcile it:

1. Compare it with the live location and merge any newer content into the live location.
2. Replace the repo entry with a symlink to the live location.
3. Add the live location to `SOURCES`.

## Worked example: "add a dunst config"

The user asks to add or create a dunst config.

1. It already exists at `~/.config/dunst/dunstrc`. Use it; do not write a new `~/config/dunst/dunstrc`.
2. Make sure `~/.config/dunst` holds the real content and `~/config/dunst` is a symlink to it:

   ```sh
   ln -s ~/.config/dunst ~/config/dunst
   ```

3. Add the source to `~/config/script.sh`:

   ```sh
   "$HOME/.config/dunst"
   ```

4. The next backup copies the real `dunstrc` into the repo, commits it, and restores the symlink.

Current state to be aware of: `~/config/dunst` is currently a real directory and `~/.config/dunst` points at it (reverse direction). If you touch dunst, normalize it to the pattern above before adding it to `SOURCES`; otherwise the script creates a cycle.

## Checklist

- [ ] Did I search `~/.config`, `/etc`, `/etc/nixos`, and `$HOME` first?
- [ ] Is the repo entry a symlink to the real live path, named after the basename of that path?
- [ ] Did I add that exact live path to `SOURCES` in `~/config/script.sh`?
- [ ] Did I avoid copying real configs into `~/config` or writing fresh configs there?
- [ ] Does `readlink ~/config/<entry>` point at the live path, and does `bash -n ~/config/script.sh` pass?
