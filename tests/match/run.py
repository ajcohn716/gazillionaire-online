"""Orchestrate the real AIR host and two independently authenticated AIR players."""
from pathlib import Path
import os
import re
import hashlib
import socket
import struct
import subprocess
import tempfile
import time
import shutil

ROOT = Path(__file__).resolve().parents[2]
ADL = ['wine', str(ROOT/'sdk/bin/adl.exe'), '-profile', 'extendedDesktop', 'app.xml']
STEAM = os.getenv("GAZ_STEAM_TEST") == "1"
OUT = ROOT/("build/match-steam" if STEAM else "build/match")


def setup(folder, name, identity):
    folder.mkdir()
    shutil.copyfile(OUT/(name+'.swf'), folder/(name+'.swf'))
    descriptor = (OUT/'app.xml').read_text().replace('gazmatchhost', identity)
    (folder/'app.xml').write_text(descriptor.replace('Host.swf', name+'.swf'))


def launch(folder, label):
    with (OUT/(label+'.log')).open('w') as stream:
        return subprocess.Popen(ADL, cwd=folder, stdout=stream, stderr=subprocess.STDOUT)


def challenge(invitation):
    port, session, key = invitation.split()
    with socket.create_connection(('127.0.0.1', int(port)), timeout=5) as s:
        def request(command):
            msg = f'2 {session} {command}'.encode()
            s.sendall(struct.pack('!H',len(msg))+msg)
            length, = struct.unpack('!H',s.recv(2,socket.MSG_WAITALL))
            return s.recv(length,socket.MSG_WAITALL).decode().split()
        hello = request('hello '+key)
        if hello[7:] != ['Wait'] or request('next 1 0 0')[1:] != ['turn']+hello[2:]:
            raise RuntimeError("turn or privacy check failed")


def run(host, peers, stage):
    sessions = []
    bridge = None
    try:
        proc = launch(host,'host'+stage)
        sessions.append(proc)
        for _ in range(600):
            if proc.poll() is not None:
                raise RuntimeError('server startup failed')
            if (host/'ready').exists():
                invites = (host/'ready').read_text().splitlines()
                if len(invites) == 2 and len(invites[-1].split()) == 3:
                    break
            time.sleep(.1)
        else:
            raise TimeoutError('host startup')
        if stage == '1':
            challenge(invites[1])
        access = [line + ' ' + str(i) for i,line in enumerate(invites)]
        if STEAM:
            probe = ROOT/'build/steam/gaz_probe'
            private = host/'sidecar.log'
            with private.open('w') as log:
                bridge = subprocess.Popen([probe, 'bridge-self', invites[1].split()[0]],
                                          cwd=probe.parent,stdout=log,stderr=subprocess.STDOUT)
            for _ in range(250):
                found = re.search(r'(?m)^ipc=(\d+)$',private.read_text())
                if found:
                    access[1] = found[1] + ' ' + access[1].split(' ',1)[1] + ' steam'
                    break
                if bridge.poll() is not None:
                    raise RuntimeError("Steam bridge initialization failed")
                time.sleep(.05)
            else:
                raise TimeoutError("Steam connection")
            if stage == '1':
                # The manual handoff can exceed the host pre-auth lifetime.
                time.sleep(8)
        for slot, folder in enumerate(peers):
            (folder/'invitation').write_text(access[slot])
            sessions.append(launch(folder,f'peer{slot}-{stage}'))
        deadline = time.monotonic() + 600
        while any(p.poll() is None for p in sessions[1:]):
            if proc.poll() is not None or any(p.poll() not in (None,0) for p in sessions[1:]):
                raise RuntimeError('AIR failure, inspect build/match logs')
            if time.monotonic() > deadline:
                raise TimeoutError("match")
            time.sleep(.1)
        if any(p.returncode for p in sessions[1:]):
            raise RuntimeError('peer failed')
        results = []
        for i in range(2):
            lines = (OUT/f'peer{i}-{stage}.log').read_text().splitlines()
            row, = [line.split() for line in lines if line.startswith('RESULT ')]
            if stage == '2' and not STEAM and not any(x.startswith('RESUMED CHOICE ') for x in lines):
                raise RuntimeError('seat did not resume a pending event')
            print(' '.join(row), flush=True)
            results.append(row[2:7])
        if results[0] != results[1] or results[0][-1] != ('Pause' if stage=='1' else 'Done'):
            raise RuntimeError('client disagreement')
        if bridge:
            if bridge.wait(15):
                raise RuntimeError('Steam exchange failed')
            counts = re.search(r'host (\d+)/(\d+), client (\d+)/(\d+)',private.read_text())
            if not counts or len(set(counts.groups())) != 1 or int(counts[1]) < 30:
                raise RuntimeError('Steam request/reply imbalance')
            print('Steam frames in each direction',counts[1],flush=True)
        (host/'stop').touch()
        if proc.wait(15):
            raise RuntimeError("host exit")
        (host/'stop').unlink()
        (host/'ready').unlink()
        return [line.split()[1:] for line in invites]
    finally:
        for p in sessions + ([bridge] if bridge else []):
            if p.poll() is None:
                p.terminate()
                p.wait(10)


def main():
    with tempfile.TemporaryDirectory(dir=OUT) as directory:
        work = Path(directory)
        host = work/'server'
        setup(host,'Host','gazmatchhost')
        for item in ('Online.swf','MP3','resources','SWF','PNG'):
            (host/item).symlink_to((OUT/item).resolve())
        (host/'network').touch()
        peers = [work/'zero',work/'one']
        for i, folder in enumerate(peers):
            setup(folder,'Peer',f'gazseat{i}')
        if run(host,peers,'1') != run(host,peers,'2'):
            raise RuntimeError("session credentials changed")
        first, second = [(OUT/f'host{i}.log').read_text().splitlines() for i in (1,2)]
        prefix = [s for s in first if s.startswith('step ')]
        steps = [s for s in second if s.startswith('step ')]
        if not prefix or steps[:len(prefix)] != prefix or not any(s.startswith('RECOVERED ') for s in second):
            raise RuntimeError('replay mismatch')
        if not any(s.startswith('COMPLETE ') for s in second):
            raise RuntimeError('no completion')
        if hashlib.sha256(('\n'.join(steps)+'\n').encode()).hexdigest() != 'ed542c56e2f363b83d4257a5a82ba485366caa2f62594aab0a6553f8a13b48fb':
            raise RuntimeError('match differed from uninterrupted local trace')
        print('PASS',len(steps),'actions, restart at',len(prefix))


if __name__ == '__main__':
    main()
