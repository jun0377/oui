#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""记录 SIM 卡信号历史(RSRP/RSRQ/SINR), 最多保留 12 小时"""

import fcntl
import json
import os
import sys
import time

MAX_AGE = 12 * 3600
MAX_SAMPLES = 20000
# 各指标合理范围, 超出范围视为异常采样值(例如 255 未知值/占位值换算结果)
METRIC_RANGES = {
    'rsrp': (-140.0, -30.0),
    'rsrq': (-30.0, 10.0),
    'sinr': (-25.0, 35.0),
}


def to_num(value):
    if value is None:
        return None
    try:
        v = float(str(value).strip())
    except (TypeError, ValueError):
        return None
    if v != v:  # NaN
        return None
    return round(v, 2)


def read_json(path):
    try:
        with open(path, 'r', encoding='utf-8') as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def fresh_file(path, now, max_age=35):
    try:
        return now - os.path.getmtime(path) <= max_age
    except OSError:
        return False


def read_signal_values(state_dir, now):
    hcsq_path = os.path.join(state_dir, 'hcsq')
    if fresh_file(hcsq_path, now):
        hcsq = read_json(hcsq_path)
        if isinstance(hcsq, dict) and str(hcsq.get('sysmode', '')).upper() != 'NOSERVICE':
            vals = (
                to_num(hcsq.get('rsrp_dbm')),
                to_num(hcsq.get('rsrq_db')),
                to_num(hcsq.get('sinr_db')),
            )
            if any(v is not None for v in vals):
                return vals

    monsc_path = os.path.join(state_dir, 'monsc')
    if fresh_file(monsc_path, now):
        monsc = read_json(monsc_path)
        cell = monsc.get('cell') if isinstance(monsc, dict) else None
        if isinstance(cell, dict):
            vals = (
                to_num(cell.get('rsrp')),
                to_num(cell.get('rsrq')),
                to_num(cell.get('sinr')),
            )
            if any(v is not None for v in vals):
                return vals
    return (None, None, None)


def record(ifname):
    state_dir = os.path.join('/tmp/tracker-sim', ifname)
    os.makedirs(state_dir, exist_ok=True)
    lock_path = os.path.join(state_dir, 'signal_history.lock')
    lock_fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o666)
    fcntl.flock(lock_fd, fcntl.LOCK_EX)
    try:
        history_path = os.path.join(state_dir, 'signal_history.json')
        now_ts = time.time()
        now = round(now_ts, 3)
        data = read_json(history_path)
        samples = data.get('samples') if isinstance(data, dict) and isinstance(data.get('samples'), list) else []
        samples = [s for s in samples if isinstance(s, dict) and s.get('t') is not None]

        rsrp, rsrq, sinr = read_signal_values(state_dir, now_ts)
        clean = {}
        for key, value in (('rsrp', rsrp), ('rsrq', rsrq), ('sinr', sinr)):
            lo, hi = METRIC_RANGES[key]
            clean[key] = value if value is not None and lo <= value <= hi else None
        if clean['rsrp'] is None and clean['rsrq'] is None and clean['sinr'] is None:
            return 0
        clean['t'] = now
        samples.append(clean)
        cutoff = now - MAX_AGE
        samples = [s for s in samples if float(s.get('t') or 0) >= cutoff][-MAX_SAMPLES:]
        out = {'max_age': MAX_AGE, 'samples': samples}
        tmp = history_path + '.tmp'
        with open(tmp, 'w', encoding='utf-8') as f:
            json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
        os.replace(tmp, history_path)
        return 0
    finally:
        try:
            fcntl.flock(lock_fd, fcntl.LOCK_UN)
        except OSError:
            pass
        os.close(lock_fd)


def main():
    if len(sys.argv) < 3 or sys.argv[1] != 'record':
        return 2
    ifname = sys.argv[2]
    if not ifname or not all(ch.isalnum() or ch in '_-' for ch in ifname):
        return 2
    try:
        return record(ifname)
    except OSError:
        return 1


if __name__ == '__main__':
    sys.exit(main())
