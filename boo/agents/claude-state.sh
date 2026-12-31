#!/bin/sh
# Claude Code hook: tells Boo what a session is doing. Usage: claude-state.sh working|waiting|done
case "$1" in
    working) seq='\u001b]9;4;3\u0007' ;;
    waiting) seq='\u001b]777;notify;Claude Code;Waiting for you\u0007' ;;
    done)    seq='\u001b]9;4;0\u0007' ;;
    *) exit 0 ;;
esac
printf '{"terminalSequence":"%s"}\n' "$seq"
