-- tmux-style ctrl+space prefix (matches ~/.dotfiles/tmux/.tmux.conf)

rex.bind("ctrl+space>ctrl+space", "pane.send_key", { key = "ctrl+space" }) -- pass prefix through
rex.bind("ctrl+space>r", "client.config.reload")

-- tabs (tmux windows)
rex.bind("ctrl+space>c", "client.tab.new")
rex.bind("ctrl+space>n", "client.tab.next")
rex.bind("ctrl+space>p", "client.tab.previous")
rex.bind("ctrl+space>,", "client.tab.rename")
rex.bind("ctrl+space>shift+7", "client.tab.close") -- tmux &
for i = 1, 9 do
  rex.bind("ctrl+space>" .. i, "client.tab.goto", { index = i })
end

-- splits and panes
rex.bind("ctrl+space>shift+5", "pane.split", { direction = "right" }) -- tmux %
rex.bind("ctrl+space>shift+'", "pane.split", { direction = "down" }) -- tmux "
rex.bind("ctrl+space>left", "pane.focus", { direction = "left" })
rex.bind("ctrl+space>right", "pane.focus", { direction = "right" })
rex.bind("ctrl+space>up", "pane.focus", { direction = "up" })
rex.bind("ctrl+space>down", "pane.focus", { direction = "down" })
rex.bind("ctrl+space>o", "pane.focus_next")
rex.bind("ctrl+space>z", "pane.zoom")
rex.bind("ctrl+space>x", "pane.close")
rex.bind("ctrl+space>shift+1", "pane.move_to_new_tab") -- tmux !

-- single-shot resize; use resize mode below for repeated taps (no repeat timer in rex)
rex.bind("ctrl+space>h", "pane.resize", { direction = "left" })
rex.bind("ctrl+space>j", "pane.resize", { direction = "down" })
rex.bind("ctrl+space>k", "pane.resize", { direction = "up" })
rex.bind("ctrl+space>l", "pane.resize", { direction = "right" })

rex.mode("resize", { exclusive = true })
rex.bind("ctrl+space>shift+r", "client.mode.enter", { name = "resize" })
rex.bind("resize/h", "pane.resize", { direction = "left" })
rex.bind("resize/j", "pane.resize", { direction = "down" })
rex.bind("resize/k", "pane.resize", { direction = "up" })
rex.bind("resize/l", "pane.resize", { direction = "right" })
rex.bind("resize/escape", "client.mode.exit")
rex.bind("resize/enter", "client.mode.exit")

-- prefix + w sub-table (one-shot, like tmux switch-client -T prefix-w)
rex.mode("prefix-w", { exclusive = true })
rex.bind("ctrl+space>w", "client.mode.enter", { name = "prefix-w", once = true })
rex.bind("prefix-w/x", "client.tab.close")
rex.bind("prefix-w/c", "client.tab.new")
rex.bind("prefix-w/v", "pane.split", { direction = "right" })
rex.bind("prefix-w/s", "pane.split", { direction = "down" })
rex.bind("prefix-w/m", "pane.zoom")
rex.bind("prefix-w/w", "session.switch")
rex.bind("prefix-w/escape", "client.mode.exit")

-- sessions
rex.bind("ctrl+space>s", "session.switch")
rex.bind("ctrl+space>shift+4", "session.rename") -- tmux $
rex.bind("ctrl+space>shift+9", "session.previous") -- tmux (
rex.bind("ctrl+space>shift+0", "session.next") -- tmux )
