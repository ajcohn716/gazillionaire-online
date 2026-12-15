#!/usr/bin/env python3
"""Stand-in for gaz_probe. Joins only a local AIR seat, never calls Steam."""
from pathlib import Path
import os
import socket
import sys
import time

from dedicated import request

work = Path(os.environ['LOBBY_TEST'])
if sys.argv[1:] == ['friends']:
    for i, name in enumerate(['Aster Test', 'Beryl Test']):
        print('friend=1234567890123456' + str(i), name.encode().hex())
    (work/'listed').touch()
else:
    assert len(sys.argv) == 4 and sys.argv[1:3] == ['seat-host', '12345678901234560']
    session, key = sys.stdin.readline().strip().split()
    assert not sys.stdin.read()
    print('Invitation requested. Waiting for your friend.', flush=True)
    with socket.create_connection(('127.0.0.1', int(sys.argv[3])), timeout=4) as guest:
        assert request(guest, session, 'hello ' + key) == ['2', 'lobby', '1', '2', '1', '1']
        print('route=local', flush=True)
        assert request(guest, session, 'ready')[-2:] == ['1', '2']
        (work/'passed').touch()
        time.sleep(2)
