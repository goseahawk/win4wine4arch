#!/usr/bin/env python3
"""Drive an interactive program through a pseudo-terminal, like a person typing.

    drive.py LOG SCRIPT -- COMMAND...

SCRIPT is a file of steps, one per line:
    expect REGEX        wait (up to the timeout) until the output so far matches REGEX
    send TEXT           type TEXT and Enter
    timeout SECONDS     the timeout for the next expects (default 120)
    wait                wait for the program to end; its exit status is ours
Everything the program prints goes to LOG (raw), as a terminal would show it.
"""
import os, pty, re, select, sys, time, signal

log_path, script_path = sys.argv[1], sys.argv[2]
cmd = sys.argv[sys.argv.index('--') + 1:]
steps = [l.rstrip('\n') for l in open(script_path) if l.strip() and not l.startswith('#')]

pid, fd = pty.fork()
if pid == 0:
    os.environ.setdefault('TERM', 'xterm-256color')
    os.execvp(cmd[0], cmd)

import fcntl, struct, termios
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack('HHHH', 40, 110, 0, 0))
out = b''
seen = 0          # where the next expect starts looking
log = open(log_path, 'ab', buffering=0)
timeout = 120.0
status = None


def pump(seconds):
    global out, status
    end = time.time() + seconds
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], min(0.5, max(0, end - time.time())))
        if fd in r:
            try:
                data = os.read(fd, 65536)
            except OSError:
                data = b''
            if not data:
                return False
            out += data
            log.write(data)
            return True
    return True


for step in steps:
    word, _, arg = step.partition(' ')
    if word == 'timeout':
        timeout = float(arg)
    elif word == 'expect':
        pattern = re.compile(arg.encode(), re.S)
        deadline = time.time() + timeout
        while True:
            m = pattern.search(out, seen)
            if m:
                seen = m.end()
                break
            if time.time() > deadline:
                sys.stderr.write(f'drive: timed out waiting for {arg!r}\n')
                os.kill(pid, signal.SIGTERM)
                sys.exit(3)
            if not pump(1):
                sys.stderr.write(f'drive: the program ended before {arg!r}\n')
                sys.exit(4)
    elif word == 'send':
        time.sleep(0.3)
        os.write(fd, arg.encode() + b'\r')
    elif word == 'ctrlc':
        time.sleep(0.3)   # as a person would: bash prints a prompt just before it starts reading
        os.write(fd, b'\x03')
    elif word == 'wait':
        while pump(timeout):
            pass
        _, st = os.waitpid(pid, 0)
        status = os.waitstatus_to_exitcode(st)
        sys.exit(status if status >= 0 else 128 - status)
    else:
        sys.exit(f'drive: unknown step {step!r}')
