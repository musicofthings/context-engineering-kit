#!/usr/bin/env python3
"""
update_context_files.py

Live task state belongs in session_handover.md. This script used to rewrite
the AUTO-UPDATED block in CLAUDE.md on every compact, which changed the
cached instruction prefix and duplicated the handover. It no longer writes
CLAUDE.md. The command remains so older hook lines fail soft instead of
erroring.
"""

import argparse
import sys


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", default="compact", choices=["compact", "session-end", "manual"])
    parser.add_argument("--timestamp", default="")
    parser.add_argument("--branch", default="")
    parser.add_argument("--task", default="")
    parser.add_argument("--phase", default="")
    parser.add_argument("--next-action", default="", dest="next_action")
    parser.parse_args()
    print(
        "[update_context] skipped CLAUDE.md — live state stays in session_handover.md",
        file=sys.stderr,
    )


if __name__ == "__main__":
    main()
