"""Run a local Godot graphics test without putting its window over other apps.

Windows only. Godot's --headless uses the dummy renderer. A new Win32 desktop
lets Direct3D or Vulkan, the game window and display sizes work as usual.
This runner never makes the desktop active and never touches other windows.
It fails closed if Windows cannot create a test desktop. No elevation needed.

From the project directory:
python tools/render_windows.py --path Game --script res://tests/test_surfaces.gd -- --test
python tools/render_windows.py --package Build/WorldRace/WorldRace.exe --disable-vsync -- --benchmark --4k
"""
import ctypes as c
from ctypes import wintypes as w
from pathlib import Path
import os
import shutil
import subprocess
import sys
import time
import uuid
from contextlib import contextmanager

if sys.platform != "win32":
    raise SystemExit("Windows graphics test only")

user = c.WinDLL("user32", use_last_error=True)
kernel = c.WinDLL("kernel32", use_last_error=True)


class StartupInfo(c.Structure):
    _fields_ = [
        ("cb", w.DWORD), ("lpReserved", w.LPWSTR), ("lpDesktop", w.LPWSTR), ("lpTitle", w.LPWSTR),
        ("dwX", w.DWORD), ("dwY", w.DWORD), ("dwXSize", w.DWORD), ("dwYSize", w.DWORD),
        ("dwXCountChars", w.DWORD), ("dwYCountChars", w.DWORD), ("dwFillAttribute", w.DWORD),
        ("dwFlags", w.DWORD), ("wShowWindow", w.WORD), ("cbReserved2", w.WORD),
        ("lpReserved2", w.LPVOID), ("hStdInput", w.HANDLE), ("hStdOutput", w.HANDLE),
        ("hStdError", w.HANDLE)
    ]


class ExtendedStartup(StartupInfo):
    _fields_ = [("attributes", w.LPVOID)]


class Limits(c.Structure):
    # JOBOBJECT_EXTENDED_LIMIT_INFORMATION. Only LimitFlags is set.
    _fields_ = [
        ("time", c.c_int64 * 2), ("flags", w.DWORD),
        ("working_set", c.c_size_t * 2), ("processes", w.DWORD),
        ("affinity", c.c_size_t), ("priority", w.DWORD), ("scheduling", w.DWORD),
        ("io_counters", c.c_uint64 * 6), ("memory", c.c_size_t * 4)
    ]


class ProcessInfo(c.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]


def api(library, name, result, *args):
    f = getattr(library, name)
    f.restype, f.argtypes = result, args
    return f


create_desktop = api(user, "CreateDesktopW", w.HANDLE, w.LPCWSTR, w.LPCWSTR, w.LPVOID,
                     w.DWORD, w.DWORD, w.LPVOID)
close_desktop = api(user, "CloseDesktop", w.BOOL, w.HANDLE)
start = api(kernel, "CreateProcessW", w.BOOL, w.LPCWSTR, w.LPWSTR, w.LPVOID, w.LPVOID,
            w.BOOL, w.DWORD, w.LPVOID, w.LPCWSTR, c.POINTER(StartupInfo), c.POINTER(ProcessInfo))
wait = api(kernel, "WaitForSingleObject", w.DWORD, w.HANDLE, w.DWORD)
exit_code = api(kernel, "GetExitCodeProcess", w.BOOL, w.HANDLE, c.POINTER(w.DWORD))
close = api(kernel, "CloseHandle", w.BOOL, w.HANDLE)
foreground = api(user, "GetForegroundWindow", w.HWND)
owner = api(user, "GetWindowThreadProcessId", w.DWORD, w.HWND, c.POINTER(w.DWORD))


