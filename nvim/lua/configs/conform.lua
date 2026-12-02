local options = {
  formatters_by_ft = {
    lua = { "stylua" },
    css = { "prettier" },
    html = { "prettier" },
    python = {"ruff_fix","ruff_format"}
  },
  formatters = {
    ruff_fix = {
      args = {
        "check",
        "--fix",
        "--force-exclude",
        "--select",
        "I,F401",
        "--exit-zero",
        "--no-cache",
        "--stdin-filename",
        "$FILENAME",
        "-",
      },
    },
  },

  format_on_save = {
    timeout_ms = 500,
    lsp_fallback = true,
  },
}

return options
