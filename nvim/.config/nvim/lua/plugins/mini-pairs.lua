-- Python docstrings: typing """ (or ''') expands to """|""" with the cursor in the middle.
-- Builds on top of LazyVim's mini.pairs wrapper (which already handles ``` in markdown).
return {
  "nvim-mini/mini.pairs",
  config = function(_, opts)
    LazyVim.mini.pairs(opts)

    local pairs = require("mini.pairs")
    local open = pairs.open
    local filetypes = { python = true }

    pairs.open = function(pair, neigh_pattern)
      local q = pair:sub(1, 1)
      if vim.fn.getcmdline() == "" and (q == '"' or q == "'") and filetypes[vim.bo.filetype] then
        local col = vim.api.nvim_win_get_cursor(0)[2]
        local before = vim.api.nvim_get_current_line():sub(1, col)
        -- exactly two quotes before the cursor (not three or more)
        if before:sub(-2) == q .. q and before:sub(-3, -3) ~= q then
          return q .. q:rep(3) .. vim.api.nvim_replace_termcodes(("<Left>"):rep(3), true, true, true)
        end
      end
      return open(pair, neigh_pattern)
    end
  end,
}
