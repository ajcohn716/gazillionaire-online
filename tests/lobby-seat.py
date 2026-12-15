"""Verify the invitation from the disposable Xvfb clipboard without logging it."""
import re
import socket
import sys

from dedicated import request

code = sys.stdin.read(128).strip()
if not re.fullmatch(r'[1-9][0-9]{0,4} [a-f0-9]{48} [a-f0-9]{48}', code):
    sys.exit(1)
port, session, token = code.split()
with socket.create_connection(('127.0.0.1', int(port)), timeout=3) as guest:
    reply = request(guest, session, 'hello ' + token)
    if reply != ['2', 'lobby', '1', '2', '1', '1']:
        sys.exit(1)
    if request(guest, session, 'ready')[-2:] != ['1', '2']:
        sys.exit(1)
print('PASS normal client created lobby, guest joined and readied')
