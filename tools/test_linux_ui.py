"""Exercise the actual Linux zipapp in an isolated CI profile and Xvfb."""
from pathlib import Path
import os
import runpy
import sys
import tkinter as tk

app = Path(__file__).resolve().parents[1]/"Build/WorldRaceLauncher-Linux.pyz"
assert Path(os.environ["XDG_DATA_HOME"]).resolve().is_relative_to(Path(os.environ["RUNNER_TEMP"]).resolve())
sys.path.insert(0, str(app))
module = runpy.run_path(str(app))
home = module["ROOT"]
original = tk.Tk.mainloop


def exercise(window):
    def controls(parent):
        for widget in parent.winfo_children():
            yield widget
            yield from controls(widget)

    def test():
        buttons = {w.cget("text"): w for w in controls(window) if isinstance(w, tk.Button)}
        lang = buttons.get("EN") or buttons.get("DE")
        primary = buttons.get("PLAY") or buttons.get("SPIELEN")
        if primary and primary.cget("state") == "disabled":
            window.after(100, test)
            return
        assert lang and primary and buttons["•••"].winfo_ismapped()
        old = lang.cget("text")
        lang.invoke()
        assert old != lang.cget("text")
        assert (home/"language").read_text().upper() == lang.cget("text")
        assert primary.cget("text") == ("PLAY" if old == "DE" else "SPIELEN")
        print("Verified launch controls and language preference in", window.winfo_geometry())
        window.passed = True
        window.destroy()

    window.after(200, test)
    window.after(35000, window.destroy)
    original(window)
    assert getattr(window, "passed", False)


tk.Tk.mainloop = exercise
module["desktop"](home)
