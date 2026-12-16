-- Obsidian second brain, vault layout documented in "How This Vault Works.md"
-- Uses the maintained community fork (epwalsh/obsidian.nvim is archived).
local vault_path = vim.env.OBSIDIAN_VAULT_PATH or vim.fn.expand("~/obsidian_vault")

return {
  "obsidian-nvim/obsidian.nvim",
  version = "*", -- latest release
  ft = "markdown",
  cmd = "Obsidian", -- allow `:Obsidian today` etc. from any buffer
  -- <leader>z = "zettel" (<leader>o is taken by overseer/otter/toggleterm)
  keys = {
    { "<leader>z", "", desc = "+zettel (obsidian)" },
    { "<leader>zn", "<cmd>Obsidian new<cr>", desc = "New note (inbox)" },
    { "<leader>zo", "<cmd>Obsidian quick_switch<cr>", desc = "Open note" },
    { "<leader>zs", "<cmd>Obsidian search<cr>", desc = "Search vault" },
    { "<leader>zd", "<cmd>Obsidian today<cr>", desc = "Daily note (today)" },
    { "<leader>zg", "<cmd>Obsidian tags<cr>", desc = "Tags" },
    { "<leader>zh", "<cmd>Obsidian open Home<cr>", desc = "Open Home in Obsidian app" },
  },
  ---@module 'obsidian'
  ---@type obsidian.config
  opts = {
    legacy_commands = false, -- use `:Obsidian <subcommand>` (legacy :ObsidianX removed in 4.0)

    workspaces = {
      { name = "Obsidian Vault", path = vault_path },
    },

    -- New notes go to the inbox; process them weekly into 01-zettelkasten
    notes_subdir = "00-inbox",
    new_notes_location = "notes_subdir",

    -- Filename = note title (e.g. "Kubernetes Service.md") so [[links]] stay readable.
    -- Falls back to a timestamp ID when no title is given.
    note_id_func = function(title)
      if title ~= nil and vim.trim(title) ~= "" then
        local clean = title:gsub('[\\/:*?"<>|#^%[%]]', "")
        return vim.trim(clean)
      end
      return require("obsidian.builtin").zettel_id()
    end,

    note = {
      template = "Zettel.md", -- relative to templates.folder
    },

    link = {
      style = "wiki",
      format = "shortest",
    },

    completion = {
      min_chars = 2, -- served via the in-process LSP, so blink.cmp picks it up automatically
    },

    -- Keep custom properties and make sure area/project always exist
    frontmatter = {
      -- Don't manage frontmatter for agent skills (SKILL.md must follow the Agent Skills spec)
      -- (receives the vault-relative path, e.g. "skills/second-brain-notes/SKILL.md")
      enabled = function(fname)
        return not (fname and tostring(fname):match("^skills/"))
      end,
      func = function(note)
        local out = require("obsidian.builtin").frontmatter(note)
        if out.area == nil then
          out.area = ""
        end
        if out.project == nil then
          out.project = ""
        end
        return out
      end,
      sort = { "id", "aliases", "tags", "type", "status", "area", "project", "created" },
    },

    templates = {
      folder = "templates",
      date_format = "YYYY-MM-DD",
      time_format = "HH:mm",
    },

    daily_notes = {
      folder = "04-daily",
      date_format = "YYYY-MM-DD",
      template = "Daily.md",
      default_tags = { "daily" },
      workdays_only = false,
    },

    attachments = {
      folder = "attachments",
    },

    callbacks = {
      -- buffer-local keymaps, set for every note buffer
      enter_note = function(_)
        vim.keymap.set("n", "<leader>of", "<cmd>Obsidian follow_link<cr>", { buffer = true, desc = "[O]bsidian [F]ollow link" })
        vim.keymap.set("n", "<leader>od", "<cmd>Obsidian toggle_checkbox<cr>", { buffer = true, desc = "[O]bsidian [D]one (toggle checkbox)" })
        vim.keymap.set("n", "<leader>zb", "<cmd>Obsidian backlinks<cr>", { buffer = true, desc = "Backlinks" })
        vim.keymap.set("n", "<leader>zl", "<cmd>Obsidian links<cr>", { buffer = true, desc = "Outgoing links" })
        vim.keymap.set("n", "<leader>zt", "<cmd>Obsidian template<cr>", { buffer = true, desc = "Insert template" })
        vim.keymap.set("n", "<leader>zr", "<cmd>Obsidian rename<cr>", { buffer = true, desc = "Rename note (updates links)" })
        vim.keymap.set("v", "<leader>zx", ":Obsidian extract_note<cr>", { buffer = true, desc = "Extract selection to note" })
      end,
    },
  },
}
