-- Status line for colors/khimaira.lua: one accent for the mode, clear elsewhere.
local ok, c = pcall(dofile, vim.fn.expand("~/.config/khimaira-theme/nvim.lua"))
if not ok then
  c = dofile(vim.uv.fs_realpath(vim.fn.stdpath("config")) .. "/../theme/nvim.lua")
end

local function mode(colour)
  return {
    a = { bg = colour, fg = c.bg, gui = "bold" },
    b = { bg = c.hover, fg = c.text },
    c = { bg = "NONE", fg = c.muted },
  }
end

return {
  normal = mode(c.signal),
  insert = mode(c.green),
  visual = mode(c.magenta),
  replace = mode(c.red),
  command = mode(c.yellow),
  terminal = mode(c.blue),
  inactive = { a = { bg = "NONE", fg = c.dim }, b = { bg = "NONE", fg = c.dim }, c = { bg = "NONE", fg = c.dim } },
}
