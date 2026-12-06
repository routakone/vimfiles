#!/bin/bash
# Removes a submodule: its entry in the index and in .gitmodules, its working
# tree, its section in .git/config and its clone in .git/modules. Also what is
# left of a submodule that is already gone from the index, as after a pull that
# removed it: then what took its place at the path stays. A path may be given
# from any directory and in any spelling.
set -eu

usage() {
  echo "usage: ${0##*/} [--force] <path of a submodule>..."
  echo "  --force  remove a submodule that has changes or files of its own"
}

die() {
  echo "${0##*/}: $*" >&2
  exit 1
}

force=
args=()
while [ $# -gt 0 ]; do
  case "$1" in
    -f|--force) force=--force ;;
    -h|--help) usage; exit 0 ;;
    --) shift; args+=("$@"); break ;;
    -*) echo "${0##*/}: unknown option: $1" >&2; usage >&2; exit 2 ;;
    *) args+=("$1") ;;
  esac
  shift
done
if [ ${#args[@]} -eq 0 ]; then
  usage >&2
  exit 2
fi

# no globbing in the paths given to git
export GIT_LITERAL_PATHSPECS=1

toplevel=$(git rev-parse --show-toplevel)
# Asked from git: .git is a file in a linked worktree and when this repository
# is a submodule itself.
modules=$(realpath -m -- "$(git rev-parse --git-path modules)")
# The worktrees share .git/config, and another one may still use the submodule.
linked=
if [ "$(git rev-parse --absolute-git-dir)" != "$(git rev-parse --path-format=absolute --git-common-dir)" ]; then
  linked=1
fi

# The paths as git has them: from the top of the repository.
paths=()
for arg in "${args[@]}"; do
  path=$(realpath -m --relative-to="$toplevel" -- "$arg")
  case "$path" in
    .|..|../*|/*) die "not in $toplevel: $arg" ;;
  esac
  paths+=("$path")
done
cd "$toplevel"

ask() {
  local ans=
  read -rp "$1 [y/N] " ans || true
  [ "$ans" = y ] || { echo "Skipped $2"; return 1; }
}

is_gitlink() {
  [ "$(git -c core.quotePath=false ls-files --format='%(objectmode) %(path)' -- "$1")" = "160000 $1" ]
}

is_tracked() {
  [ -n "$(git ls-files -- "$1" | head -n 1)" ]
}

# The name of the submodule at a path, from .gitmodules. It is the path, unless
# the submodule was added with --name or moved since.
name_in_gitmodules() {
  local entry
  [ -f .gitmodules ] || return 1
  while IFS= read -r -d '' entry; do
    if [ "${entry#*$'\n'}" = "$1" ]; then
      entry=${entry%%$'\n'*}
      entry=${entry#submodule.}
      printf '%s\n' "${entry%.path}"
      return 0
    fi
  done < <(git config -z -f .gitmodules --get-regexp '^submodule\..*\.path$')
  return 1
}

# The name of the submodule a working tree belongs to, from its .git file.
name_in_gitfile() {
  local line dir
  [ -f "$1/.git" ] || return 1
  IFS= read -r line < "$1/.git" || [ -n "$line" ] || return 1
  [ "${line#gitdir: }" != "$line" ] || return 1
  dir=$(cd "$1" && realpath -m -- "${line#gitdir: }")
  [ "${dir#"$modules"/}" != "$dir" ] || return 1
  printf '%s\n' "${dir#"$modules"/}"
}

has_config() {
  [ -z "$linked" ] && git config --local --get "submodule.$1.url" > /dev/null 2>&1
}

remove_config() {
  if [ -n "$linked" ]; then
    echo "A linked worktree: not touching submodule.$1 in the shared config"
  elif git config --local --remove-section "submodule.$1" 2> /dev/null; then
    echo "Removed submodule.$1 from the config"
  fi
}

remove_meta() {
  local dir="$modules/$1"
  [ -d "$dir" ] || return 0
  rm -rf -- "$dir"
  echo "Removed $dir"
  # the directories that held only this one
  dir=$(dirname "$dir")
  while [ "$dir" != "$modules" ] && rmdir -- "$dir" 2> /dev/null; do
    dir=$(dirname "$dir")
  done
}

# Fails rather than removes something that is not in the clone in .git/modules.
remove_worktree() {
  local path=$1 status
  [ -e "$path" ] || [ -L "$path" ] || return 0
  if [ -L "$path" ] || [ ! -d "$path" ]; then
    echo "Not a directory, leaving it: $path"
    return 0
  fi
  if [ -d "$path/.git" ]; then
    die "$path has a .git directory of its own, not removing it"
  fi
  if rmdir -- "$path" 2> /dev/null; then
    echo "Removed $path"
    return 0
  fi
  if [ -z "$force" ]; then
    # Without a .git file git would answer for this repository. Ignored files
    # do not count, as for git rm.
    if [ ! -f "$path/.git" ] || ! status=$(git -C "$path" status --porcelain 2> /dev/null) || [ -n "$status" ]; then
      die "$path has changes or files of its own, --force removes it"
    fi
  fi
  rm -rf -- "$path"
  echo "Removed $path"
}

check_name() {
  case "/$1/" in
    *//*|*/./*|*/../*) die "not a usable submodule name: '$1'" ;;
  esac
}

remove() {
  local path=$1 name

  if is_gitlink "$path"; then
    if [ -d "$path/.git" ]; then
      die "$path has a .git directory of its own, not removing it"
    fi
    name=$(name_in_gitmodules "$path") || name=$path
    check_name "$name"
    ask "Remove the submodule $path${force:+ (forced)}?" "$path" || return 0

    # Removes the working tree and the section of .gitmodules too, and stages
    # it all. Refuses when the submodule or .gitmodules has unstaged changes:
    # nothing is removed then.
    git rm ${force:+"$force"} -- "$path" || die "git rm failed, removed nothing of $path"
    remove_worktree "$path"
    remove_config "$name"
    remove_meta "$name"
    return 0
  fi

  # Not in the index. Something of a submodule may still be around. What is at
  # the path now may be something else that took its place and stays: files of
  # this repository, or a repository of its own.
  local in_gitmodules="" other=""
  if is_tracked "$path"; then
    other="tracked in this repository"
  elif [ -d "$path/.git" ]; then
    other="a repository of its own"
  fi
  if name=$(name_in_gitmodules "$path"); then
    in_gitmodules=1
  else
    name=$(name_in_gitfile "$path") || name=$path
  fi
  check_name "$name"
  if [ -z "$in_gitmodules" ] && ! has_config "$name" && [ ! -d "$modules/$name" ] \
      && ! name_in_gitfile "$path" > /dev/null; then
    die "not a submodule${other:+, $other}: $path"
  fi
  if [ -n "$other" ]; then
    ask "$path is $other now. Remove what is left of the submodule that was there?" "$path" || return 0
    echo "Left $path as it is"
  else
    ask "$path is not in the index. Remove what is left of the submodule${force:+ (forced)}?" "$path" || return 0
    remove_worktree "$path"
  fi
  if [ -n "$in_gitmodules" ]; then
    git config -f .gitmodules --remove-section "submodule.$name"
    echo "Removed submodule.$name from .gitmodules, not staged"
  fi
  remove_config "$name"
  remove_meta "$name"
}

for path in "${paths[@]}"; do
  remove "$path"
done
