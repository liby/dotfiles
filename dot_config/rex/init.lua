require("rex-plugins.agent_usage")
require("rex-plugins.confirm_close")
require("rex-plugins.quote_selection")

-- Ctrl+_ (decimal 31) is the undo key of zsh's line editor and of agent prompts such as Claude Code's and Pi's.
rex.bind("cmd+z", "com.superlogical.terminal.write", { data = "\031" })
rex.bind("cmd+w", "confirm_close")
rex.bind("alt+cmd+w", "confirm_close_tab")
rex.bind("shift+cmd+r", "quote_selection")

-- Rexume reopens Claude Code conversations with the model, effort, and permission mode last used,
-- where Rex's rule would rerun the launch flags.
rex.set("resume.trust.claude", false)
