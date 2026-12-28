#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""同步模组短信到 /opt/sim/<ifname>，并清空 SIM 卡内已归档短信"""

import hashlib
import json
import os
import subprocess
import sys
import time
from datetime import datetime

MAX_MESSAGES = 50
MAX_HISTORY_FILES = 10
RAW_DIR = '/tmp/oui-sms'
STORE_ROOT = '/opt/sim'
QUERY_SCRIPT = '/usr/share/oui/rpc/sms-query.py'
LOG_FILE = '/var/log/sim-sms.log'

GSM7 = {
    0x00: '@', 0x01: '£', 0x02: '$', 0x03: '¥', 0x04: 'è', 0x05: 'é', 0x06: 'ù', 0x07: 'ì',
    0x08: 'ò', 0x09: 'Ç', 0x0A: '\n', 0x0B: 'Ø', 0x0C: 'ø', 0x0D: '\r', 0x0E: 'Å', 0x0F: 'å',
    0x10: 'Δ', 0x11: '_', 0x12: 'Φ', 0x13: 'Γ', 0x14: 'Λ', 0x15: 'Ω', 0x16: 'Π', 0x17: 'Ψ',
    0x18: 'Σ', 0x19: 'Θ', 0x1A: 'Ξ', 0x1B: '\x1b', 0x1C: 'Æ', 0x1D: 'æ', 0x1E: 'ß', 0x1F: 'É',
    0x20: ' ', 0x21: '!', 0x22: '"', 0x23: '#', 0x24: '¤', 0x25: '%', 0x26: '&', 0x27: "'",
    0x28: '(', 0x29: ')', 0x2A: '*', 0x2B: '+', 0x2C: ',', 0x2D: '-', 0x2E: '.', 0x2F: '/',
    0x3A: ':', 0x3B: ';', 0x3C: '<', 0x3D: '=', 0x3E: '>', 0x3F: '?', 0x40: '¡',
    0x5B: 'Ä', 0x5C: 'Ö', 0x5D: 'Ñ', 0x5E: 'Ü', 0x5F: '§', 0x60: '¿',
    0x7B: 'ä', 0x7C: 'ö', 0x7D: 'ñ', 0x7E: 'ü', 0x7F: 'à',
}
for _c in list(range(0x30, 0x3A)) + list(range(0x41, 0x5B)) + list(range(0x61, 0x7B)):
    GSM7[_c] = chr(_c)
GSM7_EXT = {
    0x0A: '\f', 0x14: '^', 0x28: '{', 0x29: '}', 0x2F: '\\',
    0x3C: '[', 0x3D: '~', 0x3E: ']', 0x40: '|', 0x65: '€',
}


def log(msg):
    try:
        with open(LOG_FILE, 'a', encoding='utf-8') as f:
            f.write('%s %s\n' % (datetime.now().strftime('%Y-%m-%d %H:%M:%S'), msg))
    except OSError:
        pass


def decode_gsm7(data, start_bit, count):
    out = []
    esc = False
    for i in range(count):
        v = 0
        bit_pos = start_bit + i * 7
        for b in range(7):
            p = bit_pos + b
            idx = p // 8
            byte = data[idx] if idx < len(data) else 0
            if (byte >> (p % 8)) & 1:
                v |= 1 << b
        if esc:
            ch = GSM7_EXT.get(v, GSM7.get(v, '?'))
            esc = False
        elif v == 0x1B:
            esc = True
            ch = None
        else:
            ch = GSM7.get(v, '?')
        if ch is not None:
            out.append(ch)
    return ''.join(out)


def decode_address(data, pos, addr_len, toa):
    ton = (toa >> 4) & 0x07
    nbytes = (addr_len + 1) // 2
    if ton == 5:
        count = (addr_len * 4) // 7
        return decode_gsm7(data[pos:pos + nbytes], 1, count), pos + nbytes
    chars = []
    for i in range(nbytes):
        b = data[pos + i] if pos + i < len(data) else 0
        lo = b & 0x0F
        hi = (b >> 4) & 0x0F
        for nib in (lo, hi):
            if len(chars) < addr_len:
                if nib <= 9:
                    chars.append(str(nib))
                elif nib != 15:
                    chars.append('0123456789ABCDEF'[nib].lower())
    num = ''.join(chars)
    if ton == 1:
        num = '+' + num
    return num, pos + nbytes


