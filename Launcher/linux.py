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

from linux_store import (BASE, FILES, RECEIPT, checked, install,
                         installed, latest, number, resource)
import linux_desktop as shortcuts
import linux_remove as removal
import linux_update as updater
from linux_update import VERSION

ROOT = shortcuts.data_home()/"world-race"


def warn(detail):
    print("World Race desktop:", detail, file=sys.stderr)


def integrate(home, notify=warn):
    return shortcuts.register(home, installed(home)[0], updater.running_copy(), notify)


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


def uninstall(home, notify=warn, *, delete_profile=False):
    return removal.uninstall(home, notify, delete_profile=delete_profile)


def action(home, name, data=None, report=print, notify=warn, *, delete_profile=False):
    if name == "play":
        play(installed(home)[0])
    elif name == "check":
        return "World Race " + latest()[0]["version"]
    elif name == "verify":
        return check_files(home)
    elif name == "uninstall":
        return uninstall(home, notify, delete_profile=delete_profile)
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
    root.title("World Race Launcher")
    icon = tk.PhotoImage(data=base64.b64encode(shortcuts.logo()))
    root.iconphoto(True, icon)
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
    first_run = label(left, dim, 10)
    footer = tk.Frame(root, bg=night, padx=24, pady=10)
    footer.pack(fill="x")
    tk.Label(footer, text="World Race  /  Linux  ·  Launcher " + VERSION, bg=night,
             fg=dim, font=("Sans", 9)).pack(side="left")
    status = tk.Label(footer, bg=night, fg=aqua, font=("Sans", 10))
    status.pack(side="right")
    pref = removal.language_path(home)
    if not pref.is_file():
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
    removing = False

    def tr(en, de):
        return de if german else en

    def connect_desktop():
        nonlocal snapshot
        warnings = []
        snapshot = shortcuts.register(home, path, updater.running_copy(), warnings.append)
        if warnings:
            messagebox.showwarning("World Race", tr(
                "You can play, but desktop setup is incomplete. Keep the downloaded launcher.",
                "Du kannst spielen, aber die Einrichtung ist unvollständig. Behalte den heruntergeladenen Launcher."
            ) + "\n\n" + "\n".join(warnings))

    def choose_language():
        nonlocal german
        try:
            removal.save_language(home, b"en" if german else b"de")
        except (ValueError, OSError) as exc:
            messagebox.showerror("World Race", str(exc))
            return
        german = not german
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

    def confirm_removal():
        dialog = tk.Toplevel(root, name="uninstall", bg=night)
        dialog.withdraw()
        dialog.transient(root)
        dialog.resizable(False, False)
        dialog.title(tr("Uninstall World Race", "World Race deinstallieren"))
        wrap = min(520, dialog.winfo_screenwidth() - 90)
        body = tk.Frame(dialog, bg=night, padx=24, pady=20)
        body.pack(fill="both", expand=True)
        erase = tk.BooleanVar(dialog, False)
        answer = None

        def line(text, size=11, color=white, weight="normal"):
            item = tk.Label(body, text=text, wraplength=wrap, anchor="w", justify="left",
                            bg=night, fg=color, font=("Sans", size, weight))
            item.pack(fill="x", pady=(0, 9))
            return item

        line(tr("Remove World Race?", "World Race entfernen?"), 16, white, "bold")
        line(tr("This removes the game, its launcher and both menu entries.",
                "Das Spiel, der installierte Launcher und beide Menüeinträge werden entfernt."))
        line(str(home), 10, aqua)
        check = tk.Checkbutton(body, name="profile", text=tr(
            "Also delete my World Race profile", "Auch mein Profil für World Race löschen"),
            font=("Sans", 11, "bold"), anchor="w", wraplength=wrap-35, justify="left",
            padx=4, pady=6, variable=erase, bg=night, fg=white, activebackground=night,
            activeforeground=gold, selectcolor="#163950", highlightthickness=1,
            highlightbackground=night, highlightcolor=aqua)
        check.pack(fill="x", pady=(4, 2))
        keep_text = tr(
            "Your saves, unlocks, ghost laps and settings will be kept for your next installation.",
            "Deine Spielstände, Freischaltungen, Geisterrunden und Einstellungen bleiben für eine "
            "erneute Installation erhalten.")
        delete_text = tr(
            "This permanently deletes saves, unlocks, ghost laps, settings and the game's shader cache "
            "for all versions on this account.",
            "Damit löschst du Spielstände, Freischaltungen, Geisterrunden, Einstellungen und den "
            "Shader-Cache des Spiels für alle Versionen dieses Benutzerkontos dauerhaft.")
        info = line(delete_text, 10, dim)
        actions = tk.Frame(body, bg=night)
        actions.pack(side="bottom", fill="x", pady=(10, 0))

        def accept_removal():
            nonlocal answer
            answer = erase.get()
            dialog.destroy()

        remove = button(actions, tr("Uninstall", "Deinstallieren"), accept_removal)
        remove.configure(bg="#b6343d", fg="white", activebackground="#e95555", activeforeground="white")
        remove.pack(side="right")
        cancel = button(actions, tr("Cancel", "Abbrechen"), dialog.destroy)
        cancel.pack(side="right", padx=(0, 10))
        def show_choice():
            info.config(text=delete_text if erase.get() else keep_text,
                        fg="#ff9191" if erase.get() else dim)

        check.configure(command=show_choice)
        dialog.bind("<Escape>", lambda _: dialog.destroy())
        dialog.protocol("WM_DELETE_WINDOW", dialog.destroy)
        dialog.update_idletasks()
        # Reserve enough room for both choices without moving the buttons.
        w, h = dialog.winfo_reqwidth(), dialog.winfo_reqheight()
        show_choice()
        dialog.update_idletasks()
        w, h = max(w, dialog.winfo_reqwidth()), max(h, dialog.winfo_reqheight())
        dialog.minsize(w, h)
        x = max(0, min(root.winfo_rootx()+(root.winfo_width()-w)//2, dialog.winfo_screenwidth()-w))
        y = max(0, min(root.winfo_rooty()+(root.winfo_height()-h)//2, dialog.winfo_screenheight()-h))
        dialog.geometry(f"+{x}+{y}")
        dialog.deiconify()
        dialog.wait_visibility()
        dialog.grab_set()
        cancel.focus_set()
        dialog.wait_window()
        return answer

    def submit(name):
        nonlocal busy, checking_launcher, replacing, removing
        if busy:
            return
        if name == "check" and snapshot and not checking_launcher:
            checking_launcher = True
            threading.Thread(target=check_launcher, daemon=True).start()
        if name == "update-launcher" and (not launcher or checking_launcher):
            return
        erase = confirm_removal() if name == "uninstall" else False
        if erase is None:
            return
        removing = name == "uninstall"
        busy = True
        replacing = name == "update-launcher"
        refresh()
        status.config(text=tr("Uninstalling…", "Deinstallation…") if removing
                      else tr("Updating launcher…", "Launcher-Update…") if replacing
                      else tr("Checking…", "Prüfen…"))
        envelope = offer[1] if offer and name == "install" else None

        def run():
            try:
                if name == "check":
                    events.put(("offer", latest()))
                elif name == "update-launcher":
                    events.put(("restart", updater.install(snapshot, launcher)))
                else:
                    action(home, name, envelope, lambda msg: events.put(("progress", msg)),
                           lambda msg: events.put(("warning", msg)), delete_profile=erase)
                    events.put(("done", name))
            except removal.GameRunning:
                events.put(("error", tr("Close World Race before uninstalling.",
                                        "Schließe World Race vor der Deinstallation.")))
            except Exception as exc:
                events.put(("offline" if name == "check" else "error", str(exc)))

        threading.Thread(target=run, daemon=True).start()

    def poll():
        nonlocal busy, path, current, offer, launcher, checking_launcher, replacing, removing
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
            if kind == "warning":
                messagebox.showwarning("World Race", value)
                continue
            if kind == "progress":
                status.config(text={"Verifying game files": tr("Verifying…", "Prüfen…"),
                                    "Checking installed data": tr("Checking files…", "Dateien prüfen…")}.get(value, value))
                continue
            if kind == "error" and replacing:
                value = tr("Launcher update failed. You can try again or keep playing.",
                           "Launcher-Update fehlgeschlagen. Du kannst es erneut versuchen oder weiterspielen.") + "\n\n" + value
            busy = False
            replacing = False
            removing = False
            if kind == "offer":
                offer = value
            elif kind == "offline":
                offer = None
            elif kind == "done":
                if value == "uninstall":
                    root.destroy()
                    return
                path, current = installed(home)
                if value in ("install", "repair"):
                    connect_desktop()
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
        language.config(text="DE" if german else "EN", state="disabled" if removing else "normal")
        first_run.config(text=tr(
            "The first time you load a track, the game may pause briefly while Vulkan prepares shaders.",
            "Beim ersten Laden einer Strecke kann das Spiel kurz stocken, während Vulkan Shader vorbereitet."))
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
        if replacing or removing:
            return
        if not busy or messagebox.askokcancel("World Race", tr(
                "Stop and close? You can resume the download later.",
                "Abbrechen und schließen? Du kannst den Download später fortsetzen.")):
            root.destroy()

    root.protocol("WM_DELETE_WINDOW", close)
    if path:
        connect_desktop()
    submit("check")
    poll()
    root.mainloop()


def update_in_terminal(home=None):
    snapshot = integrate(home) if home else updater.running_copy()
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
    if ROOT.is_symlink() or (ROOT/"lock").is_symlink():
        sys.exit("Unexpected link in the installation path.")
    with open(ROOT/"lock", "a", opener=lambda path, flags: os.open(path, flags | os.O_NOFOLLOW, 0o600)) as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            sys.exit("World Race Launcher is already running.")
        if args.action == "update-launcher":
            print(update_in_terminal(ROOT))
        elif args.action:
            result = action(ROOT, args.action)
            if args.action in ("install", "repair"):
                integrate(ROOT)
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