station = api(user, "GetProcessWindowStation", w.HANDLE)
desktop_callback = c.WINFUNCTYPE(w.BOOL, w.LPWSTR, w.LPARAM)
enumerate_desktops = api(user, "EnumDesktopsW", w.BOOL, w.HANDLE, desktop_callback, w.LPARAM)
create_job = api(kernel, "CreateJobObjectW", w.HANDLE, w.LPVOID, w.LPCWSTR)
set_job = api(kernel, "SetInformationJobObject", w.BOOL, w.HANDLE, w.DWORD, w.LPVOID, w.DWORD)
make_list = api(kernel, "InitializeProcThreadAttributeList", w.BOOL, w.LPVOID, w.DWORD,
                w.DWORD, c.POINTER(c.c_size_t))
set_attr = api(kernel, "UpdateProcThreadAttribute", w.BOOL, w.LPVOID, w.DWORD, c.c_size_t,
               w.LPVOID, c.c_size_t, w.LPVOID, w.LPVOID)
free_list = api(kernel, "DeleteProcThreadAttributeList", None, w.LPVOID)
PREFIX = "WorldRaceTest_"


def count_tests(target=None):
    total = 0

    @desktop_callback
    def check(name, _unused):
        nonlocal total
        if name.startswith(PREFIX) and (target is None or target == name):
            total += 1
        return True

    if not enumerate_desktops(station(), check, 0):
        raise c.WinError(c.get_last_error())
    return total


@contextmanager
def test_desktop():
    name = PREFIX + uuid.uuid4().hex
    # DESKTOP_CREATEWINDOW | DESKTOP_READOBJECTS. No desktop switching.
    desktop = create_desktop(name, None, None, 0, 0x0002 | 0x0001, None)
    if not desktop:
        raise c.WinError(c.get_last_error())
    try:
        if count_tests(name) != 1:
            raise RuntimeError("Cannot verify test desktop")
        yield name
    finally:
        if not close_desktop(desktop):
            raise c.WinError(c.get_last_error())
        deadline = time.monotonic() + 5
        while count_tests(name):
            if time.monotonic() >= deadline:
                raise RuntimeError("Test desktop not released")
            time.sleep(.05)
        print("Verified removal of test desktop", flush=True)


@contextmanager
def test_job():
    # Bind this one renderer to a temporary job at process creation. If
    # the test runner is interrupted, the OS releases its renderer too.
    job = create_job(None, None)
    if not job:
        raise c.WinError(c.get_last_error())
    try:
        limits = Limits()
        limits.flags = 0x2000  # JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
        if not set_job(job, 9, c.byref(limits), c.sizeof(limits)):
            raise c.WinError(c.get_last_error())
        size = c.c_size_t()
        make_list(None, 1, 0, c.byref(size))
        attributes = c.create_string_buffer(size.value)
        if not make_list(attributes, 1, 0, c.byref(size)):
            raise c.WinError(c.get_last_error())
        try:
            handles = (w.HANDLE * 1)(job)
            if not set_attr(attributes, 0, 0x2000D, handles, c.sizeof(handles), None, None):
                raise c.WinError(c.get_last_error())  # PROC_THREAD_ATTRIBUTE_JOB_LIST
            yield c.addressof(attributes)
        finally:
            free_list(attributes)
    finally:
        close(job)


class ShutdownGuard:
    """Guard the private job after a fatal script error or a stalled shutdown.

    Only trust a fresh local test log. Long races, captures and shader exports
    have no time limit here. Dropping this runner's job closes its children.
    """
    GRACE = 90.
    SIGNAL = b"Retired views at "
    ERRORS = (b"SCRIPT ERROR:", b"SHADER ERROR:")
    ERROR_GRACE = 12.

    def __init__(self, path):
        self.path = path
        self.started = time.time_ns()
        self.next_probe = 0.
        self.deadline = None
        self.failure = False

    def expired(self, now):
        if self.deadline is not None:
            return now >= self.deadline
        if not self.path or now < self.next_probe:
            return False
        self.next_probe = now + 2.
        try:
            info = self.path.stat()
            if info.st_mtime_ns < self.started:
                return False
            with self.path.open("rb") as stream:
                stream.seek(max(0, info.st_size - 4096))
                for line in stream.read().splitlines():
                    # A failed coroutine can leave the scene tree processing
                    # forever. Test runners already reject both diagnostics.
                    if line.startswith(self.ERRORS):
                        self.failure = True
                        self.deadline = now + self.ERROR_GRACE
                        break
                    if line.startswith(self.SIGNAL) and line[len(self.SIGNAL):].isdigit():
                        self.deadline = now + self.GRACE
                        break
        except OSError:
            pass  # The log may not exist yet or still be opened exclusively.
        return False