def swap_bcd(b):
    return (b % 16) * 10 + (b // 16)


def decode_scts(data, pos):
    y, mo, d = swap_bcd(data[pos]), swap_bcd(data[pos + 1]), swap_bcd(data[pos + 2])
    h, mi, s = swap_bcd(data[pos + 3]), swap_bcd(data[pos + 4]), swap_bcd(data[pos + 5])
    return '20%02d-%02d-%02d %02d:%02d:%02d' % (y, mo, d, h, mi, s)


def dcs_alphabet(dcs):
    if (dcs & 0xC0) == 0:
        a = (dcs >> 2) & 0x03
        if a == 2:
            return 'ucs2'
        if a == 1:
            return '8bit'
        return 'gsm7'
    if (dcs & 0x0C) == 0x08:
        return 'ucs2'
    if (dcs & 0x0C) == 0x04:
        return '8bit'
    return 'gsm7'


def decode_udh(data, pos):
    udhl = data[pos] if pos < len(data) else 0
    info = {'length': udhl + 1}
    i = pos + 1
    stop = pos + udhl
    while i + 1 <= stop and i + 1 < len(data):
        iei, iel = data[i], data[i + 1]
        i += 2
        if iel == 0 or i + iel - 1 > stop:
            break
        if iei == 0x00 and iel == 3 and i + 2 < len(data):
            info['concat_ref'] = data[i]
            info['concat_total'] = data[i + 1]
            info['concat_seq'] = data[i + 2]
        elif iei == 0x08 and iel == 4 and i + 3 < len(data):
            info['concat_ref'] = data[i] * 256 + data[i + 1]
            info['concat_total'] = data[i + 2]
            info['concat_seq'] = data[i + 3]
        i += iel
    return info


def decode_pdu(hexstr):
    try:
        data = bytes.fromhex(hexstr)
    except ValueError:
        return None
    if len(data) < 3:
        return None
    pos = 1 + data[0]
    if pos >= len(data):
        return None
    fo = data[pos]
    pos += 1
    mti = fo & 0x03
    res = {}
    if mti == 0:
        oa_len, toa = data[pos], data[pos + 1]
        pos += 2
        res['sender'], pos = decode_address(data, pos, oa_len, toa)
        pos += 1  # PID
        dcs = data[pos]
        pos += 1
        res['time'] = decode_scts(data, pos)
        pos += 7
        udl = data[pos]
        pos += 1
    elif mti == 1:
        pos += 1  # MR
        da_len, toa = data[pos], data[pos + 1]
        pos += 2
        res['sender'], pos = decode_address(data, pos, da_len, toa)
        pos += 1
        dcs = data[pos]
        pos += 1
        res['time'] = ''
        vpf = (fo >> 3) & 0x03
        pos += 1 if vpf in (0, 2) else (7 if vpf == 1 else 0)
        udl = data[pos]
        pos += 1
    else:
        return None
    res['dcs'] = dcs
    if not udl:
        res['content'] = ''
        return res
    udhi = bool(fo & 0x40)
    alpha = dcs_alphabet(dcs)
    ud_start = pos
    if alpha == 'gsm7':
        bits_start = 0
        udh_septets = 0
        if udhi:
            udh = decode_udh(data, ud_start)
            res.update({k: udh.get(k) for k in ('concat_ref', 'concat_total', 'concat_seq') if k in udh})
            udh_septets = (udh['length'] * 8 + 6) // 7
            bits_start = udh['length'] * 8
            rem = bits_start % 7
            if rem:
                bits_start += 7 - rem
        count = max(0, udl - udh_septets)
        res['content'] = decode_gsm7(data, (ud_start - 1) * 8 + bits_start, count) if count else ''
    elif alpha == 'ucs2':
        ud_bytes = udl
        start = ud_start
        if udhi:
            udh = decode_udh(data, ud_start)
            res.update({k: udh.get(k) for k in ('concat_ref', 'concat_total', 'concat_seq') if k in udh})
            start = ud_start + udh['length']
            ud_bytes = udl - udh['length']
        endp = min(len(data), start + max(0, ud_bytes))
        raw_ud = data[start:endp]
        if len(raw_ud) % 2:
            raw_ud = raw_ud[:-1]
        res['content'] = raw_ud.decode('utf-16-be', errors='replace').replace('\x00', '')
    else:
        ud_bytes = udl
        start = ud_start
        if udhi:
            udh = decode_udh(data, ud_start)
            res.update({k: udh.get(k) for k in ('concat_ref', 'concat_total', 'concat_seq') if k in udh})
            start = ud_start + udh['length']
            ud_bytes = udl - udh['length']
        res['content'] = data[start:start + max(0, ud_bytes)].hex().upper()
    return res


def parse_raw(raw):
    entries = []
    pending = None
    for line in raw.splitlines():
        trimmed = line.strip()
        if not trimmed:
            continue
        if trimmed.startswith('+CMGL:'):
            parts = trimmed[6:].split(',')
            try:
                pending = {'index': int(parts[0].strip()), 'stat': int(parts[1].strip())}
            except (ValueError, IndexError):
                pending = None
        elif pending and len(trimmed) > 10 and all(c in '0123456789abcdefABCDEF' for c in trimmed):
            decoded = decode_pdu(trimmed)
            if decoded and decoded.get('content') is not None:
                decoded['index'] = pending['index']
                decoded['read'] = pending['stat'] != 0
                entries.append(decoded)
            pending = None
    return entries


def build_messages(entries):
    messages = []
    groups = {}
    order = []
    for entry in entries:
        key = None
        if entry.get('concat_ref') is not None and entry.get('concat_total', 0) > 1 and entry.get('concat_seq') and entry.get('time'):
            key = '%s|%s|%s|%s' % (entry.get('sender', ''), entry['concat_ref'], entry['concat_total'], entry['time'])
        if key:
            group = groups.get(key)
            if group is None:
                group = {
                    'sender': entry.get('sender', ''),
                    'time': entry.get('time', ''),
                    'read': True,
                    'index': entry.get('index', 0),
                    'parts': [],
                    'concat_total': entry['concat_total'],
                }
                groups[key] = group
                order.append(group)
            group['parts'].append(entry)
            if not entry.get('read', True):
                group['read'] = False
            group['index'] = min(group['index'], entry.get('index', 0))
        else:
            messages.append({
                'sender': entry.get('sender', ''),
                'time': entry.get('time', ''),
                'content': entry.get('content', ''),
                'read': bool(entry.get('read', True)),
                'index': entry.get('index', 0),
            })
    for group in order:
        parts = sorted(group['parts'], key=lambda p: p.get('concat_seq', 0))
        content = ''.join(p.get('content', '') for p in parts if p.get('content'))
        messages.append({
            'sender': group['sender'],
            'time': group['time'],
            'content': content,
            'read': group['read'],
            'index': group['index'],
            'parts': len(parts),
            'concat_total': group['concat_total'],
        })
    messages.sort(key=lambda m: (m.get('time') or '', m.get('index', 0)), reverse=True)
    return messages


def fingerprint(msg):
    return '%s\x00%s\x00%s' % (msg.get('sender', ''), msg.get('time', ''), msg.get('content', ''))


def load_store(path):
    try:
        with open(path, 'r', encoding='utf-8') as f:
            data = json.load(f)
        if isinstance(data, dict) and isinstance(data.get('messages'), list):
            return data
    except (OSError, ValueError):
        pass
    return {'messages': []}


def save_store(path, data):
    tmp = path + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, separators=(',', ':'))
    os.replace(tmp, path)


