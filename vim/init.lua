vim.g.snacks_animate = true

-- icons used by the diagnostics and the plugins
-- stylua: ignore
local icons = {
  ft = {
    octo = " ",
    gh = " ",
    ["markdown.gh"] = " ",
  },
  dap = {
    Stopped             = { "󰁕 ", "DiagnosticWarn", "DapStoppedLine" },
    Breakpoint          = " ",
    BreakpointCondition = " ",
    BreakpointRejected  = { " ", "DiagnosticError" },
    LogPoint            = ".>",
  },
  diagnostics = {
    Error = " ",
    Warn  = " ",
    Hint  = " ",
    Info  = " ",
  },
  git = {
    added    = " ",
    modified = " ",
    removed  = " ",
  },
}

local vimrc = vim.fn.stdpath("config") .. "/vimrc"
vim.cmd.source(vimrc)
-- The vimrc leaves the plugins unloaded for root, and everything below
-- configures them.
if not vim.o.loadplugins then
  return
end
-- A pull that adds a plugin leaves its directory empty until install.sh has
-- fetched it, and the setup below would fail at the first such one.
do
  local config = vim.uv.fs_realpath(vim.fn.stdpath("config")) or vim.fn.stdpath("config")
  local missing = {}
  for name, kind in vim.fs.dir(config .. "/pack/light/opt") do
    local dir = kind == "directory" and vim.uv.fs_scandir(config .. "/pack/light/opt/" .. name)
    if dir and not vim.uv.fs_scandir_next(dir) then
      table.insert(missing, name)
    end
  end
  if #missing > 0 then
    vim.api.nvim_echo({ {
      ("Plugins not fetched: %s. Run ./install.sh and ./init.sh in %s"):format(
        table.concat(missing, ", "),
        vim.fs.dirname(config)
      ),
      "WarningMsg",
    } }, true, {})
    return
  end
end
--vim.opt.shortmess:append({ W = true, I = true, c = true, C = true })
vim.opt.showmode = false -- we have a statusline
vim.opt.fillchars = {
  foldopen = "",
  foldclose = "",
  fold = " ",
  foldsep = " ",
  diff = "╱",
  eob = " ",
}
-- vim.opt.clipboard = vim.env.SSH_CONNECTION and "" or "unnamedplus" -- Sync with system clipboard
-- i want to work with multiple clipboards
vim.opt.pumblend = 10

-- By default the text of a diagnostic is seen only by asking for it, and the
-- signs are letters.
vim.diagnostic.config({
  -- at the end of the line
  virtual_text = { spacing = 4, source = "if_many", prefix = "●" },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = icons.diagnostics.Error,
      [vim.diagnostic.severity.WARN] = icons.diagnostics.Warn,
      [vim.diagnostic.severity.HINT] = icons.diagnostics.Hint,
      [vim.diagnostic.severity.INFO] = icons.diagnostics.Info,
    },
  },
})

-- For the statusline: a spinner while a language server works on something.
-- A work begins and ends with an LspProgress event that has its token.
local lsp_work = {
  frames = { "⣾", "⣽", "⣻", "⢿", "⡿", "⣟", "⣯", "⣷" },
  frame = 1,
  -- of each client, the tokens of the works it has begun
  tokens = {},
  timer = assert(vim.uv.new_timer()),
}

function lsp_work.busy()
  for id, tokens in pairs(lsp_work.tokens) do
    local client = vim.lsp.get_client_by_id(id)
    if not client or client:is_stopped() then
      -- it went away without ending its works
      lsp_work.tokens[id] = nil
    elseif next(tokens) then
      return true
    end
  end
  return false
end

function lsp_work.status()
  return " LSP" .. (lsp_work.busy() and " " .. lsp_work.frames[lsp_work.frame] or "")
end

vim.api.nvim_create_autocmd("LspProgress", {
  group = vim.api.nvim_create_augroup("my_lsp_work", { clear = true }),
  callback = function(ev)
    local params = ev.data.params
    local kind = type(params.value) == "table" and params.value.kind
    local tokens = lsp_work.tokens[ev.data.client_id] or {}
    lsp_work.tokens[ev.data.client_id] = tokens
    if kind == "begin" then
      tokens[params.token] = true
    elseif kind == "end" then
      tokens[params.token] = nil
    end
    if lsp_work.busy() and not lsp_work.timer:is_active() then
      -- lualine redraws once a second by itself: turn the spinner faster, and
      -- for the last time when the work is done
      lsp_work.timer:start(0, 200, vim.schedule_wrap(function()
        if not lsp_work.busy() then
          lsp_work.timer:stop()
        end
        lsp_work.frame = lsp_work.frame % #lsp_work.frames + 1
        require("lualine").refresh()
      end))
    end
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("my_treesitter", { clear = true }),
  callback = function(ev)
    -- highlighting
    pcall(vim.treesitter.start, ev.buf)
  end,
})

