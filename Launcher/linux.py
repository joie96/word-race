"""World Race for Linux. Run without arguments for the desktop launcher."""
import argparse
import base64
import locale
import os
from pathlib import Path
import platform
import queue
import subprocess
import sys
import threading
import webbrowser

from linux_store import (BASE, FILES, RECEIPT, atomic, checked, install,
                         installed, latest, number, remove_files, resource)
import linux_update as updater
from linux_update import VERSION

ROOT = Path(os.environ.get("XDG_DATA_HOME") or Path.home()/".local/share")/"world-race"


def play(path):
    if not path:
        raise ValueError("Install World Race first")
    exe = path/FILES[0]
    if exe.is_symlink() or not exe.is_file():
        raise ValueError("Missing game executable")
    subprocess.Popen([str(exe)], cwd=path, start_new_session=True)


def check_files(home):
    path, data = installed(home)
    if not path or not all(checked(path, f) for f in data["files"]):
        raise ValueError("Game files need repair")
    return "World Race " + data["version"] + " OK"


def uninstall(home):
    path, data = installed(home)
    if path:
        (home/"active").unlink()
        remove_files(path, data)
    return "Game removed. Player settings and saves kept."


def action(home, name, data=None, report=print):
    if name == "play":
        play(installed(home)[0])
    elif name == "check":
        return "World Race " + latest()[0]["version"]
    elif name == "verify":
        return check_files(home)
    elif name == "uninstall":
        return uninstall(home)
    else:
        if name == "repair":
            path, _ = installed(home)
            if not path:
                raise ValueError("No game installed")
            data = (path/RECEIPT).read_bytes()
        if data is None:
            _, data = latest()
        path = install(home, data, report)
        return "Ready: " + str(path/FILES[0])


