-- The desktop theme in Neovim: Khimaira, Lavender, Umbra, Ember, Ichor, Vesper, Sanguine, Space grey or Light, whichever is on.
-- Catppuccin draws it, because it knows all the plugins; the colours come from khimaira-theme. The background is
-- clear, so kitty's cloud shows. khimaira-theme sends SIGUSR1 after a switch, and open windows follow.
local written = vim.fn.expand("~/.config/khimaira-theme/nvim.lua")
local ok, c = pcall(dofile, written)
if not ok then
  -- A machine where khimaira-theme never ran: the Khimaira colours it starts from.
  c = dofile(vim.uv.fs_realpath(vim.fn.stdpath("config")) .. "/../theme/nvim.lua")
end

local light = tonumber(c.bg:sub(2, 3), 16) > 127
local flavour = light and "latte" or "mocha"

-- Without a name, setting the background does not load the old scheme again.
vim.cmd("highlight clear")
vim.g.colors_name = nil
require("catppuccin")
-- Its compiler keeps the options it saw first, so a second theme would get the first one's colours. Load it fresh.
for name in pairs(package.loaded) do
  if name:match("^catppuccin") then
    package.loaded[name] = nil
  end
end
require("catppuccin").setup({
  flavour = flavour,
  transparent_background = true,
  term_colors = true,
  styles = { comments = { "italic" }, conditionals = {} },
  default_integrations = true,
  auto_integrations = true,
  compile_path = vim.fn.stdpath("cache") .. "/khimaira-" .. c.bg:sub(2),
  color_overrides = {
    [flavour] = {
      rosewater = c.ink,
      flamingo = c.bright_red,
      pink = c.bright_magenta,
      mauve = c.magenta,
      red = c.red,
      maroon = c.text,
      peach = c.yellow,
      yellow = c.blue,
      green = c.green,
      teal = c.cyan,
      sky = c.cyan,
      sapphire = c.bright_blue,
      blue = c.signal,
      lavender = c.blue,
      text = c.text,
      subtext1 = c.text,
      subtext0 = c.muted,
      overlay2 = c.muted,
      overlay1 = c.placeholder,
      overlay0 = c.dim,
      surface2 = c.hairline,
      surface1 = c.pressed,
      surface0 = c.hover,
      base = c.bg,
      mantle = c.surface,
      crust = c.surface,
    },
  },
  custom_highlights = {
    Comment = { fg = c.muted },
    CursorLineNr = { fg = c.ink },
    LineNr = { fg = c.dim },
    WinSeparator = { fg = c.hairline },
    DiagnosticWarn = { fg = c.yellow },
  },
})
require("catppuccin").load(flavour)
vim.g.colors_name = "khimaira"

vim.api.nvim_create_autocmd("Signal", {
  group = vim.api.nvim_create_augroup("khimaira_theme", { clear = true }),
  pattern = "SIGUSR1",
  nested = true,
  callback = function()
    if vim.g.colors_name == "khimaira" then
      vim.cmd.colorscheme("khimaira")
      vim.cmd.redraw({ bang = true })
    end
  end,
})
