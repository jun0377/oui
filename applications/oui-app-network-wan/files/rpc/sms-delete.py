#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""删除指定短信：同时清理本地当前 ICCID 归档、历史归档以及 SIM 卡内存储"""

import fcntl
import json
import os
import re
import subprocess
import sys
import time
from datetime import datetime

STORE_ROOT = '/opt/sim'
SYNC_SCRIPT = '/usr/share/oui/rpc/sms-sync.py'
LOG_FILE = '/var/log/sim-sms.log'


def log(msg):
    try:
        with open(LOG_FILE, 'a', encoding='utf-8') as f:
            f.write('%s %s\n' % (datetime.now().strftime('%Y-%m-%d %H:%M:%S'), msg))
    except OSError:
        pass


def load_store(path):
    try:
        with open(path, 'r', encoding='utf-8') as f:
            data = json.load(f)
        if isinstance(data, dict) and isinstance(data.get('messages'), list):
            return data
    except (OSError, ValueError):
        pass
    return None


def save_store(path, data):
    tmp = path + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, separators=(',', ':'))
    os.replace(tmp, path)


def read_current_iccid(ifname):
    path = os.path.join('/tmp/tracker-sim', ifname, 'iccid')
    try:
        with open(path, 'r', encoding='utf-8') as f:
            raw = f.read().strip()
    except OSError:
        return ''
    return ''.join(ch for ch in raw if ch.isalnum())


def delete_from_store(path, ids):
    store = load_store(path)
    if not store:
        return 0
    messages = store.get('messages', [])
    kept = [m for m in messages if str(m.get('id', '')) not in ids]
    removed = len(messages) - len(kept)
    if removed:
        store['messages'] = kept
        store['updated_at'] = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        save_store(path, store)
    return removed


def clear_sim_storage(tty):
    tty_base = os.path.basename(tty)
    lock_path = '/tmp/oui-at-%s.lock' % tty_base
    try:
        r = subprocess.run(
            ['flock', '-x', lock_path, 'sms_tool', '-d', tty, 'at', 'AT+CMGD=0,4'],
            capture_output=True, text=True, timeout=15, check=False,
        )
        out = ((r.stdout or '') + (r.stderr or '')).upper()
        if 'ERROR' in out:
            return False, out.strip().replace('\n', ' ')
        q = subprocess.run(
            ['flock', '-x', lock_path, 'sms_tool', '-d', tty, 'at', 'AT+CPMS?'],
            capture_output=True, text=True, timeout=15, check=False,
        )
        qout = (q.stdout or '') + (q.stderr or '')
        m = re.search(r'"SM"\s*,\s*(\d+)\s*,', qout)
        if m and int(m.group(1)) > 0:
            return False, 'SIM卡仍有 %s 条短信' % m.group(1)
        return True, ''
    except (OSError, subprocess.SubprocessError) as e:
        return False, str(e)


def main():
    if len(sys.argv) < 4:
        print('Unexpected arguments', file=sys.stderr)
        return 2
    ifname, tty, ids_arg = sys.argv[1], sys.argv[2], sys.argv[3]
    if not re.match(r'^[A-Za-z0-9_-]+$', ifname) or not tty.startswith('/dev/tty'):
        print('Invalid arguments', file=sys.stderr)
        return 2
    ids = {item for item in ids_arg.split(',') if item}
    if not ids or any(not re.match(r'^[0-9a-fA-F]{1,64}$', item) for item in ids):
        print('Invalid sms ids', file=sys.stderr)
        return 2

    lock_path = '/tmp/oui-sms-worker-%s.lock' % ifname
    lock_fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o666)
    fcntl.flock(lock_fd, fcntl.LOCK_EX)
    try:
        # 先同步一次 SIM 卡内短信到归档并清空 SIM 卡存储，避免未归档的新短信丢失
        sync_ok = True
        try:
            r = subprocess.run(['python3', SYNC_SCRIPT, ifname, tty], timeout=25, check=False)
            sync_ok = r.returncode == 0
        except (OSError, subprocess.SubprocessError) as e:
            sync_ok = False
            log('%s delete pre-sync failed: %s' % (ifname, e))

        store_dir = os.path.join(STORE_ROOT, ifname)
        store_path = os.path.join(store_dir, 'sms.json')
        current_iccid = read_current_iccid(ifname)
        store = load_store(store_path)
        if not current_iccid and store:
            current_iccid = ''.join(ch for ch in str(store.get('sim_iccid') or '') if ch.isalnum())

        removed = 0
        try:
            removed = delete_from_store(store_path, ids)
        except OSError as e:
            log('%s delete active store failed: %s' % (ifname, e))
            print('删除本地短信失败: %s' % e, file=sys.stderr)
            return 1

        if current_iccid:
            history_path = os.path.join(store_dir, 'history', 'sms-%s.json' % current_iccid)
            try:
                delete_from_store(history_path, ids)
            except OSError as e:
                log('%s delete history store failed: %s' % (ifname, e))

        sim_ok, sim_err = True, ''
        if tty and os.path.exists(tty):
            sim_ok, sim_err = clear_sim_storage(tty)
        else:
            sim_ok, sim_err = False, 'SIM卡串口不存在'
        if not sim_ok:
            log('%s delete clear sim sms failed: sync_ok=%s err=%s' % (ifname, sync_ok, sim_err))
            print('本地短信已删除，但清空SIM卡短信失败: %s' % sim_err, file=sys.stderr)
            return 1

        log('%s deleted %d sms (selected=%d, sync_ok=%s), sim storage cleared' % (
            ifname, removed, len(ids), sync_ok))
        print('OK')
        return 0
    finally:
        try:
            fcntl.flock(lock_fd, fcntl.LOCK_UN)
        except OSError:
            pass
        os.close(lock_fd)


if __name__ == '__main__':
    sys.exit(main())
