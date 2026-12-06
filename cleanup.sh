#!/bin/bash
# Removes what is left of the submodules that are gone from the repository, as
# after a pull that removed plugins: git leaves their working trees, their
# sections in .git/config and their clones in .git/modules.
# remove_submodule.sh asks about each. --force is passed to it.
set -eu

force=()
for arg; do
  case "$arg" in
    -f|--force) force=(--force) ;;
    *) echo "usage: ${0##*/} [--force]" >&2; exit 2 ;;
  esac
done

cd "$(dirname "$0")"

rc=0
remove() {
  ./remove_submodule.sh "${force[@]}" -- "$1" || rc=1
}

known() {
  [ -f .gitmodules ] && git config -f .gitmodules --get "submodule.$1.path" > /dev/null 2>&1
}

# The untracked working trees. Not from git clean: it lists a repository within
# this one only with -ff.
mapfile -d '' -t untracked < <(git ls-files -z --others --directory)
for path in "${untracked[@]}"; do
  path=${path%/}
  [ -f "$path/.git" ] || continue
  remove "$path"
done

# What has no working tree any more: the sections of the config and the clones.
names=()
# The worktrees share the config: what this one does not have, another may.
if [ "$(git rev-parse --absolute-git-dir)" = "$(git rev-parse --path-format=absolute --git-common-dir)" ]; then
  while IFS= read -r -d '' entry; do
    entry=${entry%%$'\n'*}
    entry=${entry#submodule.}
    names+=("${entry%.url}")
  done < <(git config --local -z --get-regexp '^submodule\..*\.url$')
fi
modules=$(git rev-parse --git-path modules)
if [ -d "$modules" ]; then
  # a clone has a HEAD; its own submodules are within it
  while IFS= read -r -d '' dir; do
    names+=("${dir#"$modules"/}")
  done < <(find "$modules" -mindepth 1 -type d -exec test -f '{}/HEAD' \; -print0 -prune)
fi
if [ ${#names[@]} -gt 0 ]; then
  mapfile -d '' -t names < <(printf '%s\0' "${names[@]}" | sort -zu)
  for name in "${names[@]}"; do
    known "$name" || remove "$name"
  done
fi

left=$(git clean -nd)
if [ -n "$left" ]; then
  echo "Untracked and not of a submodule, by git clean -nd:"
  printf '%s\n' "$left"
fi
exit "$rc"
