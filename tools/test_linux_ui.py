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
        assert module["removal"].language_path(home).read_text().upper() == lang.cget("text")
        assert primary.cget("text") == ("PLAY" if old == "DE" else "SPIELEN")
        # Select the real context-menu entry, opt in and then cancel. Never
        # confirm removal from a UI smoke test, even in a disposable profile.
        before = (home/"active").read_bytes()
        menu = next(w for w in controls(window) if isinstance(w, tk.Menu))
        buttons["•••"].invoke()
        assert menu.winfo_ismapped()
        item = menu.index("end")
        assert menu.entrycget(item, "label") == ("Uninstall…" if old == "DE" else "Deinstallieren…")
        menu.unpost()
        menu.grab_release()

        def cancel():
            dialog = window.nametowidget(".uninstall")
            check = next(w for w in controls(dialog) if isinstance(w, tk.Checkbutton))
            assert not int(check.getvar(check.cget("variable")))
            check.invoke()
            assert int(check.getvar(check.cget("variable")))
            text = " ".join(w.cget("text") for w in controls(dialog) if isinstance(w, tk.Label))
            assert ("permanently" if old == "DE" else "dauerhaft") in text
            button = next(w for w in controls(dialog) if isinstance(w, tk.Button)
                          and w.cget("text") in ("Cancel", "Abbrechen"))
            window.cancel_tested = True
            button.invoke()

        window.after(250, cancel)
        menu.invoke(item)
        assert getattr(window, "cancel_tested", False)
        assert (home/"active").read_bytes() == before and (home/app.name).is_file()
        print("Verified play, language and uninstall cancellation in", window.winfo_geometry())
        window.passed = True
        window.destroy()

    window.after(200, test)
    window.after(35000, window.destroy)
    original(window)
    assert getattr(window, "passed", False)


tk.Tk.mainloop = exercise
module["desktop"](home)
