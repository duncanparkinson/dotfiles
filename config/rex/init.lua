rex.bind("ctrl+f>ctrl+f", "pane.send_key", { key = "ctrl+f" })
rex.bind("ctrl+f>ctrl+l", "pane.send_key", { key = "ctrl+l" })
rex.bind("ctrl+f>ctrl+h", "pane.send_key", { key = "ctrl+h" })
rex.bind("ctrl+f>ctrl+j", "pane.send_key", { key = "ctrl+j" })
rex.bind("ctrl+f>ctrl+k", "pane.send_key", { key = "ctrl+k" })

local keeps_navigation_keys = { vim = true, nvim = true, vimdiff = true, view = true, fzf = true }

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, function(ctx)
    local process = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
    local name = process and process.foreground and process.foreground.name
    if keeps_navigation_keys[name] then return false end
    rex.session.focus_direction({ direction = direction, wrap = false })
    return true
  end)
end
rex.bind("ctrl+f>r", "client.config.reload")
rex.bind("ctrl+f>\\", "pane.split", { direction = "right" })
rex.bind("ctrl+f>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+f>-", "pane.split", { direction = "down" })
rex.bind("ctrl+f>c", "client.tab.new")
rex.bind("ctrl+f>g", "pane.split", { direction = "right" })
rex.bind("ctrl+f>=", "pane.balance")
rex.bind("ctrl+f>ctrl+a", "pane.focus_next")
rex.bind("ctrl+f>ctrl+t", "pane.split", { direction = "down" })

rex.action{
  name = "fingers",
  title = "Pick From Output",
  run = function(ctx)
    return rex.session.new_layer{
      session_id = ctx.session_id,
      bounds = { 0.1, 0.1, 0.8, 0.8 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = { command = { "/Users/duncan/.dotfiles/bin/rex-fingers", ctx.block_id } },
      },
    }
  end,
}
rex.bind("ctrl+f>shift+f", "fingers")

rex.action{
  name = "reset_claude",
  title = "Clear Claude And Resume Handoff",
  run = function(ctx)
    return rex.session.new_layer{
      session_id = ctx.session_id,
      bounds = { 0.2, 0.4, 0.6, 0.2 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = { command = { "/Users/duncan/.dotfiles/bin/rex-reset", ctx.block_id } },
      },
    }
  end,
}
rex.bind("ctrl+f>shift+r", "reset_claude")

rex.action{
  name = "ask_claude",
  title = "Ask A Temporary Claude",
  run = function(ctx)
    return rex.session.new_layer{
      session_id = ctx.session_id,
      bounds = { 0.1, 0.1, 0.8, 0.8 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = { command = { "/Users/duncan/.dotfiles/bin/rex-ask", ctx.block_id } },
      },
    }
  end,
}
rex.bind("ctrl+f>a", "ask_claude")
rex.bind("ctrl+f>[", "pane.copy_mode.enter")
rex.bind("ctrl+f>z", "pane.zoom")
rex.bind("ctrl+f>x", "pane.close")
rex.bind("ctrl+f>s", "session.switch")
rex.bind("ctrl+f>left", "pane.focus.left")
rex.bind("ctrl+f>right", "pane.focus.right")
rex.bind("ctrl+f>up", "pane.focus.up")
rex.bind("ctrl+f>down", "pane.focus.down")
rex.bind("shift+left", "pane.resize", { amount = 2, direction = "left" })
rex.bind("shift+right", "pane.resize", { amount = 2, direction = "right" })
rex.bind("shift+down", "pane.resize", { amount = 1, direction = "down" })
rex.bind("shift+up", "pane.resize", { amount = 1, direction = "up" })
rex.bind("ctrl+left", "pane.resize", { amount = 10, direction = "left" })
rex.bind("ctrl+right", "pane.resize", { amount = 10, direction = "right" })
rex.bind("ctrl+down", "pane.resize", { amount = 5, direction = "down" })
rex.bind("ctrl+up", "pane.resize", { amount = 5, direction = "up" })

rex.bind("alt+b", "pane.send_key", { key = "alt+b" })
rex.bind("alt+f", "pane.send_key", { key = "alt+f" })

rex.bind("cmd+left", "pane.focus_previous")
rex.bind("cmd+right", "pane.focus_next")
rex.bind("shift+cmd+left", "client.tab.move", { direction = "backward" })
rex.bind("shift+cmd+right", "client.tab.move", { direction = "forward" })
