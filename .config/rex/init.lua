-- ~/.config/rex/init.lua
-- tmux muscle memory, layered on top of Rex's defaults.
-- Nothing here rebinds a Rex default: every key is either ctrl+b>… or alt+o,
-- and Rex ships no binding on either. cmd+d, cmd+t, cmd+k, alt+cmd+arrows… keep working.

local P = "ctrl+b" -- tmux prefix (your tmux.conf never changes it)

local function tmux(key, action, args)
  rex.bind(P .. ">" .. key, action, args)
end

-- Prefix twice sends a literal ctrl+b (tmux's `bind C-b send-prefix`):
-- keeps ctrl+b usable for a nested/remote tmux, readline, vim, etc.
tmux("ctrl+b", "pane.send_key", { key = "ctrl+b" })

---------------------------------------------------------------------------
-- From ~/.config/tmux/tmux.conf
---------------------------------------------------------------------------

-- bind s choose-tree -Zs / bind -n M-o choose-tree -Zs
tmux("s", "session.switch")
rex.bind("alt+o", "session.switch")

-- bind r source-file ~/.config/tmux/tmux.conf
tmux("r", "client.config.reload")

-- Pane navigation: h/j/k/l and C-h/C-j/C-k/C-l
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  tmux(key, "pane.focus", { direction = dir })
  tmux("ctrl+" .. key, "pane.focus", { direction = dir })
end

-- Window (= Rex tab) movement
tmux("ctrl+p", "client.tab.previous")
tmux("ctrl+n", "client.tab.next")

-- Splits. Rex has no full-width/height split (tmux -f), so \ and _ split the pane.
tmux("shift+\\", "pane.split", { direction = "right" }) -- |
tmux("\\", "pane.split", { direction = "right" })       -- \  (tmux: split-window -fh)
tmux("-", "pane.split", { direction = "down" })         -- -
tmux("shift+-", "pane.split", { direction = "down" })   -- _  (tmux: split-window -fv)
tmux("shift+5", "pane.split", { direction = "right" })  -- %
tmux("shift+'", "pane.split", { direction = "down" })   -- "

-- bind c new-window
tmux("c", "client.tab.new")

---------------------------------------------------------------------------
-- `bind -r` keys: H/J/K/L resize 5, < > swap window.
-- tmux repeats them for repeat-time without the prefix. Rex has no repeat
-- timer, so the first press does the action AND enters an exclusive "repeat"
-- mode where the bare keys keep working. Escape / enter / q leaves.
---------------------------------------------------------------------------
local RESIZE = 5

rex.action{
  name = "tmux_repeat",
  title = "tmux: act, then enter repeat mode",
  args = { action = "string", direction = "string?", amount = "number?" },
  run = function(ctx, args)
    rex.client.queue(args.action, { direction = args.direction, amount = args.amount })
    rex.client.queue("client.mode.enter", { name = "repeat" })
  end,
}

rex.mode("repeat", { exclusive = true })

for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  tmux("shift+" .. key, "tmux_repeat", { action = "pane.resize", direction = dir, amount = RESIZE })
  rex.bind("repeat/shift+" .. key, "pane.resize", { direction = dir, amount = RESIZE })
end

tmux("shift+,", "tmux_repeat", { action = "client.tab.move.backward" }) -- <
tmux("shift+.", "tmux_repeat", { action = "client.tab.move.forward" })  -- >
rex.bind("repeat/shift+,", "client.tab.move.backward")
rex.bind("repeat/shift+.", "client.tab.move.forward")

rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/q", "client.mode.exit")
-- escape leaves any mode by default

---------------------------------------------------------------------------
-- tmux built-in defaults you never overrode (still muscle memory)
---------------------------------------------------------------------------
tmux("n", "client.tab.next")
tmux("p", "client.tab.previous")
tmux("w", "session.switch")
tmux("z", "pane.zoom")
tmux("x", "pane.close")                 -- kill-pane
tmux("shift+7", "client.tab.close")     -- & kill-window
tmux(",", "client.tab.rename")          -- rename-window
tmux("shift+4", "session.rename")       -- $ rename-session
tmux("shift+9", "session.previous")     -- ( switch-client -p
tmux("shift+0", "session.next")         -- ) switch-client -n
tmux("o", "pane.focus_next")            -- select-pane -t :.+
tmux("shift+1", "pane.move_to_new_tab") -- ! break-pane
tmux("[", "pane.copy_mode.enter")       -- copy-mode (v / V / y already vi-style in Rex)
tmux("]", "pane.paste")                 -- paste-buffer
for i = 1, 9 do                         -- base-index 1: prefix+1 is the first window
  tmux(tostring(i), "client.tab.goto", { index = i })
end
