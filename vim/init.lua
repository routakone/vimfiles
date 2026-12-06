vim.g.snacks_animate = true

-- todo install conform

-- from lazy vim
-- icons used by other plugins
-- stylua: ignore
local icons = {
  misc = {
    dots = "󰇘",
  },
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
  kinds = {
    Array         = " ",
    Boolean       = "󰨙 ",
    Class         = " ",
    Codeium       = "󰘦 ",
    Color         = " ",
    Control       = " ",
    Collapsed     = " ",
    Constant      = "󰏿 ",
    Constructor   = " ",
    Copilot       = " ",
    Enum          = " ",
    EnumMember    = " ",
    Event         = " ",
    Field         = " ",
    File          = " ",
    Folder        = " ",
    Function      = "󰊕 ",
    Interface     = " ",
    Key           = " ",
    Keyword       = " ",
    Method        = "󰊕 ",
    Module        = " ",
    Namespace     = "󰦮 ",
    Null          = " ",
    Number        = "󰎠 ",
    Object        = " ",
    Operator      = " ",
    Package       = " ",
    Property      = " ",
    Reference     = " ",
    Snippet       = "󱄽 ",
    String        = " ",
    Struct        = "󰆼 ",
    Supermaven    = " ",
    TabNine       = "󰏚 ",
    Text          = " ",
    TypeParameter = " ",
    Unit          = " ",
    Value         = " ",
    Variable      = "󰀫 ",
  },
}

local vimrc = vim.fn.stdpath("config") .. "/vimrc"
vim.cmd.source(vimrc)
-- The vimrc leaves the plugins unloaded for root, and everything below
-- configures them.
if not vim.o.loadplugins then
  return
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

require('lsp-progress').setup({
  client_format = function(_, spinner, series_messages)
    if #series_messages > 0 then
      return spinner
    else
      return nil
    end
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("lazyvim_treesitter", { clear = true }),
  callback = function(ev)
    -- highlighting
    pcall(vim.treesitter.start, ev.buf)
    --local ft, lang = ev.match, vim.treesitter.language.get_lang(ev.match)
    --if lang then
    --  -- highlighting
    --  pcall(vim.treesitter.start, ev.buf)

    --  -- indents
    --  -- vim.opt.indentexpr = "v:lua.LazyVim.treesitter.indentexpr()"

    --  -- folds
    --  -- handled by lsp
    --  -- if LazyVim.set_default("foldmethod", "expr") then
    --  --   LazyVim.set_default("foldexpr", "v:lua.LazyVim.treesitter.foldexpr()")
    --  -- end
    --end
  end,
})