def render(args):
    if args == ["--check"]:
        remaining = count_tests()
        print(f"WorldRace test desktops remaining: {remaining}")
        return int(remaining > 0)
    root = Path(__file__).resolve().parents[1]
    if args[:1] == ["--package"]:
        exe = Path(args[1]).resolve(strict=True)
        args = args[2:]
        if exe.name.lower() != "worldrace.exe" or not exe.is_relative_to(root / "Build"):
            raise SystemExit("Expected a WorldRace test package inside Build")
        cwd = exe.parent
    else:
        editor = os.getenv("WORLD_RACE_GODOT_EDITOR") or shutil.which("godot.exe")
        exe = Path(editor or "godot.exe").resolve(strict=True)
        cwd = Path.cwd()
    if "--" not in args or not set(args[args.index("--")+1:]) & {"--test", "--benchmark"}:
        raise SystemExit("Use this runner only for --test or --benchmark")
    if "--wid" in args or "--fullscreen" in args or "-f" in args:
        raise SystemExit("Expected a windowed test")
    cmd = c.create_unicode_buffer(subprocess.list2cmdline(
        [str(exe), "--windowed", "--audio-driver", "Dummy"] + args))
    log = None
    engine = args[:args.index("--")]
    if "--log-file" in engine:
        path = (cwd / engine[engine.index("--log-file")+1]).resolve()
        if path.is_relative_to(root / "Build"):
            log = path
    with test_desktop() as name, test_job() as attributes:
        return run_test(exe, cmd, cwd, name, attributes, ShutdownGuard(log))


def run_test(exe, cmd, cwd, name, attributes, shutdown):
    info = ProcessInfo()
    try:
        boot = ExtendedStartup()
        boot.attributes = attributes
        boot.cb = c.sizeof(boot)
        boot.lpDesktop = name
        boot.dwFlags = subprocess.STARTF_USESHOWWINDOW
        boot.wShowWindow = subprocess.SW_HIDE
        if not start(str(exe), cmd, None, None, False, subprocess.CREATE_NO_WINDOW | 0x80000,  # EXTENDED_STARTUPINFO_PRESENT
                     None, str(cwd), c.byref(boot), c.byref(info)):
            raise c.WinError(c.get_last_error())
        print(f"Isolated graphics test PID {info.pid}", flush=True)
        checks, focused = 0, 0
        while True:
            # Compare only the test process ID. No window contents or titles.
            pid = w.DWORD()
            if owner(foreground(), c.byref(pid)):
                focused += pid.value == info.pid
                checks += 1
            state = wait(info.process, 20 if checks < 200 else 100)
            if state == 0:
                break
            if state != 258:
                raise c.WinError(c.get_last_error())
            if shutdown.expired(time.monotonic()):
                reason = "a script or shader error" if shutdown.failure else "shutdown"
                delay = shutdown.ERROR_GRACE if shutdown.failure else shutdown.GRACE
                print(f"Test {info.pid} did not exit within {delay:g}s of {reason}. "
                      "Closing its private job.", file=sys.stderr, flush=True)
                return 124
        status = w.DWORD()
        if not exit_code(info.process, c.byref(status)):
            raise c.WinError(c.get_last_error())
        print(f"Foreground samples occupied by the game: {focused}/{checks}. Exit {status.value}.", flush=True)
        return status.value or int(focused != 0)
    finally:
        if info.thread:
            close(info.thread)
        if info.process:
            close(info.process)


if __name__ == "__main__":
    sys.exit(render(sys.argv[1:]))
