install() {
  if ! command -v tree-sitter > /dev/null; then
    rustup update stable
    cargo +stable install --locked tree-sitter-cli
  fi
  # /usr/bin/nvim: the nvim in PATH may be a wrapper without network access.
  # install() returns false when a parser failed.
  nvim_batch /usr/bin/nvim "lua assert(require'nvim-treesitter'.install({ 'bash', 'c', 'diff', 'html', 'javascript', 'jsdoc', 'json', 'lua', 'luadoc', 'luap', 'markdown', 'markdown_inline', 'printf', 'python', 'query', 'regex', 'toml', 'tsx', 'typescript', 'vim', 'vimdoc', 'xml', 'yaml', 'latex', 'css', 'scss', 'svelte', 'typst', 'vue', 'go', 'rust'}):wait(300000), 'parser installation failed')"
}