def merge_messages(existing, incoming):
    by_fp = {}
    merged = []
    for msg in existing:
        fp = fingerprint(msg)
        if fp in by_fp:
            continue
        by_fp[fp] = msg
        merged.append(msg)
    for msg in incoming:
        fp = fingerprint(msg)
        if fp in by_fp:
            continue
        item = dict(msg)
        if not item.get('id'):
            item['id'] = hashlib.sha1(fp.encode('utf-8')).hexdigest()[:16]
        by_fp[fp] = item
        merged.append(item)
    merged.sort(key=lambda m: (m.get('time') or '', m.get('index', 0)), reverse=True)
    if len(merged) > MAX_MESSAGES:
        merged = merged[:MAX_MESSAGES]
    return merged


def read_current_iccid(ifname):
    path = os.path.join('/tmp/tracker-sim', ifname, 'iccid')
    try:
        with open(path, 'r', encoding='utf-8') as f:
            raw = f.read().strip()
    except OSError:
        return ''
    return ''.join(ch for ch in raw if ch.isalnum())


def sms_history_path(ifname, iccid):
    hist_dir = os.path.join(STORE_ROOT, ifname, 'history')
    os.makedirs(hist_dir, exist_ok=True)
    return hist_dir, os.path.join(hist_dir, 'sms-%s.json' % iccid)


def prune_history(hist_dir):
    try:
        files = [
            os.path.join(hist_dir, name)
            for name in os.listdir(hist_dir)
            if name.startswith('sms-') and name.endswith('.json')
        ]
        files.sort(key=lambda p: os.path.getmtime(p), reverse=True)
        for path in files[MAX_HISTORY_FILES:]:
            try:
                os.remove(path)
            except OSError:
                pass
    except OSError:
        pass


