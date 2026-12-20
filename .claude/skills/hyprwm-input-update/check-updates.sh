#!/usr/bin/env bash
# Report, per Hypr* flake input, whether a newer release tag is available
# than the one currently pinned in flake.nix.
#
# Usage: check-updates.sh [flake.nix path] [hyprwm checkouts dir]
set -uo pipefail

HYPRNIX_FLAKE="${1:-flake.nix}"
HYPRWM="${2:-/home/dzrodriguez/projects/git.shymega.org.uk/hyprwm}"

declare -A DIRNAME=(
  [aquamarine]=aquamarine
  [hyprcursor]=hyprcursor
  [hyprgraphics]=hyprgraphics
  [hypridle]=hypridle
  [hyprland]=Hyprland
  [hyprland-guiutils]=hyprland-guiutils
  [hyprland-protocols]=hyprland-protocols
  [hyprland-qt-support]=hyprland-qt-support
  [hyprlang]=hyprlang
  [hyprlauncher]=hyprlauncher
  [hyprlock]=hyprlock
  [hyprpaper]=hyprpaper
  [hyprpicker]=hyprpicker
  [hyprpolkitagent]=hyprpolkitagent
  [hyprpwcenter]=hyprpwcenter
  [hyprshutdown]=hyprshutdown
  [hyprsunset]=hyprsunset
  [hyprtoolkit]=hyprtoolkit
  [hyprutils]=hyprutils
  [hyprwayland-scanner]=hyprwayland-scanner
  [hyprwire]=hyprwire
  [xdph]=xdg-desktop-portal-hyprland
)

for input in "${!DIRNAME[@]}"; do
  dir="${DIRNAME[$input]}"
  repopath="$HYPRWM/$dir"
  if [ ! -d "$repopath/.git" ]; then
    echo "$input: MISSING local checkout at $repopath (fall back to 'git ls-remote --tags')"
    continue
  fi

  pinline=$(grep -oP "^\s*${input}\.url = \"github:hyprwm/[^/]+/\K[^\"]+" "$HYPRNIX_FLAKE")

  pushd "$repopath" >/dev/null
  git fetch origin --tags -q 2>/dev/null
  defbranch=$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@')
  [ -z "$defbranch" ] && defbranch=main
  latest_commit=$(git rev-parse "origin/$defbranch" 2>/dev/null)
  latest_tag=$(git -c versionsort.suffix=- tag --list 'v*' --sort=-v:refname | head -1)
  latest_tag_sha=""
  [ -n "$latest_tag" ] && latest_tag_sha=$(git rev-list -n1 "$latest_tag" 2>/dev/null)

  pinsha=$(git rev-parse "$pinline" 2>/dev/null)
  if [ -z "$pinsha" ]; then
    echo "$input: pin '$pinline' UNRESOLVABLE in local checkout"
    popd >/dev/null
    continue
  fi

  status="OK"
  if [ -n "$latest_tag_sha" ]; then
    if [ "$pinsha" = "$latest_tag_sha" ]; then
      status="OK (pin == latest tag $latest_tag)"
    elif git merge-base --is-ancestor "$pinsha" "$latest_tag_sha" 2>/dev/null; then
      status="NEWER TAG AVAILABLE -> $latest_tag ($latest_tag_sha)"
    elif git merge-base --is-ancestor "$latest_tag_sha" "$pinsha" 2>/dev/null; then
      status="OK (pin already past latest tag $latest_tag, no newer tag)"
    else
      status="DIVERGED vs latest tag $latest_tag -- manual look"
    fi
  else
    status="OK (no tags in repo)"
  fi

  echo "$input: pin=$pinline ($pinsha) | latest_tag=$latest_tag | latest_commit=$latest_commit | $status"
  popd >/dev/null
done