--require('mini.pairs').setup({
--  modes = { insert = true, command = true, terminal = false },
--  -- skip autopair when next character is one of these
--  skip_next = [=[[%w%%%'%[%"%.%`%$]]=],
--  -- skip autopair when the cursor is inside these treesitter nodes
--  skip_ts = { "string" },
--  -- skip autopair when next character is closing pair
--  -- and there are more closing pairs than opening pairs
--  skip_unbalanced = true,
--  -- better deal with markdown code blocks
--  markdown = true,
--})

require('flash').setup({
})

require('dap-go').setup()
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
  defaults = {},
  spec = {
    {
      mode = { "n", "x" },
      { "<leader><tab>", group = "tabs" },
      { "<leader>c", group = "code" },
      { "<leader>d", group = "debug" },
      { "<leader>dp", group = "profiler" },
      { "<leader>f", group = "file/find" },
      { "<leader>g", group = "git" },
      { "<leader>gh", group = "hunks" },
      { "<leader>q", group = "quit/session" },
      { "<leader>s", group = "search" },
      { "<leader>u", group = "ui" },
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
  }
})

require('snacks').setup({
  animate = {},
  -- scroll = {},
  explorer = {},
  -- does not flicker unlike nvim-notify
  -- notifier = { },
  picker = {
    exclude = {
      "Downloads",
      "Pictures",
      "Videos",
    },
  },
  image = {},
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

-- does not show verbose set notifications...
--require('noice').setup({
--  -- format = {
--  --   lsp_progress = { "{spinner} ", hl_group = "NoiceLspProgressSpinner" },
--  --   lsp_progress_done = false,
--  -- },
--  lsp = {
--    progress = {
--      -- use lsp_progress instead for less invasive notification
--      -- enabled = false,
--    },
--    override = {
--      ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
--      ["vim.lsp.util.stylize_markdown"] = true,
--      ["cmp.entry.get_documentation"] = true,
--    },
--  },
--  routes = {
--    {
--      filter = {
--        event = "msg_show",
--        any = {
--          { find = "%d+L, %d+B" },
--          { find = "; after #%d+" },
--          { find = "; before #%d+" },
--        },
--      },
--      view = "mini",
--    },
--  },
--  presets = {
--    bottom_search = true,
--    command_palette = true,
--    long_message_to_split = true,
--  },
--})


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
    --highlights = require("catppuccin.special.bufferline").get_theme(),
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

-- i like mouse more than thinking about my every step
-- require'hardtime'.setup()

require'gitsigns'.setup({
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
    map({ "n", "x" }, "<leader>ghs", ":Gitsigns stage_hunk<CR>", "Stage Hunk")
    map({ "n", "x" }, "<leader>ghr", ":Gitsigns reset_hunk<CR>", "Reset Hunk")
    map("n", "<leader>ghS", gs.stage_buffer, "Stage Buffer")
    map("n", "<leader>ghu", gs.undo_stage_hunk, "Undo Stage Hunk")
    map("n", "<leader>ghR", gs.reset_buffer, "Reset Buffer")
    map("n", "<leader>ghp", gs.preview_hunk_inline, "Preview Hunk Inline")
    map("n", "<leader>ghb", function() gs.blame_line({ full = true }) end, "Blame Line")
    map("n", "<leader>ghB", function() gs.blame() end, "Blame Buffer")
    map("n", "<leader>ghd", gs.diffthis, "Diff This")
    map("n", "<leader>ghD", function() gs.diffthis("~") end, "Diff This ~")
    map({ "o", "x" }, "ih", ":<C-U>Gitsigns select_hunk<CR>", "GitSigns Select Hunk")
  end,
})

require("luasnip.loaders.from_vscode").lazy_load()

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
    disabled_filetypes = { statusline = { "dashboard", "alpha", "ministarter", "snacks_dashboard" } },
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
        require('lsp-progress').progress,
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
      -- stylua: ignore
      -- {
      --   require("lazy.status").updates,
      --   cond = require("lazy.status").has_updates,
      --   color = function() return { fg = Snacks.util.color("Special") } end,
      -- },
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


-- listen lsp-progress event and refresh lualine
vim.api.nvim_create_augroup("lualine_augroup", { clear = true })
vim.api.nvim_create_autocmd("User", {
  group = "lualine_augroup",
  pattern = "LspProgressStatusUpdated",
  callback = require("lualine").refresh,
})

require("grug-far").setup({
  headerMaxWidth = 80
})

-- Plugin configuration
require('blink.cmp').setup({
  snippets = {
    preset = "luasnip"
  },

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
    -- default = { "lsp", "path", "snippets", "buffer", "copilot" },
    -- providers = {
    --   copilot = {
    --     name = "copilot",
    --     module = "blink-cmp-copilot",
    --     score_offset = 100,
    --     async = true,
    --   },
    -- },
    per_filetype = {
      ['copilot-chat'] = { },
      markdown = { },
    }
  }
})

local keys = {
  -- Top Pickers & Explorer
  { "<leader><space>", function() Snacks.picker.smart() end, desc = "Smart Find Files" },
  { "<leader>,", function() Snacks.picker.buffers() end, desc = "Buffers" },
  { "<leader>/", function() Snacks.picker.grep() end, desc = "Grep" },
  { "<leader>:", function() Snacks.picker.command_history() end, desc = "Command History" },
  { "<leader>e", function() Snacks.explorer() end, desc = "File Explorer" },
  -- find
  { "<leader>fb", function() Snacks.picker.buffers() end, desc = "Buffers" },
  { "<leader>fc", function() Snacks.picker.files({ cwd = vim.fn.stdpath("config") }) end, desc = "Find Config File" },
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
  { "<leader>sB", function() Snacks.picker.grep_buffers() end, desc = "Grep Open Buffers" },
  { "<leader>sg", function() Snacks.picker.grep() end, desc = "Grep" },
  { "<leader>sw", function() Snacks.picker.grep_word() end, desc = "Visual selection or word", mode = { "n", "x" } },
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
  { "gd", function() Snacks.picker.lsp_definitions() end, desc = "Goto Definition" },
  { "gD", function() Snacks.picker.lsp_declarations() end, desc = "Goto Declaration" },
  { "grr", function() Snacks.picker.lsp_references() end, nowait = true, desc = "References" },
  { "gI", function() Snacks.picker.lsp_implementations() end, desc = "Goto Implementation" },
  { "gy", function() Snacks.picker.lsp_type_definitions() end, desc = "Goto T[y]pe Definition" },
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
  --{ "<leader>gg", function() Snacks.lazygit() end, desc = "Lazygit" },
  -- in the terminal too, to hide it with the key that opened it
  { "<c-/>",      function() Snacks.terminal() end, desc = "Toggle Terminal", mode = { "n", "t" } },
  { "<c-_>",      function() Snacks.terminal() end, desc = "which_key_ignore", mode = { "n", "t" } },
  -- not in the terminal: there the brackets would never reach the shell
  { "]]",         function() Snacks.words.jump(vim.v.count1) end, desc = "Next Reference" },
  { "[[",         function() Snacks.words.jump(-vim.v.count1) end, desc = "Prev Reference" },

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
  { "<localleader>S", mode = { "n", "o", "x" }, function() require("flash").treesitter() end, desc = "Flash Treesitter" },
  { "r", mode = "o", function() require("flash").remote() end, desc = "Remote Flash" },
  { "R", mode = { "o", "x" }, function() require("flash").treesitter_search() end, desc = "Treesitter Search" },
  { "<c-s>", mode = { "c" }, function() require("flash").toggle() end, desc = "Toggle Flash Search" },
  -- Simulate nvim-treesitter incremental selection
  { "<c-space>", mode = { "n", "o", "x" },
  function()
    require("flash").treesitter({
      actions = {
        ["<c-space>"] = "next",
        ["<BS>"] = "prev"
      }
    })
  end, desc = "Treesitter Incremental Selection" },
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
require 'keymaps'
require 'autocmds'