def rotate_store_for_sim(ifname, store_path, store, old_iccid, new_iccid):
    """SIM 卡变化时备份旧卡归档，并恢复或新建新卡归档"""
    old_messages = store.get('messages', [])
    if old_messages:
        hist_dir, old_path = sms_history_path(ifname, old_iccid)
        try:
            hist_store = load_store(old_path)
            hist_store['messages'] = merge_messages(hist_store.get('messages', []), old_messages)
            hist_store['sim_iccid'] = old_iccid
            hist_store['updated_at'] = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
            save_store(old_path, hist_store)
            prune_history(hist_dir)
        except OSError as e:
            log('%s save sim history failed: %s' % (ifname, e))

    _, new_path = sms_history_path(ifname, new_iccid)
    if os.path.exists(new_path):
        restored = load_store(new_path)
        messages = restored.get('messages', [])
    else:
        messages = []
    new_store = {
        'messages': messages,
        'sim_iccid': new_iccid,
        'updated_at': datetime.now().strftime('%Y-%m-%d %H:%M:%S'),
    }
    try:
        save_store(store_path, new_store)
        log('%s sim changed %s -> %s, rotated sms store (old=%d new=%d)' % (
            ifname, old_iccid, new_iccid, len(old_messages), len(messages)))
    except OSError as e:
        log('%s save rotated store failed: %s' % (ifname, e))
    return new_store


def main():
    if len(sys.argv) < 3:
        return 1
    ifname, tty = sys.argv[1], sys.argv[2]
    if not ifname or not tty.startswith('/dev/tty'):
        return 1

    raw_dir = RAW_DIR
    raw_path = os.path.join(raw_dir, ifname + '.raw')
    ts_path = os.path.join(raw_dir, ifname + '.ts')
    store_dir = os.path.join(STORE_ROOT, ifname)
    store_path = os.path.join(store_dir, 'sms.json')
    sync_ts_path = os.path.join(store_dir, 'sync.ts')
    os.makedirs(store_dir, exist_ok=True)
    os.makedirs(raw_dir, exist_ok=True)

    # 读取当前 ICCID: 更换 SIM 卡时先备份旧卡归档, 并切换到新卡归档(如存在历史则恢复)
    store = load_store(store_path)
    current_iccid = read_current_iccid(ifname)
    store_iccid = ''.join(ch for ch in str(store.get('sim_iccid') or '') if ch.isalnum())
    if current_iccid and not store_iccid:
        # 旧版本归档没有记录 ICCID, 迁移时归属当前 SIM 卡, 不丢失已有短信
        store['sim_iccid'] = current_iccid
        try:
            save_store(store_path, store)
        except OSError as e:
            log('%s save store sim_iccid failed: %s' % (ifname, e))
    elif current_iccid and store_iccid != current_iccid:
        store = rotate_store_for_sim(ifname, store_path, store, store_iccid, current_iccid)

    try:
        os.remove(raw_path)
    except OSError:
        pass

    try:
        subprocess.run(['python3', QUERY_SCRIPT, ifname, tty], timeout=15, check=False)
    except (OSError, subprocess.SubprocessError) as e:
        log('%s sms query failed: %s' % (ifname, e))
        return 1

    if not os.path.exists(raw_path):
        log('%s sms query no result' % ifname)
        return 1
    try:
        with open(raw_path, 'r', encoding='utf-8', errors='replace') as f:
            raw = f.read()
    except OSError:
        return 1
    if 'OK' not in raw:
        log('%s sms query incomplete' % ifname)
        return 1

    entries = parse_raw(raw)
    new_messages = build_messages(entries)
    existing_before = store.get('messages', [])
    existing = merge_messages(existing_before, new_messages)
    changed = [fingerprint(m) for m in existing_before] != [fingerprint(m) for m in existing]

    if changed or not os.path.exists(store_path) or (current_iccid and store.get('sim_iccid') != current_iccid):
        store['messages'] = existing
        if current_iccid:
            store['sim_iccid'] = current_iccid
        store['updated_at'] = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        try:
            save_store(store_path, store)
        except OSError as e:
            log('%s save store failed: %s' % (ifname, e))
            return 1

    # 归档成功后清除 SIM 卡内已保存短信
    if entries:
        lock = '/tmp/oui-at-%s.lock' % os.path.basename(tty)
        try:
            r = subprocess.run(
                ['flock', '-x', lock, 'sms_tool', '-d', tty, 'at', 'AT+CMGD=0,4'],
                capture_output=True, text=True, timeout=15, check=False,
            )
            out = (r.stdout or '') + (r.stderr or '')
            if 'ERROR' in out.upper():
                log('%s clear sim sms failed: %s' % (ifname, out.strip().replace('\n', ' ')))
            else:
                log('%s synced %d new / %d total, cleared sim sms' % (ifname, len(new_messages), len(existing)))
        except (OSError, subprocess.SubprocessError) as e:
            log('%s clear sim sms error: %s' % (ifname, e))

    try:
        with open(sync_ts_path, 'w', encoding='utf-8') as f:
            f.write(str(int(time.time())))
    except OSError:
        pass
    return 0


if __name__ == '__main__':
    sys.exit(main())