require('flash').setup({
})

require('dap-go').setup()
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("my_dap_go", { clear = true }),
  pattern = "go",
  callback = function(ev)
    vim.keymap.set("n", "<leader>dT", function() require("dap-go").debug_test() end,
      { buffer = ev.buf, silent = true, desc = "Debug Nearest Test" })
  end,
})

-- gdb is the adapter itself, from its version 14. <leader>dc asks which of
-- these to run.
do
  local dap = require("dap")
  dap.adapters.gdb = {
    type = "executable",
    command = "gdb",
    args = { "--interpreter=dap", "--eval-command", "set print pretty on" },
  }
  local gdb = {
    setmetatable({
      name = "Launch",
      type = "gdb",
      request = "launch",
      cwd = "${workspaceFolder}",
    }, {
      -- Called for the rest of the configuration. Fields that are functions
      -- would ask in whatever order.
      __call = function(config)
        local program = vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
        local args = program ~= "" and vim.fn.input("Arguments: ") or ""
        return vim.tbl_extend("force", config, {
          -- nothing given: no run
          program = program ~= "" and program or dap.ABORT,
          args = vim.split(args, " ", { trimempty = true }),
        })
      end,
    }),
    {
      name = "Attach to process",
      type = "gdb",
      request = "attach",
      pid = function()
        return require("dap.utils").pick_process()
      end,
      cwd = "${workspaceFolder}",
    },
  }
  for _, filetype in ipairs({ "c", "cpp", "rust", "asm" }) do
    dap.configurations[filetype] = gdb
  end
end

-- debugpy for python. It is a module: of the project when its python has it,
-- else of the system, which then runs the program with the python of the
-- project all the same.
do
  local dap = require("dap")
  -- The python of the project: that of the environment nvim was started in,
  -- or of the one in the directory.
  local function python()
    local cwd = vim.fn.getcwd()
    local paths = { cwd .. "/.venv/bin/python", cwd .. "/venv/bin/python" }
    if vim.env.VIRTUAL_ENV then
      table.insert(paths, 1, vim.env.VIRTUAL_ENV .. "/bin/python")
    end
    for _, path in ipairs(paths) do
      if vim.fn.executable(path) == 1 then
        return path
      end
    end
    return "python3"
  end
  -- the first python that has the module
  local function debugpy()
    for _, command in ipairs({ python(), "python3", "/usr/bin/python3" }) do
      if vim.fn.executable(command) == 1 and vim.system({ command, "-c", "import debugpy" }):wait().code == 0 then
        return command
      end
    end
  end
  dap.adapters.python = function(callback)
    callback({ type = "executable", command = debugpy() or "python3", args = { "-m", "debugpy.adapter" } })
  end
  local launch = {
    name = "Launch the file",
    type = "python",
    request = "launch",
    program = "${file}",
    cwd = "${workspaceFolder}",
    pythonPath = function()
      if not debugpy() then
        vim.notify("No python has debugpy: the package python-debugpy, or pip install debugpy", vim.log.levels.ERROR)
        -- no run: the adapter would not start
        return dap.ABORT
      end
      return python()
    end,
  }
  dap.configurations.python = {
    launch,
    vim.tbl_extend("force", launch, {
      name = "Launch the file with arguments",
      args = function()
        -- pythonPath stops the run when there is no debugpy: nothing to ask
        return debugpy() and vim.split(vim.fn.input("Arguments: "), " ", { trimempty = true }) or {}
      end,
    }),
  }
end
for name, sign in pairs(icons.dap) do
  sign = type(sign) == "table" and sign or { sign }
  vim.fn.sign_define("Dap" .. name, {
    text = sign[1],
    texthl = sign[2] or "DiagnosticInfo",
    linehl = sign[3],
    numhl = sign[3],
  })
end

