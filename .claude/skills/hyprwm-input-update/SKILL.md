---
name: hyprwm-input-update
description: Refresh the Hypr* flake inputs in this repo's flake.nix to their latest release tag (or the latest commit when no tag covers it yet), and keep the branch rebased on hyprwm/hyprnix's upstream main. Use whenever asked to "update the hyprwm/hyprnix inputs", "update again", "check if <package> can be updated", or before pushing input-bump work on this branch.
---

# Hypr* input update

This repo pins ~20 packages from the hyprwm GitHub org (aquamarine, hyprcursor,
hyprgraphics, hypridle, hyprland, hyprland-guiutils, hyprland-protocols,
hyprland-qt-support, hyprlang, hyprlauncher, hyprlock, hyprpaper, hyprpicker,
hyprpolkitagent, hyprpwcenter, hyprshutdown, hyprsunset, hyprtoolkit, hyprutils,
hyprwayland-scanner, hyprwire, xdph/xdg-desktop-portal-hyprland) as flake inputs in
`flake.nix`. This repo is itself a fork of `hyprwm/hyprnix` (remote `upstream`,
branch `main`); upstream runs the same kind of bump continuously via CI, so this
repo's own work is usually a small delta on top of it, not a from-scratch bump.

## Decision rule for each input

For each input, resolve its current pin (tag or raw commit) against the local
checkout:

1. If a newer release tag exists beyond the current pin, that's a candidate bump.
2. If the pin is already past the latest tag (no newer tag exists at all), leave
   it on the commit it's on. Don't chase raw upstream HEAD for freshness's sake;
   a FIXME comment in flake.nix usually marks these ("pin once GCC 15 -> 16
   releases" etc.) — that's expected, and matches upstream's own convention.
3. Only hyprland itself has ever had gcc15→gcc16 stdenv-specific commits
   (`27aacde4e9b5d36563dd1d13ca63e5e0fa9647b2` and the follow-up `82729db33`).
   None of the other hyprwm repos have had a stdenv-specific commit — don't go
   looking for one in them.

Use local checkouts at `/home/dzrodriguez/projects/git.shymega.org.uk/hyprwm/<repo>`
(note: `hyprland` → `Hyprland`, `xdph` → `xdg-desktop-portal-hyprland`) to check
ancestry with `git merge-base --is-ancestor`, rather than trusting tag dates alone.
`check-updates.sh` (next to this file) automates this: run it from the repo root
with `flake.nix` and the hyprwm checkouts dir as arguments (both optional, default
to this repo's layout). It prints one line per input: the current pin, the latest
tag, the latest commit, and a verdict. Lines worth reporting back to the user are
`NEWER TAG AVAILABLE` and `UNRESOLVABLE`/`MISSING`; everything else needs no change.

For a repo with no local checkout, fall back to
`git ls-remote --tags --sort=-v:refname https://github.com/hyprwm/<repo>`.

## Applying a bump

Ask before changing anything if it's not already clear the user wants the bump
applied (vs. just reported). To apply one: edit the single
`<input>.url = "github:hyprwm/<repo>/<rev-or-tag>";` line in `flake.nix`, then run
`nix flake lock` (never `nix flake update`, which would also move unrelated
inputs) to regenerate `flake.lock` in lockstep.

## hyprtoolkit is a known special case

hyprtoolkit v0.7.0+ dropped `wayland` from its Nix `buildInputs` while
`CMakeLists.txt` still does `pkg_check_modules(... wayland-client ...)` directly,
so `nix build .#hyprtoolkit` fails standalone in this repo at those versions. This
is a real upstream regression. The fix lives in the `nixfigs-pkgs` sibling repo's
overlay (`overlays/hyprland/default.nix`), which patches `buildInputs` back in and
relinks every dependent package (hyprland, hyprland-guiutils, hyprlauncher,
hyprpaper, hyprpolkitagent, hyprpwcenter, hyprshutdown, xdg-desktop-portal-hyprland)
onto that one patched derivation. If you touch that overlay, keep the patch applied
at exactly one `overrideAttrs` call site reused by every consumer — applying it
twice produces two differently-`drvPath`d "hyprtoolkit" derivations silently
sharing a name, which is a real bug that happened once already.

## Rebasing onto upstream

```
git fetch upstream
git rebase upstream/main
```

Because upstream bumps the same inputs on its own schedule, conflicts in
`flake.nix`/`flake.lock` are common and usually mean upstream already did (or
superseded) the bump this branch made. Check which side is actually newer with
`git merge-base --is-ancestor` on the two revs in conflict before resolving —
don't assume "ours" or "theirs" is correct by default. If upstream's side turns
out to be a strict superset, `git checkout --ours -- flake.nix flake.lock` during
the rebase (here "ours" means the upstream commit being rebased onto) and
regenerate the lock with `nix flake lock` rather than hand-resolving the lockfile
conflict markers; if the commit's net diff against upstream is then empty, the
rebase drops it automatically. Re-run the update check on top of the rebased tip
afterward to catch anything newer than upstream's last run.

## Commit hygiene

This repo's CLAUDE.md asks for small incremental commits while working, squashed
into logical commits before the branch is considered done. Build verification
(e.g. `nix build .#<pkg>` for whatever was bumped) and any history-rewriting or
force-push step are each actions the user may want to review case by case — check
with them rather than assuming the previous turn's instruction still applies.

Run the `no-external-refs` skill's check before committing or pushing — these
commit messages reference `hyprwm/<repo>` constantly, and bare `owner/repo#N` or
`owner/repo@sha` forms autolink on GitHub.
