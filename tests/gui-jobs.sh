#!/usr/bin/env bash
# tests/gui-jobs.sh — Kiwi Apps' job logic without a display or a subprocess:
# "Register and Install" starts the install only after root took every source
# (fixplan N06). The window's methods run on a stand-in that records calls.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=src python3 - <<'PY'
import sys
from kiwi_apps.ui import main

Win = next(c for c in vars(main).values()
           if isinstance(c, type) and "_register_then" in vars(c))


class Fake:
    def __init__(self):
        self.jobs, self.actions, self.toasts = [], [], []

    def _enqueue(self, job, what):
        self.jobs.append(job)

    def _after_cli(self, rc):
        pass

    def run_action(self, verb, names, confirmed=False):
        self.actions.append((verb, tuple(names), confirmed))

    def toast(self, text):
        self.toasts.append(text)


def run(results):
    w = Fake()
    Win._register_then(w, ["https://a.test/x.git", "https://a.test/y.git"][:len(results)],
                       "install", ["app"])
    queued_before = list(w.actions)          # nothing may be queued up front
    for job, rc in zip(list(w.jobs), results):
        job["after"](rc)
    return w, queued_before


bad = 0
def check(name, cond):
    global bad
    print(("ok   " if cond else "BUG  ") + name)
    bad += not cond

w, early = run([0])
check("the install is not queued with the registration", early == [])
check("registered: the install starts, confirmed", w.actions == [("install", ("app",), True)])
w, _ = run([126])
check("registration cancelled: no install", w.actions == [] and len(w.toasts) == 1)
w, _ = run([0, 1])
check("one of two sources refused: no install", w.actions == [])
w, _ = run([0, 0])
check("two sources registered: one install", w.actions == [("install", ("app",), True)])
check("each source is its own `kiwi add --system -- URL`",
      [j["args"] for j in w.jobs] == [["add", "--system", "--", "https://a.test/x.git"],
                                      ["add", "--system", "--", "https://a.test/y.git"]])
sys.exit(1 if bad else 0)
PY
