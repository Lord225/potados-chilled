"""Linux filesystem and syscall restrictions for the compiler worker."""

import ctypes as c
import errno
import os
import platform
import resource
from pathlib import Path

READ_FILE = 1 << 2
READ_DIR = 1 << 3
EXECUTE = 1
WRITE_FILE = 1 << 1


class PathRule(c.Structure):
    _pack_ = 1
    _fields_ = [("access", c.c_uint64), ("fd", c.c_int32)]


def restrict_files(workspace, readable, executables):
    if platform.machine() not in ("x86_64", "aarch64"):
        raise RuntimeError("The compiler sandbox requires Linux x86_64 or aarch64.")
    libc = c.CDLL(None, use_errno=True)
    abi = libc.syscall(444, 0, 0, 1)
    if abi < 1:
        raise RuntimeError("The compiler sandbox requires Linux Landlock.")
    # ABI 1 controls file opens and creation. Later ABIs also control renames
    # across directories and explicit truncation.
    access = c.c_uint64((1 << (12 + min(abi, 3))) - 1)
    fd = libc.syscall(444, c.byref(access), c.sizeof(access), 0)
    if fd < 0:
        raise OSError(c.get_errno(), "Could not create compiler filesystem rules")

    def allow(path, rights):
        if not path.exists():
            return
        if not path.is_dir():
            rights &= READ_FILE | WRITE_FILE | EXECUTE
        target = os.open(path, os.O_PATH | os.O_CLOEXEC)
        try:
            rule = PathRule(rights, target)
            if libc.syscall(445, fd, 1, c.byref(rule), 0) < 0:
                raise OSError(c.get_errno(), "Could not add compiler filesystem rule")
        finally:
            os.close(target)

    try:
        allow(workspace, access.value & ~EXECUTE)
        for path in readable:
            allow(path, READ_FILE | READ_DIR)
        for path in executables:
            allow(path, EXECUTE | READ_FILE | READ_DIR)
        allow(Path("/dev/null"), READ_FILE | WRITE_FILE)
        if libc.prctl(38, 1, 0, 0, 0) < 0 or libc.syscall(446, fd, 0) < 0:
            raise OSError(c.get_errno(), "Could not enforce compiler filesystem rules")
    finally:
        os.close(fd)


def restrict_syscalls():
    seccomp = c.CDLL("libseccomp.so.2")
    seccomp.seccomp_init.argtypes = [c.c_uint32]
    seccomp.seccomp_init.restype = c.c_void_p
    seccomp.seccomp_syscall_resolve_name.argtypes = [c.c_char_p]
    seccomp.seccomp_rule_add.argtypes = [c.c_void_p, c.c_uint32, c.c_int, c.c_uint]
    seccomp.seccomp_load.argtypes = [c.c_void_p]
    seccomp.seccomp_release.argtypes = [c.c_void_p]
    context = seccomp.seccomp_init(0x7FFF0000)  # Allow other system calls.
    if not context:
        raise RuntimeError("Could not initialize compiler syscall filter.")
    try:
        deny = 0x00050000 | errno.EPERM
        for name in (
            b"socket",
            b"socketpair",
            b"io_uring_setup",
            b"ptrace",
            b"process_vm_readv",
            b"process_vm_writev",
            b"pidfd_getfd",
            b"pidfd_send_signal",
            b"kill",
            b"tkill",
            b"tgkill",
            b"rt_sigqueueinfo",
            b"rt_tgsigqueueinfo",
            b"truncate",
            b"mknod",
            b"mknodat",
            b"unshare",
            b"setns",
            b"setsid",
            b"setpgid",
        ):
            number = seccomp.seccomp_syscall_resolve_name(name)
            if number >= 0 and seccomp.seccomp_rule_add(context, deny, number, 0):
                raise RuntimeError("Could not add compiler syscall filter rule.")
        if seccomp.seccomp_load(context):
            raise RuntimeError("Could not enforce compiler syscall filter.")
    finally:
        seccomp.seccomp_release(context)


def isolate(workspace, readable, executables):
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    resource.setrlimit(resource.RLIMIT_CPU, (18, 19))
    resource.setrlimit(resource.RLIMIT_AS, (1024**3, 1024**3))
    resource.setrlimit(resource.RLIMIT_FSIZE, (8 * 1024**2, 8 * 1024**2))
    restrict_files(workspace, readable, executables)
    restrict_syscalls()