require('which-key').setup({
  preset = 'helix',
  spec = {
    {
      mode = { "n", "x" },
      { "<leader><tab>", group = "tabs" },
      { "<leader>a", group = "ai" },
      { "<leader>c", group = "code" },
      { "<leader>d", group = "debug" },
      { "<leader>dp", group = "profiler" },
      { "<leader>f", group = "file/find" },
      { "<leader>g", group = "git" },
      { "<leader>gh", group = "hunks" },
      { "<leader>l", group = "line/location list" },
      { "<leader>q", group = "quit" },
      { "<leader>s", group = "search" },
      { "<leader>u", group = "ui" },
      { "<leader>v", group = "vimrc" },
      { "<leader>x", group = "diagnostics/quickfix" },
      { "[", group = "prev" },
      { "]", group = "next" },
      { "g", group = "goto" },
      { "z", group = "fold" },
      {
        "<leader>b",
        group = "buffer",
        expand = function()
          return require("which-key.extras").expand.buf()
        end,
      },
      {
        "<leader>w",
        group = "windows",
        proxy = "<c-w>",
        expand = function()
          return require("which-key.extras").expand.win()
        end,
      },
      -- better descriptions
      { "gx", desc = "Open with system app" },
    },
    -- the keys of the vimrc: there they have no descriptions
    { "<leader>;", desc = "Semicolon to the End of the Line" },
    { "<leader>cd", desc = "Directory of the File, for the Window" },
    { "<leader>ll", desc = "Location List, at its Current Item" },
    { "<leader>u-", desc = "Underline with -" },
    { "<leader>u=", desc = "Underline with =" },
    { "<leader>ve", desc = "Edit the Configuration" },
    { "<leader>vi", desc = "Add a Modeline" },
    { "<leader>vs", desc = "Reload the vimrc" },
    { "<localleader>v", group = "vimchant" },
    { "<localleader>vl", desc = "Language of the Spell Check" },
    { "<localleader>vt", desc = "Spell Check of vimchant" },
    { "Q", desc = "Close the Window, the Buffer with its Last One" },
  }
})

require('snacks').setup({
  animate = {},
  -- scroll = {},
  explorer = {},
  -- The shell of the user in the terminal. 'shell' is sh, for :! and system().
  terminal = { shell = vim.env.SHELL },
  -- does not flicker unlike nvim-notify
  -- notifier = { },
  picker = {
    exclude = {
      "Downloads",
      "Pictures",
      "Videos",
    },
    sources = {
      -- <leader>fp lists what is in these, also what was never opened. Its
      -- own two are the last ones.
      projects = { dev = { "~/repo", "~/dev", "~/projects" } },
    },
  },
  -- Image files only. Not the images of a document: those it fetches from
  -- their URLs when the file is opened, and gives to ImageMagick, and the
  -- formulas of the file to pdflatex.
  image = { doc = { enabled = false } },
  -- otherwise the previous plugins kill the performance. even profiler does not
  -- show why
  bigfile = {
    notify = false,
  },
  profiler = {},
  toggle = {},
  util = {},
  rename = {},
  bufdelete = {},
  -- for [i ]i
  scope = {},
  words = {},
  -- so slow
  --indent = {
  --  scope = {
  --    enabled = false
  --  }
  --},
})

-- The private mode of the vimrc keeps no swap, undo or shada file. The picker
-- has a file of its own for the paths of the buffers it has seen: skip that too.
do
  local frecency = require('snacks.picker.core.frecency')
  local visit = assert(frecency.visit, 'snacks: frecency.visit is gone, see init.lua')
  function frecency:visit(...)
    if vim.g.private_mode ~= 1 then
      return visit(self, ...)
    end
  end
end

require('bufferline').setup({
  options = {
    -- stylua: ignore
    close_command = function(n) Snacks.bufdelete(n) end,
    -- stylua: ignore
    right_mouse_command = function(n) Snacks.bufdelete(n) end,
    diagnostics = "nvim_lsp",
    always_show_bufferline = false,
    diagnostics_indicator = function(_, _, diag)
      local icons = icons.diagnostics
      local ret = (diag.error and icons.Error .. diag.error .. " " or "")
      .. (diag.warning and icons.Warn .. diag.warning or "")
      return vim.trim(ret)
    end,
    offsets = {
      {
        filetype = "snacks_layout_box",
      },
    },
    ---@param opts bufferline.IconFetcherOpts
    get_element_icon = function(opts)
      return icons.ft[opts.filetype]
    end
  }
})

require'trouble'.setup({
  modes = {
    lsp = {
      win = { position = "right" },
    }
  }
})

require'mini.icons'.setup()
-- for the plugins that ask nvim-web-devicons: lualine, bufferline
MiniIcons.mock_nvim_web_devicons()

