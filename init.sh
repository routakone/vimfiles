#!/bin/bash

set -eu

cd "$(dirname "$0")"
export L_GIT_ROOT="$PWD"
export L_LIB_PATH="$L_GIT_ROOT"/lib

# Require full paths
vimpath="$HOME/.vim"
nvimpath="$HOME/.config/nvim"
modbase="$L_GIT_ROOT"/modules

. "$L_LIB_PATH/install.sh"
report_errors

OPT_FORCE=false
for arg; do
  case "$arg" in
    --force) OPT_FORCE=true ;;
    *) error "unknown argument: $arg (usage: init.sh [--force])" ;;
  esac
done

log notice "(Re)Initializing $(basename "$PWD") with:"
msg "vim path in $vimpath"
[ -n "${BATCH:-}" ] || read -rp"press key to continue" ans

if [ -d "$vimpath" ] && ! [ -L "$vimpath" ]; then
  [ -n "${BATCH:-}" ] || read -rp"Old .vim needs to be moved. Press key to back it up." ans
  mv -- "$vimpath" "$vimpath".old.bck
fi
link_verbose "$L_GIT_ROOT/vim" "$vimpath"
link_verbose "$L_GIT_ROOT/vim" "$nvimpath"
[ -d "$HOME/.vimrc.d" ] || mkdir "$HOME/.vimrc.d"


# Run Ex commands in nvim with the user's configuration and without a UI. A
# failing command fails the call: as a plain "+cmd" it would have nvim exit with
# 0, or stay open when the quit was chained after it. For the modules.
nvim_batch() {
  local nvim="$1" cmd rc=0 args=()
  shift
  for cmd; do
    args+=("+lua local ok, err = pcall(vim.cmd, [[$cmd]]) if not ok then io.stderr:write(err, '\n') vim.cmd.cquit() end")
  done
  "$nvim" --headless "${args[@]}" +qall || rc=$?
  # a headless nvim does not end its messages with a newline
  echo >&2
  return "$rc"
}

run_modules "$modbase" install

[ -z "$g_failed_modules" ] || error "failed modules: $g_failed_modules"
