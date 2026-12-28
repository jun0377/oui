#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""通过 AT 指令发送短信(PDU 模式，UCS2 编码，支持中文/英文)"""

import fcntl
import os
import re
import select
import sys
import termios
import time


def open_locked_tty(tty):
    lock_path = '/tmp/oui-at-%s.lock' % os.path.basename(tty)
    lock_fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o666)
    fcntl.flock(lock_fd, fcntl.LOCK_EX)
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
    termios.tcflush(fd, termios.TCIOFLUSH)
    return lock_fd, fd


def read_some(fd, timeout):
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
    return buf


def wait_for(fd, timeout, stop_on_ready=True):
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
                if stop_on_ready:
                    upper = buf.upper()
                    if b'OK' in upper or b'ERROR' in upper or b'+CMS ERROR' in upper or b'+CME ERROR' in upper:
                        time.sleep(0.05)
                        try:
                            extra = os.read(fd, 4096)
                            if extra:
                                buf += extra
                        except BlockingIOError:
                            pass
                        return buf
    return buf


def command(fd, cmd, timeout=3.0):
    os.write(fd, (cmd + '\r').encode('ascii'))
    buf = wait_for(fd, timeout)
    upper = buf.upper()
    ok = b'OK' in upper
    err = b'ERROR' in upper or b'+CMS ERROR' in upper or b'+CME ERROR' in upper
    return buf, ok, err


def recover(fd):
    try:
        os.write(fd, b'\x1b')
        time.sleep(0.35)
        read_some(fd, 0.15)
        os.write(fd, b'\r')
        time.sleep(0.25)
        read_some(fd, 0.15)
        for _ in range(2):
            buf, ok, _ = command(fd, 'AT', 1.5)
            if ok:
                return True
            os.write(fd, b'\x1b')
            time.sleep(0.35)
            read_some(fd, 0.15)
            os.write(fd, b'\r')
            time.sleep(0.25)
            read_some(fd, 0.15)
    except OSError:
        pass
    return False


def encode_bcd_digits(digits):
    if len(digits) % 2:
        digits += 'F'
    out = []
    for i in range(0, len(digits), 2):
        out.append(digits[i + 1] + digits[i])
    return ''.join(out)


def build_pdu(smsc, number, content):
    smsc_digits = smsc.strip().lstrip('+')
    if not smsc_digits.isdigit() or not smsc_digits:
        raise ValueError('短信中心号码无效')
    smsc_hex = encode_bcd_digits(smsc_digits)
    smsc_field = '%02X%02X%s' % (len(smsc_hex) // 2 + 1, 0x91, smsc_hex)

    number = number.strip().replace(' ', '').replace('-', '')
    if not number:
        raise ValueError('接收号码为空')
    if number.startswith('+'):
        digits = number[1:]
        toa = 0x91
    elif number.startswith('86'):
        digits = number
        toa = 0x91
    else:
        digits = '86' + number
        toa = 0x91
    if not digits.isdigit() or len(digits) > 20:
        raise ValueError('接收号码格式不正确')

    da_hex = encode_bcd_digits(digits)
    da_field = '%02X%02X%s' % (len(digits), toa, da_hex)

    ud = content.encode('utf-16-be')
    if len(ud) > 140:
        raise ValueError('短信内容过长（最多70字）')

    # SMS-SUBMIT: FO=11(相对有效期) MR=00 DA PID=00 DCS=08(UCS2) VP=A7 UDL UD
    tpdu = '1100' + da_field + '00' + '08' + 'A7' + '%02X' % len(ud) + ud.hex().upper()
    return len(tpdu) // 2, smsc_field + tpdu


def send_sms(tty, number, content):
    lock_fd, fd = open_locked_tty(tty)
    try:
        if not recover(fd):
            return False, '模组无响应'

        command(fd, 'ATE0', 1.0)
        buf, ok, err = command(fd, 'AT+CMGF=0', 1.5)
        if not ok:
            recover(fd)
            buf, ok, err = command(fd, 'AT+CMGF=0', 1.5)
        if not ok:
            return False, '设置短信PDU模式失败'

        buf, ok, err = command(fd, 'AT+CSCA?', 1.5)
        match = re.search(rb'\+CSCA:\s*"([^"]+)"', buf)
        if not ok or not match:
            return False, '读取短信中心号码失败'
        smsc = match.group(1).decode('ascii', errors='ignore')

        try:
            tpdu_len, pdu = build_pdu(smsc, number, content)
        except ValueError as exc:
            return False, str(exc)

        # MT5700(当前固件) PCUI 口在 PDU 模式下需用字面 "\\r"(反斜杠+r) 分隔
        # AT+CMGS=<len> 与 PDU，并在同一次写入中发送，普通 CR 会只回显命令而不进入输入态。
        payload = ('AT+CMGS=%d\\r%s' % (tpdu_len, pdu)).encode('ascii') + b'\x1a'
        os.write(fd, payload)
        buf = wait_for(fd, 15.0, stop_on_ready=True)
        upper = buf.upper()
        if b'+CMS ERROR' in upper or b'+CME ERROR' in upper or b'\nERROR' in upper or upper.startswith(b'ERROR'):
            recover(fd)
            text = buf.decode('utf-8', errors='replace').strip()
            return False, text or '短信发送失败'
        if b'+CMGS' in upper and b'OK' in upper:
            return True, buf.decode('utf-8', errors='replace').strip()

        recover(fd)
        return False, '短信发送超时'
    finally:
        try:
            os.close(fd)
        except OSError:
            pass
        try:
            fcntl.flock(lock_fd, fcntl.LOCK_UN)
            os.close(lock_fd)
        except OSError:
            pass


def main():
    if len(sys.argv) < 4:
        print('Unexpected arguments', file=sys.stderr)
        return 2
    tty, number, content = sys.argv[1], sys.argv[2], sys.argv[3]
    if not tty.startswith('/dev/tty') or not number or not content:
        print('Invalid arguments', file=sys.stderr)
        return 2
    ok, msg = send_sms(tty, number, content)
    if ok:
        print('OK')
        return 0
    print(msg or 'Send failed', file=sys.stderr)
    return 1


if __name__ == '__main__':
    sys.exit(main())
