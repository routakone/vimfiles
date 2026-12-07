-- The linters and the formatters: nvim-lint and conform. Loaded by init.lua.
-- The language servers are in mylsp.lua.
local lint = require('lint')
local parser = require('lint.parser')
local severity = vim.diagnostic.severity

-- Linters that nvim-lint does not come with.

-- /path/to/file:694:1: E003 Indent not multiple of 4
lint.linters.bashate = {
  cmd = 'bashate',
  stdin = false,
  stream = 'stdout',
  parser = parser.from_pattern('^[^:]+:(%d+):(%d+): (.+)$', { 'lnum', 'col', 'message' }, nil, {
    source = 'bashate',
    severity = severity.WARN,
  }),
}

-- zsh -n on the file. The linter of nvim-lint has zsh read /dev/stdin, which
-- it cannot open: the stdin that nvim gives a process is a socket.
-- file.zsh:5: parse error near `echo'
lint.linters.zsh_file = {
  cmd = 'zsh',
  args = { '--no-exec', '--no-rcs', '--no-globalrcs' },
  stdin = false,
  stream = 'stderr',
  parser = parser.from_pattern('^.+:(%d+): (.+)$', { 'lnum', 'message' }, nil, {
    source = 'zsh',
    severity = severity.ERROR,
  }),
}

-- xo is eslint with a configuration of its own, and writes what eslint writes
lint.linters.xo = function()
  local eslint = require('lint.linters.eslint')
  local local_binary = vim.fn.fnamemodify('./node_modules/.bin/xo', ':p')
  return {
    cmd = vim.uv.fs_stat(local_binary) and local_binary or 'xo',
    args = {
      '--reporter',
      'json',
      '--stdin',
      '--stdin-filename',
      function() return vim.api.nvim_buf_get_name(0) end,
    },
    stdin = true,
    stream = 'stdout',
    parser = function(output, bufnr)
      local diagnostics = eslint.parser(output, bufnr)
      for _, diagnostic in ipairs(diagnostics) do
        diagnostic.source = 'xo'
      end
      return diagnostics
    end,
  }
end

-- The fast linters only, as an editor wants them. The option is of
-- golangci-lint 2, it was --fast.
lint.linters.golangci_fast = function()
  local linter = vim.deepcopy(require('lint.linters.golangcilint'))
  if linter.args then
    -- before the path, which is the last one
    table.insert(linter.args, #linter.args, '--fast-only')
  end
  return linter
end

-- perl -c. It runs the BEGIN blocks of the file, so not for files of others.
-- syntax error at file.pl line 3, near "foo"
lint.linters.perl = {
  cmd = 'perl',
  args = { '-c', '-Mwarnings', '-Ilib' },
  stdin = false,
  stream = 'both',
  parser = function(output, bufnr)
    local lines = vim.split(vim.trim(output), '\n')
    -- what it says of a file that compiles are warnings
    local level = lines[#lines]:find('syntax OK', 1, true) and severity.WARN or severity.ERROR
    local path = vim.fs.normalize(vim.api.nvim_buf_get_name(bufnr))
    local diagnostics, seen = {}, {}
    for _, line in ipairs(lines) do
      local message, file, lnum = line:match('^(.-) at (.-) line (%d+)')
      -- not what it says of the modules the file uses, and one of a line
      if message and vim.fs.normalize(vim.fn.fnamemodify(file, ':p')) == path and not seen[lnum] then
        seen[lnum] = true
        table.insert(diagnostics, {
          lnum = tonumber(lnum) - 1,
          col = 0,
          message = message,
          severity = level,
          source = 'perl',
        })
      end
    end
    return diagnostics
  end,
}

-- The assemblers: file.asm:3: error: parser: instruction expected
local assembler_messages = parser.from_pattern('^.+:(%d+): ([^:]+): (.+)$', { 'lnum', 'severity', 'message' }, {
  error = severity.ERROR,
  Error = severity.ERROR,
  fatal = severity.ERROR,
  panic = severity.ERROR,
}, { severity = severity.WARN })

lint.linters.nasm = {
  cmd = 'nasm',
  args = {
    '-X',
    'gnu',
    -- for its %include; nasm wants the slash at the end
    '-I',
    function() return vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ':p:h') .. '/' end,
    '-o',
    '/dev/null',
  },
  stdin = false,
  stream = 'stderr',
  parser = function(output, bufnr, cwd)
    local diagnostics = assembler_messages(output, bufnr, cwd)
    for _, diagnostic in ipairs(diagnostics) do
      diagnostic.source = 'nasm'
    end
    return diagnostics
  end,
}

-- as, through gcc. With an output file, not -fsyntax-only: that does not
-- find everything.
lint.linters.gas = {
  cmd = 'gcc',
  args = {
    '-x',
    'assembler',
    '-o',
    '/dev/null',
    '-iquote',
    function() return vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ':p:h') end,
    '-Wall',
    '-',
  },
  stdin = true,
  stream = 'stderr',
  parser = function(output, bufnr, cwd)
    local diagnostics = assembler_messages(output, bufnr, cwd)
    for _, diagnostic in ipairs(diagnostics) do
      diagnostic.source = 'as'
    end
    return diagnostics
  end,
}

-- The compiler, for what it says of the buffer itself: <stdin>:3:11: error:
-- expected expression before ';' token
local function compiler(language, standard)
  return {
    cmd = 'cc',
    args = {
      '-S',
      '-x',
      language,
      '-o',
      '/dev/null',
      '-iquote',
      function() return vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ':p:h') end,
      '-std=' .. standard,
      '-Wall',
      '-',
    },
    stdin = true,
    stream = 'stderr',
    parser = parser.from_pattern(
      '^<stdin>:(%d+):(%d+): ([%a ]+): (.+)$',
      { 'lnum', 'col', 'severity', 'message' },
      { error = severity.ERROR, ['fatal error'] = severity.ERROR, warning = severity.WARN, note = severity.HINT },
      { source = 'cc' }
    ),
  }
end
lint.linters.cc = compiler('c', 'gnu11')
lint.linters.cxx = compiler('c++', 'gnu++14')

-- clangd says what the compiler and clang-tidy say, as the text is written and
-- with the flags of the project: these are for where it is not installed.
-- clang-tidy says something only where the project has its checks set.
local clangd = vim.fn.executable('clangd') == 1

-- Only these: nvim-lint has linters of its own for some file types, and where
-- a language server gives the diagnostics, a linter would repeat them.
lint.linters_by_ft = {
  asm = { 'gas' },
  c = clangd and {} or { 'cc', 'clangtidy' },
  cpp = clangd and {} or { 'cxx', 'clangtidy' },
  go = { 'golangci_fast' },
  javascript = { 'xo' },
  nasm = { 'nasm' },
  perl = { 'perlcritic', 'perl' },
  sh = { 'bash', 'bashate' },
  tex = { 'chktex', 'lacheck' },
  zsh = { 'zsh_file' },
}

vim.api.nvim_create_autocmd('BufWritePost', {
  group = vim.api.nvim_create_augroup('my_lint', { clear = true }),
  callback = function()
    lint.try_lint(nil, {
      -- The exit status tells of what the linter found, as its output does:
      -- nvim-lint would tell of the status too.
      wrap_linter = function(linter)
        linter.ignore_exitcode = true
        return linter
      end,
      -- nvim-lint tells of every linter that is not installed, at every save
      filter = function(linter)
        local cmd = linter.cmd
        if type(cmd) == 'function' then
          cmd = cmd()
        end
        return vim.fn.executable(cmd) == 1
      end,
    })
  end,
})

-- <leader>cf formats, see init.lua. Nothing is formatted when a file is saved.
local util = require('conform.util')
require('conform').setup({
  -- The language server formats, where it can, the file types that have no
  -- formatter of their own here. Without this it is never asked.
  default_format_opts = { lsp_format = 'first' },
  formatters_by_ft = {
    -- goimports formats as gofmt does, and sees to the imports
    go = { 'goimports', 'gofmt', stop_after_first = true, lsp_format = 'never' },
    javascript = { 'xo', lsp_format = 'never' },
    json = { 'jq' },
    -- pylsp formats only with a plugin for it
    python = { 'ruff_format', 'black', stop_after_first = true },
    rust = { 'rustfmt', lsp_format = 'never' },
    terraform = { 'terraform_fmt', lsp_format = 'never' },
    typescript = { 'eslint', lsp_format = 'never' },
    -- Every file type, after its own formatters. Not where the spaces at the
    -- end of a line mean something: two of them are a line break in markdown,
    -- and one is an empty line of the context in a diff.
    ['*'] = function(bufnr)
      local filetype = vim.bo[bufnr].filetype
      if filetype == 'diff' then
        return {}
      elseif filetype == 'markdown' then
        return { 'trim_newlines' }
      end
      return { 'trim_newlines', 'trim_whitespace' }
    end,
  },
  formatters = {
    -- conform has neither. xo writes the fixed text out.
    xo = {
      command = util.from_node_modules('xo'),
      args = { '--fix', '--stdin', '--stdin-filename', '$FILENAME' },
    },
    -- eslint fixes only a file: conform gives it a copy next to the original
    -- one. Its exit status is 1 when something is left that it cannot fix.
    eslint = {
      command = util.from_node_modules('eslint'),
      args = { '--fix', '$FILENAME' },
      stdin = false,
      exit_codes = { 0, 1 },
    },
  },
})
