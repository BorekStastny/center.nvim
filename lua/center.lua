local M = {}
M.config = {
  width = 0.25,
}
M.setup = function(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
end

M.vertical_split_count = function()
  local layout = vim.fn.winlayout()
  local function walk(node)
    if node[1] == "row" then
      local count = 0
      for _, child in ipairs(node[2]) do
        if child[1] == "leaf" then
          count = count + 1
        else
          count = count + walk(child)
        end
      end
      return count
    elseif node[1] == "col" then
      local max_count = 0
      for _, child in ipairs(node[2]) do
        max_count = math.max(max_count, walk(child))
      end
      return max_count
    else -- "leaf"
      return 1
    end
  end
  return walk(layout)
end

M.create_offset_window = function()
  vim.cmd("leftabove vsplit")
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true) -- [listed=false], [scratch=true]
  vim.api.nvim_win_set_buf(0, buf)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = false
  vim.bo[buf].buflisted = false
  vim.bo[buf].filetype = "left_offset_scratch"

  -- vim.wo[win].number = false
  -- vim.wo[win].relativenumber = false
  -- vim.wo[win].cursorline = false
  -- vim.wo[win].signcolumn = "no"
  -- vim.wo[win].foldcolumn = "0"
  -- vim.wo[win].wrap = false
  -- vim.wo[win].list = false
  -- vim.wo[win].colorcolumn = ""

  local ui = vim.api.nvim_list_uis()[1]
  vim.api.nvim_win_set_width(win, math.floor(ui.width * M.config.width))
  vim.cmd("setlocal winfixwidth")
  vim.cmd("wincmd p")
end
local function is_offset_buffer(buf)
  local bo = vim.bo[buf]
  return (bo.buftype == "nofile") and (bo.filetype == "left_offset_scratch")
end

local function is_offset_buffer_active()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    if is_offset_buffer(buf) then
      return true
    end
  end
end

M.close_offset_windows = function()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    if is_offset_buffer(buf) then
      vim.api.nvim_win_close(win, false)
    end
  end
end

-- Create offset window autocmd
vim.api.nvim_create_autocmd({ "WinEnter", "WinResized" }, {
  callback = function()
    -- ignore floating windows
    local win = vim.api.nvim_get_current_win()
    if vim.api.nvim_win_get_config(win).relative ~= "" then
      return
    end
    -- schedule to make it work when closing a window
    if M.vertical_split_count() == 1 then
      vim.schedule(function()
        M.create_offset_window()
      end)
    end
  end,
})

-- Create offset window autocmd
vim.api.nvim_create_autocmd({ "VimEnter" }, {
  callback = function()
    if vim.fn.argv(0) ~= "" then
      M.create_offset_window()
    end
  end,
})

-- Close offset window autocmd (multiple content windows are in use)
vim.api.nvim_create_autocmd({ "WinEnter", "WinResized" }, {
  callback = function()
    if M.vertical_split_count() > 2 then
      M.close_offset_windows()
    end
  end,
})

-- Close offset window autocmd (last content window is being closed)
vim.api.nvim_create_autocmd({ "QuitPre" }, {
  callback = function()
    local win = vim.api.nvim_get_current_win()
    if vim.api.nvim_win_get_config(win).relative == "" then
      if M.vertical_split_count() == 2 then
        M.close_offset_windows()
      end
    end
  end,
})

-- Make the offset window loose focus autocmd
vim.api.nvim_create_autocmd("WinEnter", {
  callback = function()
    local buf = vim.api.nvim_get_current_buf()
    if is_offset_buffer(buf) then
      vim.cmd("wincmd l")
    end
  end,
})

return M
