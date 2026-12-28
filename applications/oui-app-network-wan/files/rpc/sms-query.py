#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""通过 AT+CMGL=4 读取模组短信原始响应（PDU 模式）"""

import fcntl
import os
import select
import sys
import termios
import time


def strip_ready(buf):
    norm = buf.replace(b'\r', b'\n')
    lines = [line.strip() for line in norm.split(b'\n') if line.strip()]
    if any(line == b'OK' for line in lines):
        return True
    if any(line == b'ERROR' for line in lines) or b'+CMS ERROR' in buf or b'+CME ERROR' in buf:
        return False
    return None


def open_tty(tty):
    fd = os.open(tty, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
    attrs = termios.tcgetattr(fd)
    attrs[0] &= ~(termios.IXON | termios.IXOFF | termios.ICRNL | termios.INLCR | termios.IGNCR | termios.BRKINT | termios.ISTRIP)
    attrs[1] &= ~termios.OPOST
    attrs[2] = (attrs[2] & ~termios.CSIZE) | termios.CS8 | termios.CREAD | termios.CLOCAL
    attrs[3] &= ~(termios.ICANON | termios.ECHO | termios.ECHOE | termios.ECHOK | termios.ISIG | termios.IEXTEN)
    attrs[6][termios.VMIN] = 0
    attrs[6][termios.VTIME] = 0
    speed = getattr(termios, 'B115200', None)
    if speed is not None:
        attrs[4] = speed
        attrs[5] = speed
    termios.tcsetattr(fd, termios.TCSANOW, attrs)
    return fd


def read_for(fd, timeout):
    end = time.time() + timeout
    out = b''
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.1)
        if r:
            try:
                chunk = os.read(fd, 4096)
            except BlockingIOError:
                chunk = b''
            if chunk:
                out += chunk
    return out


def send_command(fd, cmd, timeout):
    os.write(fd, cmd.encode('ascii') + b'\r')
    end = time.time() + timeout
    buf = b''
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.1)
        if r:
            try:
                chunk = os.read(fd, 4096)
            except BlockingIOError:
                chunk = b''
            if chunk:
                buf += chunk
                ready = strip_ready(buf)
                if ready is not None:
                    time.sleep(0.05)
                    try:
                        extra = os.read(fd, 4096)
                        if extra:
                            buf += extra
                    except BlockingIOError:
                        pass
                    return buf, ready
    return buf, None


def recover(fd):
    try:
        os.write(fd, b'\x1b')
        time.sleep(0.35)
        read_for(fd, 0.2)
        os.write(fd, b'\r')
        time.sleep(0.25)
        read_for(fd, 0.2)
    except OSError:
        pass


def main():
    if len(sys.argv) < 3:
        return 1
    ifname, tty = sys.argv[1], sys.argv[2]
    if not ifname or not os.path.exists(tty):
        return 1

    outdir = '/tmp/oui-sms'
    os.makedirs(outdir, exist_ok=True)
    raw_tmp = os.path.join(outdir, ifname + '.raw.tmp')
    raw_path = os.path.join(outdir, ifname + '.raw')
    ts_path = os.path.join(outdir, ifname + '.ts')
    try:
        os.remove(raw_tmp)
    except OSError:
        pass

    lock_path = '/tmp/oui-at-%s.lock' % os.path.basename(tty)
    lock_fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o666)
    fcntl.flock(lock_fd, fcntl.LOCK_EX)

    fd = None
    ok = False
    payload = b''
    try:
        fd = open_tty(tty)
        termios.tcflush(fd, termios.TCIOFLUSH)
        ready = False
        for _ in range(3):
            recover(fd)
            termios.tcflush(fd, termios.TCIOFLUSH)
            buf, state = send_command(fd, 'AT', 1.5)
            if state:
                ready = True
                break
        if ready:
            buf, state = send_command(fd, 'AT+CMGF=0', 1.5)
            if not state:
                recover(fd)
                buf, state = send_command(fd, 'AT+CMGF=0', 1.5)
            if state:
                termios.tcflush(fd, termios.TCIFLUSH)
                buf, state = send_command(fd, 'AT+CMGL=4', 6.0)
                if state:
                    payload = buf
                    ok = True
    except OSError:
        ok = False
    finally:
        if fd is not None:
            try:
                os.close(fd)
            except OSError:
                pass
        try:
            fcntl.flock(lock_fd, fcntl.LOCK_UN)
            os.close(lock_fd)
        except OSError:
            pass

    if ok:
        try:
            with open(raw_tmp, 'wb') as f:
                f.write(payload)
            os.replace(raw_tmp, raw_path)
            with open(ts_path, 'w', encoding='utf-8') as f:
                f.write(str(int(time.time())))
            return 0
        except OSError:
            try:
                os.remove(raw_tmp)
            except OSError:
                pass
    return 1


if __name__ == '__main__':
    sys.exit(main())
