# Agent status in the sidebar

Nothing to set up. Claude Code (2.1.295 or later) and OpenCode report their state through
OSC 7501, and Boo shows it as working, waiting, done or failed on the tab.

Other programs are picked up from progress reports (OSC 9;4), notifications (OSC 9 / 777),
the bell and finished commands.

Not shown: reports for a program's sub-tasks (OSC 7501 with an `id`). Claude Code does not
report inside tmux unless tmux itself supports the protocol.