def desktop(home):
    import tkinter as tk
    from tkinter import messagebox

    root = tk.Tk()
    root.title("World Race")
    root.configure(bg="#061323")
    root.resizable(False, False)
    root.option_add("*Font", "Sans 11")
    night, white, dim, gold, aqua = "#061323", "#e7f2ff", "#adcadf", "#ffcb2e", "#64e1ff"
    source = tk.PhotoImage(data=base64.b64encode(resource("AbyssRun.png")))
    art = source.subsample(max(1, round(source.width() / 820)))
    width = art.width()
    tk.Label(root, image=art, bd=0, bg=night).pack()
    banner = tk.Frame(root, bg="#0f3045", padx=18, pady=9)
    bottom = tk.Frame(root, bg=night, padx=24, pady=17)
    bottom.pack(fill="x")
    left = tk.Frame(bottom, bg=night)
    left.pack(side="left", fill="both", expand=True)
    right = tk.Frame(bottom, bg=night)
    right.pack(side="right", padx=(16, 0), anchor="n")

    def label(parent, color, size, weight="normal"):
        widget = tk.Label(parent, fg=color, bg=night, anchor="w", justify="left",
                          wraplength=max(270, width-325), font=("Sans", size, weight))
        widget.pack(fill="x", pady=4)
        return widget

    def button(parent, text, cmd):
        return tk.Button(parent, text=text, command=cmd, relief="flat", fg=white,
                         bg="#122b43", activebackground=aqua, activeforeground=night,
                         cursor="hand2", padx=12, pady=7, highlightthickness=0)

    notice = tk.Label(banner, fg=white, bg="#0f3045", anchor="w", justify="left",
                      font=("Sans", 11, "bold"), wraplength=max(200, width-340))
    notice.pack(side="left", fill="x", expand=True)
    later = button(banner, "", banner.pack_forget)
    later.pack(side="right")
    accept = button(banner, "", lambda: submit("update-launcher"))
    accept.config(bg=aqua, fg=night)
    accept.pack(side="right", padx=(6, 8))
    heading = label(left, aqua, 13, "bold")
    notes = label(left, white, 10)
    footer = tk.Frame(root, bg=night, padx=24, pady=10)
    footer.pack(fill="x")
    tk.Label(footer, text="World Race  /  Linux  ·  Launcher " + VERSION, bg=night,
             fg=dim, font=("Sans", 9)).pack(side="left")
    status = tk.Label(footer, bg=night, fg=aqua, font=("Sans", 10))
    status.pack(side="right")
    pref = home/"language"
    german = (pref.read_text().strip() == "de" if pref.exists()
              else (locale.getlocale()[0] or "").startswith("de"))
    events = queue.Queue()
    path, current = installed(home)
    offer = None
    launcher = None
    snapshot = updater.running_copy()
    checking_launcher = False
    busy = False
    replacing = False

    def tr(en, de):
        return de if german else en

    def choose_language():
        nonlocal german
        german = not german
        atomic(pref, b"de" if german else b"en")
        refresh()

    def start_game():
        try:
            play(path)
            root.destroy()
        except (OSError, ValueError) as exc:
            messagebox.showerror("World Race", str(exc))

    def check_launcher():
        try:
            events.put(("launcher", updater.check()))
        except Exception as exc:
            # An unavailable launcher feed must not block playing or game updates.
            print("Launcher check:", exc, file=sys.stderr)
            events.put(("launcher", None))

    def submit(name):
        nonlocal busy, checking_launcher, replacing
        if busy:
            return
        if name == "check" and snapshot and not checking_launcher:
            checking_launcher = True
            threading.Thread(target=check_launcher, daemon=True).start()
        if name == "update-launcher" and (not launcher or checking_launcher):
            return
        if name == "uninstall" and not messagebox.askyesno("World Race", tr(
                "Remove the game and keep your saves?", "Spiel deinstallieren und Spielstände behalten?")):
            return
        busy = True
        replacing = name == "update-launcher"
        refresh()
        status.config(text=tr("Updating launcher…", "Launcher-Update…") if replacing
                      else tr("Checking…", "Prüfen…"))
        envelope = offer[1] if offer and name == "install" else None

        def run():
            try:
                if name == "check":
                    events.put(("offer", latest()))
                elif name == "update-launcher":
                    events.put(("restart", updater.install(snapshot, launcher)))
                else:
                    action(home, name, envelope, lambda msg: events.put(("progress", msg)))
                    events.put(("done", name))
            except Exception as exc:
                events.put(("offline" if name == "check" else "error", str(exc)))

        threading.Thread(target=run, daemon=True).start()

    def poll():
        nonlocal busy, path, current, offer, launcher, checking_launcher, replacing
        while not events.empty():
            kind, value = events.get_nowait()
            if kind == "launcher":
                checking_launcher = False
                launcher = value
                if launcher:
                    banner.pack(before=bottom, fill="x")
                else:
                    banner.pack_forget()
                update_banner()
                continue
            if kind == "restart":
                try:
                    os.execv(sys.executable, [sys.executable, str(value)])
                except OSError:
                    messagebox.showinfo("World Race", tr(
                        "Update installed. Please reopen the launcher.",
                        "Update installiert. Bitte öffne den Launcher erneut."))
                    root.destroy()
                    return
            if kind == "progress":
                status.config(text={"Verifying game files": tr("Verifying…", "Prüfen…"),
                                    "Checking installed data": tr("Checking files…", "Dateien prüfen…")}.get(value, value))
                continue
            if kind == "error" and replacing:
                value = tr("Launcher update failed. You can try again or keep playing.",
                           "Launcher-Update fehlgeschlagen. Du kannst es erneut versuchen oder weiterspielen.") + "\n\n" + value
            busy = False
            replacing = False
            if kind == "offer":
                offer = value
            elif kind == "offline":
                offer = None
            elif kind == "done":
                path, current = installed(home)
            refresh()
            if kind == "error":
                messagebox.showerror("World Race", value)
            if kind == "offline":
                status.config(text=tr("Offline · retry ↻", "Offline · erneut prüfen ↻"))
            if kind == "done" and value == "verify":
                status.config(text=tr("Files verified", "Dateien geprüft"))
        root.after(100, poll)

    main = button(right, "", None)
    main.configure(bg=gold, fg=night, font=("Sans", 13, "bold"), width=13, pady=12)
    main.pack(side="left")
    menu = tk.Menu(root, tearoff=False)
    more = button(right, "•••", lambda: menu.tk_popup(more.winfo_rootx(), more.winfo_rooty()+more.winfo_height()))
    language = button(root, "", choose_language)
    language.place(relx=1, x=-14, y=12, anchor="ne")
    button(root, "GitHub", lambda: webbrowser.open(BASE.split("/releases/")[0])).place(
        relx=1, x=-80, y=12, anchor="ne")
    recheck = button(root, "↻", lambda: submit("check"))
    recheck.place(relx=1, x=-175, y=12, anchor="ne")

    def update_banner():
        if launcher:
            notice.config(text=tr("Launcher {} is available", "Launcher {} ist verfügbar").format(launcher[0]))
            accept.config(text=tr("Update and restart", "Aktualisieren und neu starten"),
                          state="disabled" if busy or checking_launcher else "normal")
            later.config(text=tr("Later", "Später"), state="disabled" if replacing else "normal")

    def refresh():
        update_banner()
        update = offer and current and number(offer[0]["version"]) > number(current["version"])
        shown = offer[0] if offer and (update or not current) else current
        language.config(text="DE" if german else "EN")
        heading.config(text=tr("PATCH NOTES", "PATCHNOTIZEN") + ("  /  " + shown["version"] if shown else ""))
        notes.config(text="\n".join("•  " + line for line in shown["de" if german else "en"]) if shown else "World Race")
        main.config(state="disabled" if busy else "normal",
                    text="UPDATE" if update else tr("PLAY", "SPIELEN") if path else tr("INSTALL", "INSTALLIEREN"),
                    command=start_game if path and not update else lambda: submit("install"))
        recheck.config(state="disabled" if busy else "normal")
        more.pack_forget()
        menu.delete(0, tk.END)
        if path:
            more.pack(side="left", padx=(8, 0))
            more.config(state="disabled" if busy else "normal")
            if update:
                menu.add_command(label=tr("Play", "Spielen"), command=start_game)
                menu.add_separator()
            menu.add_command(label=tr("Verify game files", "Spieldateien prüfen"), command=lambda: submit("verify"))
            menu.add_command(label=tr("Repair installation", "Installation reparieren"), command=lambda: submit("repair"))
            menu.add_separator()
            menu.add_command(label=tr("Uninstall…", "Deinstallieren…"), command=lambda: submit("uninstall"))
        if not busy:
            status.config(text=tr("Ready", "Bereit") if path else "")

    def close():
        if replacing:
            return
        if not busy or messagebox.askokcancel("World Race", tr(
                "Stop and close? You can resume the download later.",
                "Abbrechen und schließen? Du kannst den Download später fortsetzen.")):
            root.destroy()

    root.protocol("WM_DELETE_WINDOW", close)
    submit("check")
    poll()
    root.mainloop()