require'gitsigns'.setup({
  -- The lines of a file that gets the signs. With the 40000 it has by itself
  -- the diary, of 240000, got none. The price is a stop after each change, when
  -- the writing pauses: 65 ms with 250000 lines of 20 MB, 290 ms with a million
  -- of 60 MB.
  max_file_length = 1000000,
  signs = {
    delete = { text = "" },
    topdelete = { text = "" },
  },
  signs_staged = {
    delete = { text = "" },
    topdelete = { text = "" },
  },
  on_attach = function(buffer)
    local gs = package.loaded.gitsigns

    local function map(mode, l, r, desc)
      vim.keymap.set(mode, l, r, { buffer = buffer, desc = desc, silent = true })
    end

    -- stylua: ignore start
    map("n", "]h", function()
      if vim.wo.diff then
        vim.cmd.normal({ "]c", bang = true })
      else
        gs.nav_hunk("next")
      end
    end, "Next Hunk")
    map("n", "[h", function()
      if vim.wo.diff then
        vim.cmd.normal({ "[c", bang = true })
      else
        gs.nav_hunk("prev")
      end
    end, "Prev Hunk")
    map("n", "]H", function() gs.nav_hunk("last") end, "Last Hunk")
    map("n", "[H", function() gs.nav_hunk("first") end, "First Hunk")
    -- on a staged hunk it takes it out of the index again
    map({ "n", "x" }, "<leader>ghs", ":Gitsigns stage_hunk<CR>", "Stage Hunk, Unstage a Staged One")
    map({ "n", "x" }, "<leader>ghr", ":Gitsigns reset_hunk<CR>", "Reset Hunk")
    map("n", "<leader>ghS", gs.stage_buffer, "Stage Buffer")
    map("n", "<leader>ghR", gs.reset_buffer, "Reset Buffer")
    map("n", "<leader>ghp", gs.preview_hunk_inline, "Preview Hunk Inline")
    map("n", "<leader>ghb", function() gs.blame_line({ full = true }) end, "Blame Line")
    map("n", "<leader>ghB", function() gs.blame() end, "Blame Buffer")
    map("n", "<leader>ghd", gs.diffthis, "Diff This")
    map("n", "<leader>ghD", function() gs.diffthis("~") end, "Diff This ~")
    map({ "o", "x" }, "ih", ":<C-U>Gitsigns select_hunk<CR>", "GitSigns Select Hunk")
  end,
})

local neogit = require('neogit')

local function keymap()
  if vim.opt.iminsert:get() > 0 and vim.b.keymap_name then
    return '⌨ ' .. vim.b.keymap_name
  end
  return ''
end

local lualine_opts = {
  options = {
    theme = "auto",
    globalstatus = vim.o.laststatus == 3,
  },
  sections = {
    -- Other Status Line components
    lualine_a = {
      "mode",
      keymap
    },
    lualine_b = { "FugitiveHead" },
    lualine_c = {
      {
        'diagnostics',
        symbols = {
          error = icons.diagnostics.Error,
          warn = icons.diagnostics.Warn,
          info = icons.diagnostics.Info,
          hint = icons.diagnostics.Hint,
        },
      },
      { "filetype", icon_only = true, separator = "", padding = { left = 1, right = 0 } },
      {
        'filename',
        path = 1,
      },
      {
        lsp_work.status,
        cond = function() return type(next(vim.lsp.get_clients())) ~= "nil" end
      }
    },
    lualine_x = {
      {
        'encoding',
        cond = function() if vim.api.nvim_get_option_value("fileencoding", {buf = 0}) == 'utf-8' then return false else return true end end
      },
      {
        'fileformat',
        cond = function() if vim.api.nvim_get_option_value("fileformat", {buf = 0}) == 'unix' then return false else return true end end
      },
      Snacks.profiler.status(),
      -- stylua: ignore
      {
        function() return "  " .. require("dap").status() end,
        cond = function() return package.loaded["dap"] and require("dap").status() ~= "" end,
        color = function() return { fg = Snacks.util.color("Debug") } end,
      },
      {
        'diff',
        symbols = {
          added = icons.git.added,
          modified = icons.git.modified,
          removed = icons.git.removed,
        },
        source = function()
          local gitsigns = vim.b.gitsigns_status_dict
          if gitsigns then
            return {
              added = gitsigns.added,
              modified = gitsigns.changed,
              removed = gitsigns.removed,
            }
          end
        end,
      }
    },
  }
}

