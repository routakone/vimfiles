#!/bin/bash

msg() {
  log info "$@"
}

error() {
  log error "$1"
  exit "${2:-1}"
}

warn() {
  log warn "$@"
}

warn_failed() {
  log warn "failed: $*"
}

log_prefix() {
  if [ -n "$1" ]; then
    g_log_prefix="$1: "
  else
    g_log_prefix=
  fi
}

log() {
  local prefix color='' nl='\n'
  if [ "$1" = -n ]; then
    nl=
    shift
  fi
  case "$1" in
    info)
      prefix='-- '
      color='32'
      ;;
    notice)
      prefix='-- '
      color='1'
      ;;
    warn)
      prefix='W- '
      color='33'
      ;;
    error)
      prefix='E- '
      color='31'
      ;;
  esac
  shift
  prefix="$prefix${g_log_prefix:-}"
  # no escape codes into a file or a pipe
  if [ -n "$color" ] && [ -t 2 ]; then
    printf "\033[${color}m%s\033[0m$nl" "$prefix$*" >&2
  else
    printf "%s$nl" "$prefix$*" >&2
  fi
}

# Tell which command stopped the calling script. Without this a script that dies
# of set -e leaves only the message of that command, if it even has one.
report_errors() {
  trap 'log error "${0##*/}: line $LINENO: $BASH_COMMAND (exit $?)"' ERR
}

# Ask before replacing something. --force and BATCH answer yes. The answer comes
# from stdin: in a loop that reads a pipe, give this the terminal.
confirm() {
  local ans=
  if [ "${OPT_FORCE:-}" = true ] || [ -n "${BATCH:-}" ]; then
    return 0
  fi
  read -rp"$1 [y/N] " ans || true
  [ "$ans" = y ]
}

link_verbose() {
  local target="$1" dst="$2"
  Lln "$target" "$dst" verb
}

Ltmpdir() {
  _RET="$(mktemp -d --tmpdir home.XXXXXXXXXXXXX)"
}

Ltmp() {
  _RET="$(mktemp --tmpdir home.XXXXXXXXXXXXX)"
}


prepare_gen() {
  local src="$1" dstname="$2" perm="$3" tmp
  shift 3
  # Write next to the destination and rename, so that a failure leaves the old
  # file as it was.
  tmp=$(mktemp -- "$dstname.XXXXXX")
  if ! { sed "$@" "$src" > "$tmp" && chmod "$perm" "$tmp"; }; then
    rm -f -- "$tmp"
    return 1
  fi
  if [ -h "$dstname" ] || [ -e "$dstname" ]; then
    if cmp -s -- "$tmp" "$dstname"; then
      rm -- "$tmp"
      return 0
    fi
    if ! confirm "overwrite '$dstname'?"; then
      rm -- "$tmp"
      warn "skipping $dstname"
      return 0
    fi
    cp -dpT --backup=numbered -- "$dstname" "$dstname".old
  fi
  msg "Install: $dstname"
  mv -f -- "$tmp" "$dstname"
}

install_file() {
  local "src=$1" "dst=$2"
  local verbose="${3:-yes}"

  if [ -h "$src" ]; then
    [ -h "$dst" ] && [ "$(readlink -- "$dst")" = "$(readlink -- "$src")" ] && return 0
  else
    if [ ! -h "$dst" ]; then
      if [ -f "$dst" ]; then
        cmp -s -- "$src" "$dst" && return 0
      elif [ -d "$dst" ]; then
        if ! confirm "replace directory '$dst'?"; then
          warn "skipping $dst"
          return 0
        fi
        mv -T --backup=numbered -- "$dst" "$dst".old
      fi
    fi
  fi
  if [ -h "$dst" ] || [ -e "$dst" ]; then
    if ! confirm "overwrite '$dst'?"; then
      warn "skipping $dst"
      return 0
    fi
    mv -T --backup=numbered -- "$dst" "$dst".old
  fi
  [ "$verbose" != silent ] && msg "Install: $dst"
  cp -diT --remove-destination --backup=numbered -- "$src" "$dst"
}

Lln() {
  local src="$1" dst="$2" dstdir='' linksrc=''
  local verbose="${3:-yes}"
  # in case some of the directories are symbolic links
  dstdir=$(readlink -m -- "$(dirname -- "$dst")")
  linksrc=$(realpath -m -s --relative-to "$dstdir" -- "$src")

  #TODO do something with a broken link?
  #if [ -h "$dst" ] && [ ! -e "$dst" ]; then
  #fi
  if [ -h "$dst" ] && [ "$(readlink -- "$dst")" = "$linksrc" ]; then
    return 0
  elif [ -d "$dst" ]; then
    if ! confirm "replace directory '$dst'?"; then
      warn "skipping $dst"
      return 0
    fi
    mv -T --backup=numbered -- "$dst" "$dst".old
  elif [ -h "$dst" ] || [ -e "$dst" ]; then
    if ! confirm "overwrite '$dst'?"; then
      warn "skipping $dst"
      return 0
    fi
    mv -T --backup=numbered -- "$dst" "$dst".old
  fi
  [ "$verbose" != silent ] && msg "Linking: $dst"
  ln -siT --backup=numbered -- "$linksrc" "$dst"
}

# Run the action of one module and leave its exit status in _RET. See run_modules.
run_module() {
  local _action="$1" _path="$2" _opts=$-
  module=${_path##*/}
  module=${module%.sh}
  # The status is read from $? and not with "||": inside that set -e would do
  # nothing, and it is what ends a module at its first failing command.
  set +e
  (
    case "$_opts" in *e*) set -e ;; esac
    # shellcheck source=/dev/null
    . "$_path"
    if ! is_func "$_action"; then
      log info "no $_action action for $module"
      exit 0
    fi
    log notice "$_action: $module"
    log_prefix "$module"
    "$_action"
  )
  _RET=$?
  case "$_opts" in *e*) set -e ;; esac
  if [ "$_RET" != 0 ]; then
    log warn "$module failed (exit $_RET)"
  fi
}

# Run the action function of every module of a directory, in the order of the
# file names. A module is a file <name>.sh that defines the function. Bash
# sources it in a subshell of the caller, which means that
# - it has the functions of this library and the variables of the caller,
#   exported or not, and the caller's working directory
# - what it changes (directory, variables, functions) is gone when it is done
# - with set -e in the caller, its first failing command ends it, also while it
#   is being sourced
# A failed module does not keep the others from running. Their names are left in
# g_failed_modules and 0 is returned even when there are some: the caller may
# have more to do before it gives up.
run_modules() {
  local moddir="$1" action="$2" f
  g_failed_modules=
  # a module without the action would run this one instead
  if is_func "$action"; then
    error "function $action already exists"
  fi
  for f in "$moddir"/*.sh; do
    [ -e "$f" ] || continue
    run_module "$action" "$f"
    if [ "$_RET" != 0 ]; then
      g_failed_modules="${g_failed_modules:+$g_failed_modules }$module"
    fi
  done
  if [ -n "$g_failed_modules" ]; then
    log error "$action failed in: $g_failed_modules"
  else
    log notice "$action: all modules ok"
  fi
}

is_func() {
  [ "$(type -t -- "$1")" = "function" ]
}
