install() {
  cd "$L_GIT_ROOT"/vim/pack/light/opt/blink.cmp/
  # blink.cmp's own build() finds its checkout and commit through a .git
  # directory. In a submodule .git is a file, so build by hand and put the
  # library where blink.lib looks for one without a commit suffix.
  # Rebuild when the plugin has been updated, not only when it has never been
  # built.
  local rev lib=lib/libblink_cmp_fuzzy.so
  rev=$(git rev-parse HEAD)
  if [ ! -e "$lib" ] || [ "$(cat lib/.built-rev 2> /dev/null)" != "$rev" ]; then
    # the cargo of a rustup that has no toolchain yet only fails
    cargo --version > /dev/null 2>&1 || rustup default stable
    # --locked: the versions the plugin was released with, not the newest
    cargo build --release --locked --target-dir target
    mkdir -p lib
    # rename into place: a running nvim may have the old library mapped
    cp target/release/libblink_cmp_fuzzy.so "$lib.new"
    mv -f "$lib.new" "$lib"
    printf '%s\n' "$rev" > lib/.built-rev
  fi
}