local trouble = require("trouble")
local symbols = trouble.statusline({
  mode = "lsp_document_symbols",
  groups = {},
  title = false,
  filter = { range = true },
  format = "{kind_icon}{symbol.name:Normal}",
  -- The following line is needed to fix the background color
  -- Set it to the lualine section you want to use
  hl_group = "lualine_c_normal",
})
table.insert(lualine_opts.sections.lualine_c, {
  symbols.get,
  cond = symbols.has,
})

require("lualine").setup(lualine_opts)

-- A color scheme resets the highlights when it is loaded, also when
-- 'background' changes, so these are set after each load. After the setup of
-- lualine: its groups are made anew by an autocommand of its own, which is to
-- run before this one.
local function my_highlights()
  vim.api.nvim_set_hl(0, "DapStoppedLine", { default = true, link = "Visual" })
  -- see https://github.com/folke/trouble.nvim/issues/569
  vim.api.nvim_set_hl(0, "StatusLine", { link = "lualine_c_normal" })
end
my_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("my_highlights", { clear = true }),
  callback = my_highlights,
})

require("grug-far").setup({
  headerMaxWidth = 80
})

-- Plugin configuration
require('blink.cmp').setup({
  keymap = {
    preset = 'default',
    --["<C-y>"] = { "select_and_accept" }
  },

  appearance = {
    nerd_font_variant = 'mono'
  },

  completion = {
    menu = {
      draw = {
        treesitter = { "lsp" },
      }
    },
    documentation = {
      auto_show = true,
      auto_show_delay_ms = 200,
    },
    -- ghost_text = {
    --   enabled = true
    -- },
    list = { selection = { preselect = false, auto_insert = true } },
  },

  -- The arguments of a function as they are written. <c-k> hides and shows it.
  signature = { enabled = true },

  cmdline = {
    enabled = true,
    keymap = {
      preset = "cmdline",
      ["<Right>"] = false,
      ["<Left>"] = false,
    },
    completion = {
      list = { selection = { preselect = false } },
      menu = {
        auto_show = function(ctx)
          return vim.fn.getcmdtype() == ":"
        end,
      },
      ghost_text = { enabled = true },
    }
  },

  fuzzy = {
    implementation = "prefer_rust_with_warning"
  },

  sources = {
    per_filetype = {
      ['copilot-chat'] = { },
      markdown = { },
    },
    providers = {
      snippets = {
        opts = {
          -- friendly-snippets by its real path. Found by itself it is under
          -- the path of the config, which is a link to the repository, and
          -- blink takes what is there for my own snippets: it warns of each
          -- one it cannot parse, and there are some 200 of them.
          friendly_snippets = false,
          search_paths = {
            vim.fn.stdpath("config") .. "/snippets",
            vim.uv.fs_realpath(vim.fn.stdpath("config") .. "/pack/light/opt/friendly-snippets"),
          },
        },
      },
    },
  }
})

-- the sidebar of <leader>ds, made when it is first asked for
local dap_scopes

-- 'selection' is exclusive, and the plugins count the end of a selection by
-- themselves: snacks and grug-far take a character too many, flash one too few.

-- The lines of the selection, or nothing when not in the visual mode.
local function selected_lines()
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    -- this one follows the option
    return vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = mode })
  end
end

-- flash selects a node up to its last character, which the option leaves out:
-- the cursor goes one further. Not for an operator, flash sees to that itself.
local function flash_select(select)
  return function()
    local exclusive = vim.o.selection == "exclusive" and vim.fn.mode(true):sub(1, 2) ~= "no"
    select()
    if exclusive and vim.fn.mode() == "v" then
      -- flash puts the option back only later, and until then the cursor
      -- cannot go past the end of a line
      vim.go.selection = "exclusive"
      vim.cmd("normal! l")
    end
  end
end

