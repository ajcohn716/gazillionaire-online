"""Exercise the normal guest launch without a Steam account or real credentials."""
import os
from pathlib import Path
import secrets
import socket
import subprocess

root = Path(__file__).resolve().parents[1]
assert os.environ.get('WINEPREFIX') == str(root/'build/wine-steam-launch')
assert 'winepulse.drv,winealsa.drv,mscoree=' in os.environ['WINEDLLOVERRIDES']
nonce = secrets.token_hex(24)
with socket.socket() as listener:
    listener.bind(('127.0.0.1', 0))
    listener.listen(1)
    listener.settimeout(45)
    client = subprocess.Popen([root/'tools/play-online.sh', 'steam', str(listener.getsockname()[1]), nonce])
    try:
        with listener.accept()[0] as guest:
            guest.settimeout(10)
            def read():
                length = int.from_bytes(guest.recv(2, socket.MSG_WAITALL),'big')
                if not 0 < length <= 256:
                    raise ValueError('Invalid IPC length')
                return guest.recv(length, socket.MSG_WAITALL).decode()
            assert read() == '2 steam hello ' + nonce
            reply = b'2 lobby 1 2 1 1'
            guest.sendall(len(reply).to_bytes(2,'big') + reply)
            assert read() == '2 steam ping'
            print('PASS normal AIR guest auto-joined and polled')
    finally:
        client.terminate()
        client.wait(10)
