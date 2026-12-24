return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- Python / FastAPI Optimization
        -- basedpyright reads `basedpyright.analysis`; `python.analysis` would be ignored.
        basedpyright = {
          settings = {
            basedpyright = {
              analysis = {
                autoSearchPaths = true,
                useLibraryCodeForTypes = true,
                diagnosticMode = "openFilesOnly",
              },
            },
          },
        },
        -- TypeScript / React / Redux Optimization
        vtsls = {
          settings = {
            typescript = {
              suggest = { completeFunctionCalls = true },
              inlayHints = {
                parameterNames = { enabled = "all" },
                variableTypes = { enabled = true },
              },
            },
          },
        },
      },
    },
  },
}
