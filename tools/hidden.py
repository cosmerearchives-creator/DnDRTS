"""Runs a program on a Windows desktop of its own that is never shown, so tests that need a real window
stay out of sight, take no focus and cannot be disturbed by the mouse. The game also gets an empty save folder,
so no test ever touches the units and factions you made yourself:
python tools/hidden.py <seconds allowed> <program> [arguments]"""
import ctypes, os, shutil, subprocess, sys, tempfile
from ctypes import wintypes as w

k = ctypes.WinDLL("kernel32", use_last_error=True)
u = ctypes.WinDLL("user32", use_last_error=True)


class Startup(ctypes.Structure):
    _fields_ = [("cb", w.DWORD), ("r1", w.LPWSTR), ("desktop", w.LPWSTR), ("title", w.LPWSTR)] + \
        [(n, w.DWORD) for n in ("x", "y", "cx", "cy", "chx", "chy", "fill", "flags")] + \
        [("show", w.WORD), ("n2", w.WORD), ("r2", ctypes.c_void_p), ("stdin", w.HANDLE), ("stdout", w.HANDLE), ("stderr", w.HANDLE)]


class Process(ctypes.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]


class Limits(ctypes.Structure):  # JOBOBJECT_EXTENDED_LIMIT_INFORMATION
    _fields_ = [("t1", ctypes.c_int64), ("t2", ctypes.c_int64), ("flags", w.DWORD), ("a", ctypes.c_size_t), ("b", ctypes.c_size_t),
        ("c", w.DWORD), ("d", ctypes.c_size_t), ("e", w.DWORD), ("f", w.DWORD), ("io", ctypes.c_uint64 * 6), ("m", ctypes.c_size_t * 4)]


def check(ok):
    if not ok:
        raise ctypes.WinError(ctypes.get_last_error())
    return ok


u.CreateDesktopW.restype = w.HANDLE
u.CreateDesktopW.argtypes = [w.LPCWSTR, ctypes.c_void_p, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]
k.CreateJobObjectW.restype = k.GetStdHandle.restype = w.HANDLE
k.CreateJobObjectW.argtypes = [ctypes.c_void_p, w.LPCWSTR]
k.SetInformationJobObject.argtypes = [w.HANDLE, ctypes.c_int, ctypes.c_void_p, w.DWORD]
k.AssignProcessToJobObject.argtypes = [w.HANDLE, w.HANDLE]
k.SetHandleInformation.argtypes = [w.HANDLE, w.DWORD, w.DWORD]
k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
k.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
k.ResumeThread.argtypes = [w.HANDLE]
k.TerminateJobObject.argtypes = [w.HANDLE, w.UINT]
k.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, w.BOOL, w.DWORD, ctypes.c_void_p, w.LPCWSTR, ctypes.c_void_p, ctypes.c_void_p]

seconds, command = float(sys.argv[1]), sys.argv[2:]
saves = tempfile.mkdtemp(prefix="dndrts_saves_")
os.environ["APPDATA"] = saves
name = "dndrts_tests_%d" % os.getpid()
desktop = check(u.CreateDesktopW(name, None, None, 0, 0x10000000, None))
# Whatever it starts ends together with it.
job = check(k.CreateJobObjectW(None, None))
limits = Limits(flags=0x2000)
check(k.SetInformationJobObject(job, 9, ctypes.byref(limits), ctypes.sizeof(limits)))
start = Startup(desktop=name, flags=0x100)
start.cb = ctypes.sizeof(start)
for field, number in (("stdin", -10), ("stdout", -11), ("stderr", -12)):
    handle = k.GetStdHandle(w.DWORD(number & 0xFFFFFFFF))
    if handle:
        k.SetHandleInformation(handle, 1, 1)
    setattr(start, field, handle)
made = Process()
line = ctypes.create_unicode_buffer(subprocess.list2cmdline(command))
check(k.CreateProcessW(None, line, None, None, True, 0x4, None, None, ctypes.byref(start), ctypes.byref(made)))
check(k.AssignProcessToJobObject(job, made.process))
k.ResumeThread(made.thread)
if k.WaitForSingleObject(made.process, int(seconds * 1000)) != 0:
    k.TerminateJobObject(job, 124)
    print("hidden.py: stopped after %d seconds" % seconds, flush=True)
    shutil.rmtree(saves, ignore_errors=True)
    sys.exit(124)
code = w.DWORD()
k.GetExitCodeProcess(made.process, ctypes.byref(code))
shutil.rmtree(saves, ignore_errors=True)
sys.exit(code.value)
