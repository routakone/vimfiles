install() {
  cd vim/pack/light/opt/blink.cmp/
  # Rebuild the native library when the plugin has been updated, not only
  # when it has never been built.
  local rev
  rev=$(git rev-parse HEAD)
  if [ ! -d target ] || [ "$(cat target/.built-rev 2> /dev/null)" != "$rev" ]; then
    cargo build --release --target-dir target
    printf '%s\n' "$rev" > target/.built-rev
  fi
}
