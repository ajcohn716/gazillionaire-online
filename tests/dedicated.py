"""Run recovery and corruption checks across launches of the dedicated AIR game in private disposable storage."""
from pathlib import Path
import json
import os
from urllib.parse import unquote
import socket
import struct
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
SERVER = ROOT/'tools/server.sh'


def request(s, sid, command):
    data = f'2 {sid} {command}'.encode()
    s.sendall(struct.pack('!H',len(data))+data)
    n, = struct.unpack('!H',s.recv(2,socket.MSG_WAITALL))
    return s.recv(n,socket.MSG_WAITALL).decode().split()


def run(folder, prior=None, damaged=False, seats=2, level=2):
    env = dict(os.environ, GAZ_STATE_DIR=str(folder), GAZ_LEVEL=str(level if not prior else 2), GAZ_PLAYERS=str(seats if not prior else 2))
    proc = subprocess.Popen([SERVER,'run'], env=env)
    sockets = []
    try:
        if damaged:
            assert proc.wait(50) == 3 and not (folder/'seats').exists()
            return
        for _ in range(600):
            if proc.poll() is not None:
                raise RuntimeError('startup failed')
            if (folder/'status.json').exists():
                break
            time.sleep(.1)
        subprocess.run([SERVER,'status'],env=env,check=True)
        invites = [x.split() for x in (folder/'seats').read_text().splitlines()]
        assert len(invites) == seats
        keys = [x[1:] for x in invites]
        if not prior:
            port,sid,key = invites[0]
            for payload in (b'',b'x'*257,b'2 bad hello token',b'2 bad\x00',
                            f'3 {sid} hello {key}'.encode(), f'2 {sid} hello {"0"*48}'.encode()):
                with socket.create_connection(('127.0.0.1',int(port)),5) as probe:
                    probe.sendall(struct.pack('!H',len(payload))+payload)
                    try:
                        assert not probe.recv(1)
                    except ConnectionResetError:
                        pass
        for i,(port,sid,key) in enumerate(invites):
            s = socket.create_connection(('127.0.0.1',int(port)),5)
            sockets.append(s)
            assert request(s,sid,'hello '+key)[:4] == ['2','lobby',str(i),str(level)]
            if i == 0:
                assert request(s,sid,'start')[1] == 'lobby'
            assert request(s,sid,'ready')[4+i] == '2'
        host,guest = sockets[:2]
        assert request(guest,sid,'start')[1] == 'lobby'
        reply = request(host,sid,'start')
        if not prior:
            assert reply[7] == 'Planets'
            assert request(guest,sid,'next 1 0 0')[1] == 'turn'
            assert request(host,sid,'next 1 1 0')[1] == 'stale'
            assert request(host,sid,'control 1 0 99999999999')[1] == 'invalid'
            assert request(host,sid,'randomize 1 0 0')[1] == 'ok'
            for _ in range(50):
                state = request(host,sid,'ping')
                seat = int(state[3])
                sock = sockets[seat]
                state = request(sock,sid,'ping')
                if state[7] == 'Market':
                    break
                op,arg = {'NotesNew': ('company', 'Blue_Moon' if seat else 'Green_Star'), 'ChooseShip': ('ship', [10,3,4,5,6,7][seat]),
                          'Confirm': ('yes',0), 'MainMenu': ('market',0)}.get(state[7],('next',0))
                result = request(sock,sid,f'{op} {int(state[6])+1} {state[2]} {arg}')
                assert result[1] == 'ok', (state[7],result[1])
            else:
                raise RuntimeError('market was never reached')
        reply = request(host,sid,'ping')
        assert reply[7] == 'Market' and int(reply[2]) > 10
        revision = reply[2]
        for inactive in sockets[1:]:
            assert request(inactive,sid,'ping')[7:] == ['Wait']
        request_data = f'2 {sid} page {revision} 0'.encode()
        guest.sendall(struct.pack('!H',len(request_data))+request_data)
        assert guest.recv(1) == b'', 'inactive seat received private page'
        if prior:
            assert request(host,sid,f'next {reply[6]} {revision} 0')[1] == 'duplicate'
        data = ''
        for index in range(100):
            part = request(host,sid,f'page {revision} {index}')
            assert part[1] == 'page'
            data += part[3]
            if part[2] == 'end':
                break
        page = json.loads(unquote(data))
        assert page[0] == 'Market' and page[2]
        if prior:
            assert prior == (keys,reply,page)
        return keys,reply,page
    except Exception:
        print((folder/'air.log').read_text()[-900:])
        raise
    finally:
        for s in sockets:
            s.close()
        if proc.poll() is None:
            subprocess.run([SERVER,'stop'],env=env,check=True)
            assert proc.wait(20) == 0


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(dir=ROOT/'build') as tmp:
        folder = Path(tmp)
        initial = run(folder)
        run(folder,initial)
        journal = folder/'match.log'
        original = journal.read_bytes()
        altered = bytearray(original)
        altered[-4] ^= 1
        journal.write_bytes(altered)
        run(folder,damaged=True)
        journal.write_bytes(original)
        with (folder/'match.log').open('ab') as stream:
            stream.write(b'incomplete')
        run(folder,damaged=True)
        print('PASS dedicated replay, seat continuity, turn privacy, duplicate, altered and truncated journal')

    with tempfile.TemporaryDirectory(dir=ROOT/'build') as tmp:
        folder = Path(tmp)
        initial = run(folder,seats=6)
        run(folder,initial,seats=6)
        print('PASS six-seat assignment, ship selection and private market resume')


    for size in range(3,7):
        with tempfile.TemporaryDirectory(dir=ROOT/'build') as tmp:
            folder = Path(tmp)
            initial = run(folder,seats=size,level=size)
            run(folder,initial,seats=size,level=size)
            print('PASS setup and market recovery at level',size,'with',size,'seats')