def update_in_terminal():
    snapshot = updater.running_copy()
    updater.check_target(snapshot)
    offer = updater.check()
    if not offer:
        return "World Race Launcher " + VERSION + " is up to date."
    prompt = f"Update World Race Launcher to {offer[0]}? [y/N] "
    if not sys.stdin.isatty() or input(prompt).strip().lower() not in ("y", "yes"):
        return "Launcher unchanged."
    updater.install(snapshot, offer)
    return "Updated World Race Launcher to " + offer[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", action="version", version="World Race Launcher " + VERSION)
    parser.add_argument("action", nargs="?", choices=(
        "install", "play", "check", "verify", "repair", "uninstall", "update-launcher"))
    args = parser.parse_args()
    if sys.version_info < (3, 11):
        sys.exit("Install Python 3.11 or later.")
    if sys.platform != "linux" or platform.machine() not in ("x86_64", "amd64"):
        sys.exit("This launcher requires Linux x86-64.")
    import fcntl
    ROOT.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (ROOT/"lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            sys.exit("World Race Launcher is already running.")
        if args.action == "update-launcher":
            print(update_in_terminal())
        elif args.action:
            result = action(ROOT, args.action)
            if result:
                print(result)
        else:
            if not (os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")):
                sys.exit("No desktop detected. Use --help for terminal commands.")
            try:
                desktop(ROOT)
            except ImportError:
                sys.exit("Install python3-tk for the window or use the install and play commands.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
