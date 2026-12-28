#!/bin/sh
# 兼容旧调用：转交 Python 查询脚本（持有串口锁并确保 PDU 模式）
exec python3 /usr/share/oui/rpc/sms-query.py "$1" "$2"