local keys = {
  -- Top Pickers & Explorer
  { "<leader><space>", function() Snacks.picker.smart() end, desc = "Smart Find Files" },
  { "<leader>,", function() Snacks.picker.buffers() end, desc = "Buffers" },
  { "<leader>/", function() Snacks.picker.grep() end, desc = "Grep" },
  { "<leader>:", function() Snacks.picker.command_history() end, desc = "Command History" },
  { "<leader>e", function() Snacks.explorer() end, desc = "File Explorer" },
  -- find
  { "<leader>fb", function() Snacks.picker.buffers() end, desc = "Buffers" },
  -- not the files of the plugins, there are a hundred times more of them
  { "<leader>fc", function() Snacks.picker.files({ cwd = vim.fn.stdpath("config"), exclude = { "pack" } }) end, desc = "Find Config File" },
  { "<leader>ff", function() Snacks.picker.files() end, desc = "Find Files" },
  { "<leader>fg", function() Snacks.picker.git_files() end, desc = "Find Git Files" },
  { "<leader>fp", function() Snacks.picker.projects() end, desc = "Projects" },
  { "<leader>fr", function() Snacks.picker.recent() end, desc = "Recent" },
  -- git
  { "<leader>gl", function() Snacks.picker.git_log() end, desc = "Git Log" },
  { "<leader>gs", function() Snacks.picker.git_status() end, desc = "Git Status" },
  { "<leader>gS", function() Snacks.picker.git_stash() end, desc = "Git Stash" },
  { "<leader>gd", function() Snacks.picker.git_diff() end, desc = "Git Diff (Hunks)" },
  { "<leader>gG", function() Snacks.picker.git_grep() end, desc = "Git Grep" },
  -- gh
  { "<leader>gi", function() Snacks.picker.gh_issue() end, desc = "GitHub Issues (open)" },
  { "<leader>gI", function() Snacks.picker.gh_issue({ state = "all" }) end, desc = "GitHub Issues (all)" },
  { "<leader>gp", function() Snacks.picker.gh_pr() end, desc = "GitHub Pull Requests (open)" },
  { "<leader>gP", function() Snacks.picker.gh_pr({ state = "all" }) end, desc = "GitHub Pull Requests (all)" },
  -- Grep
  -- search and replace in the files: of the type of this one, to begin with
  { "<leader>sr", function()
      local ext = vim.bo.buftype == "" and vim.fn.expand("%:e")
      local prefills = { filesFilter = ext and ext ~= "" and "*." .. ext or nil }
      -- the selection as the text to search for, as grug-far would give it
      local lines = selected_lines()
      if lines then
        prefills.search = table.concat(lines, "\n")
        prefills.flags = "--fixed-strings" .. (#lines > 1 and " --multiline" or "")
      end
      require("grug-far").open({
        transient = true,
        visualSelectionUsage = "ignore",
        prefills = prefills,
      })
    end, desc = "Search and Replace", mode = { "n", "x" } },
  { "<leader>sB", function() Snacks.picker.grep_buffers() end, desc = "Grep Open Buffers" },
  { "<leader>sg", function() Snacks.picker.grep() end, desc = "Grep" },
  { "<leader>sw", function()
      local lines = selected_lines()
      Snacks.picker.grep_word(lines and { search = table.concat(lines, "\n") } or nil)
    end, desc = "Visual selection or word", mode = { "n", "x" } },
  -- search
  { '<leader>s"', function() Snacks.picker.registers() end, desc = "Registers" },
  { '<leader>s/', function() Snacks.picker.search_history() end, desc = "Search History" },
  { "<leader>sa", function() Snacks.picker.autocmds() end, desc = "Autocmds" },
  { "<leader>sb", function() Snacks.picker.lines() end, desc = "Buffer Lines" },
  { "<leader>sc", function() Snacks.picker.command_history() end, desc = "Command History" },
  { "<leader>sC", function() Snacks.picker.commands() end, desc = "Commands" },
  { "<leader>sd", function() Snacks.picker.diagnostics() end, desc = "Diagnostics" },
  { "<leader>sD", function() Snacks.picker.diagnostics_buffer() end, desc = "Buffer Diagnostics" },
  { "<leader>sh", function() Snacks.picker.help() end, desc = "Help Pages" },
  { "<leader>sH", function() Snacks.picker.highlights() end, desc = "Highlights" },
  { "<leader>si", function() Snacks.picker.icons() end, desc = "Icons" },
  { "<leader>sj", function() Snacks.picker.jumps() end, desc = "Jumps" },
  { "<leader>sk", function() Snacks.picker.keymaps() end, desc = "Keymaps" },
  { "<leader>sl", function() Snacks.picker.loclist() end, desc = "Location List" },
  { "<leader>sm", function() Snacks.picker.marks() end, desc = "Marks" },
  { "<leader>sM", function() Snacks.picker.man() end, desc = "Man Pages" },
  { "<leader>sq", function() Snacks.picker.qflist() end, desc = "Quickfix List" },
  { "<leader>sR", function() Snacks.picker.resume() end, desc = "Resume" },
  { "<leader>su", function() Snacks.picker.undo() end, desc = "Undo History" },
  { "<leader>uC", function() Snacks.picker.colorschemes() end, desc = "Colorschemes" },
  -- LSP
  -- gd, gD, grr, gI, gy, ]] and [[ are set where a server is, see mylsp.lua:
  -- elsewhere they are those of nvim
  -- ga is for ascii codes
  { "gAi", function() Snacks.picker.lsp_incoming_calls() end, desc = "C[a]lls Incoming" },
  { "gAo", function() Snacks.picker.lsp_outgoing_calls() end, desc = "C[a]lls Outgoing" },
  { "<leader>ss", function() Snacks.picker.lsp_symbols() end, desc = "LSP Symbols" },
  { "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "LSP Workspace Symbols" },
  -- Other
  { "<leader>z",  function() Snacks.zen() end, desc = "Toggle Zen Mode" },
  { "<leader>Z",  function() Snacks.zen.zoom() end, desc = "Toggle Zoom" },
  { "<leader>.",  function() Snacks.scratch() end, desc = "Toggle Scratch Buffer" },
  { "<leader>S",  function() Snacks.scratch.select() end, desc = "Select Scratch Buffer" },
  { "<leader>bd", function() Snacks.bufdelete() end, desc = "Delete Buffer" },
  { "<leader>cR", function() Snacks.rename.rename_file() end, desc = "Rename File" },
  -- with the formatters of mylint.lua
  { "<leader>cf", function() require("conform").format({ async = true }) end, desc = "Format", mode = { "n", "x" } },
  -- in the terminal too, to hide it with the key that opened it
  { "<c-/>",      function() Snacks.terminal() end, desc = "Toggle Terminal", mode = { "n", "t" } },
  { "<c-_>",      function() Snacks.terminal() end, desc = "which_key_ignore", mode = { "n", "t" } },

  { "<leader>dps", function() Snacks.profiler.scratch() end, desc = "Profiler Scratch Buffer" },

  -- the debugger, with the keys of LazyVim
  { "<leader>dB", function() require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: ")) end, desc = "Breakpoint Condition" },
  { "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "Toggle Breakpoint" },
  { "<leader>dc", function() require("dap").continue() end, desc = "Run/Continue" },
  { "<leader>dC", function() require("dap").run_to_cursor() end, desc = "Run to Cursor" },
  { "<leader>dg", function() require("dap").goto_() end, desc = "Go to Line (No Execute)" },
  { "<leader>di", function() require("dap").step_into() end, desc = "Step Into" },
  { "<leader>dj", function() require("dap").down() end, desc = "Down" },
  { "<leader>dk", function() require("dap").up() end, desc = "Up" },
  { "<leader>dl", function() require("dap").run_last() end, desc = "Run Last" },
  { "<leader>do", function() require("dap").step_out() end, desc = "Step Out" },
  { "<leader>dO", function() require("dap").step_over() end, desc = "Step Over" },
  { "<leader>dP", function() require("dap").pause() end, desc = "Pause" },
  { "<leader>dr", function() require("dap").repl.toggle() end, desc = "Toggle REPL" },
  { "<leader>dt", function() require("dap").terminate() end, desc = "Terminate" },
  { "<leader>dw", function() require("dap.ui.widgets").hover() end, desc = "Widgets" },
  -- the views of nvim-dap itself: the variables beside the code, and the stack
  { "<leader>ds", function()
      local widgets = require("dap.ui.widgets")
      dap_scopes = dap_scopes or widgets.sidebar(widgets.scopes)
      dap_scopes.toggle()
    end, desc = "Scopes" },
  { "<leader>df", function()
      local widgets = require("dap.ui.widgets")
      widgets.centered_float(widgets.frames)
    end, desc = "Frames" },
  -- <leader>dT, the test under the cursor, is set for go where dap-go is set up
  -- The keys above without the <leader>d, one after another: to step through
  -- the code with a key for a step.
  { "<leader>d<space>", function() require("which-key").show({ keys = "<leader>d", loop = true }) end, desc = "Debug Keys until <esc>" },

  {
    "<leader>xx",
    "<cmd>Trouble diagnostics toggle<cr>",
    desc = "Diagnostics (Trouble)",
  },
  {
    "<leader>xX",
    "<cmd>Trouble diagnostics toggle filter.buf=0<cr>",
    desc = "Buffer Diagnostics (Trouble)",
  },
  {
    "<leader>cs",
    "<cmd>Trouble symbols toggle focus=false<cr>",
    desc = "Symbols (Trouble)",
  },
  {
    -- <leader>cl is "Lsp Info" in the buffers that have a server, see mylsp.lua
    "<leader>cS",
    "<cmd>Trouble lsp toggle focus=false win.position=right<cr>",
    desc = "LSP Definitions / references / ... (Trouble)",
  },
  {
    "<leader>xL",
    "<cmd>Trouble loclist toggle<cr>",
    desc = "Location List (Trouble)",
  },
  {
    "<leader>xQ",
    "<cmd>Trouble qflist toggle<cr>",
    desc = "Quickfix List (Trouble)",
  },

  { "<leader>gg", neogit.open, desc = "Open Neogit UI" },
  -- The changes of the work tree, each file side by side, in a tab of its own.
  -- The key closes it too. The d of neogit opens the same for a commit, a
  -- range or a stash.
  { "<leader>gD", "<Cmd>DiffviewToggle<CR>", desc = "Diff of the Changes (diffview)" },

  -- CopilotChat; in the visual mode with the selection
  { "<leader>aa", "<Cmd>CopilotChatToggle<CR>", desc = "Toggle Chat", mode = { "n", "x" } },
  { "<leader>ap", "<Cmd>CopilotChatPrompts<CR>", desc = "Prompt Actions", mode = { "n", "x" } },
  { "<leader>aq", function()
      vim.ui.input({ prompt = "Quick Chat: " }, function(input)
        if input and input ~= "" then
          require("CopilotChat").ask(input)
        end
      end)
    end, desc = "Quick Chat", mode = { "n", "x" } },
  { "<leader>ax", "<Cmd>CopilotChatReset<CR>", desc = "Clear Chat" },

  { "<leader>$", "<Cmd>BufferLineGoToBuffer -1<CR>", desc = "Last Buffer" },
  { "<leader>bp", "<Cmd>BufferLineTogglePin<CR>", desc = "Toggle Pin" },
  { "<leader>bP", "<Cmd>BufferLineGroupClose ungrouped<CR>", desc = "Delete Non-Pinned Buffers" },
  { "<leader>br", "<Cmd>BufferLineCloseRight<CR>", desc = "Delete Buffers to the Right" },
  { "<leader>bl", "<Cmd>BufferLineCloseLeft<CR>", desc = "Delete Buffers to the Left" },
  { "<S-h>", "<cmd>BufferLineCyclePrev<cr>", desc = "Prev Buffer" },
  { "<S-l>", "<cmd>BufferLineCycleNext<cr>", desc = "Next Buffer" },
  { "[b", "<cmd>BufferLineCyclePrev<cr>", desc = "Prev Buffer" },
  { "]b", "<cmd>BufferLineCycleNext<cr>", desc = "Next Buffer" },
  { "[B", "<cmd>BufferLineMovePrev<cr>", desc = "Move buffer prev" },
  { "]B", "<cmd>BufferLineMoveNext<cr>", desc = "Move buffer next" },

  { "<localleader>s", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash" },
  { "<localleader>S", mode = { "n", "o", "x" }, flash_select(function() require("flash").treesitter() end), desc = "Flash Treesitter" },
  { "r", mode = "o", function() require("flash").remote() end, desc = "Remote Flash" },
  { "R", mode = { "o", "x" }, flash_select(function() require("flash").treesitter_search() end), desc = "Treesitter Search" },
  { "<c-s>", mode = { "c" }, function() require("flash").toggle() end, desc = "Toggle Flash Search" },
  -- Simulate nvim-treesitter incremental selection
  { "<c-space>", mode = { "n", "o", "x" },
  flash_select(function()
    require("flash").treesitter({
      actions = {
        ["<c-space>"] = "next",
        ["<BS>"] = "prev"
      }
    })
  end), desc = "Treesitter Incremental Selection" },
}

for i = 1, 9 do
  table.insert(keys, { "<leader>" .. i, "<Cmd>BufferLineGoToBuffer " .. i .. "<CR>", desc = "Buffer " .. i })
end

for _, value in ipairs(keys) do
  local mode = value.mode or 'n'
  value.silent = true
  local key = value[1]
  local cmd = value[2]
  value[1] = nil
  value[2] = nil
  value.mode = nil
  vim.keymap.set(mode, key, cmd, value)
end

require 'mylsp'
require 'mylint'
require 'keymaps'
require 'autocmds'
