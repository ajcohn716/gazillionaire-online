"""Local control channel between one AIR host and its optional Steam helper."""
from pathlib import Path
import os
import queue
import re
import secrets
import select
import socket
import subprocess
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = os.name == 'nt'
PROBE = ROOT / ('steam/gaz_probe.exe' if WINDOWS else 'build/steam/gaz_probe')
FLAGS = subprocess.CREATE_NO_WINDOW if WINDOWS else 0
FRIEND = re.compile(rb'friend=([0-9]{17}) (?:[0-9a-f]{2}){0,128}')
INVITE = re.compile(rb'invite ([0-9]{17}) ([1-9][0-9]{3,4}) ([a-f0-9]{48} [a-f0-9]{48})')


def receive(sock):
    def read(n):
        data = b''
        while len(data) < n:
            chunk = sock.recv(n - len(data))
            if not chunk:
                raise EOFError
            data += chunk
        return data
    length = int.from_bytes(read(2), 'big')
    if not 1 <= length <= 160:
        raise ValueError('Invalid control frame')
    return read(length)


def send(sock, data):
    sock.sendall(len(data).to_bytes(2, 'big') + data)


def watch(proc, events):
    # Only fixed status names leave this process. Never forward debug output.
    connected = False
    for line in proc.stdout:
        if line.startswith(b'Invitation requested.'):
            events.put(b'sent')
        elif line.startswith(b'route=') and not connected:
            connected = True
            events.put(b'connected')
    events.put(b'ended' if connected else b'failed')


def stop(proc):
    if proc is not None:
        if proc.poll() is None:
            proc.terminate()
        try:
            proc.wait(3)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
        proc.stdout.close()


def serve(sock, probe):
    friends = set()
    active = None
    try:
        send(sock, b'available')
        while True:
            if active:
                try:
                    event = events.get_nowait()
                except queue.Empty:
                    pass
                else:
                    if event in (b'ended', b'failed'):
                        stop(active)
                        active = None
                    send(sock, event)
            if not select.select([sock], [], [], .15)[0]:
                continue
            command = receive(sock)
            if command == b'stop':
                stop(active)
                active = None
                send(sock, b'stopped')
                continue
            if active:
                send(sock, b'busy')
                continue
            options = dict(cwd=probe.parent, stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, creationflags=FLAGS)
            if command == b'friends':
                friends.clear()
                try:
                    result = subprocess.run([probe, 'friends'], stdin=subprocess.DEVNULL,
                                            timeout=25, check=True, **options)
                except (OSError, subprocess.SubprocessError):
                    send(sock, b'unavailable')
                    continue
                for row in result.stdout.splitlines()[:4100]:
                    item = FRIEND.fullmatch(row)
                    if item and item[1] not in friends and len(friends) < 4096:
                        friends.add(item[1])
                        send(sock, row)
                send(sock, b'listed')
                continue
            ticket = INVITE.fullmatch(command)
            if not ticket or ticket[1] not in friends or not 1024 <= int(ticket[2]) <= 65535:
                send(sock, b'rejected')
                continue
            try:
                active = subprocess.Popen([probe, 'seat-host', ticket[1].decode(), ticket[2].decode()],
                                          stdin=subprocess.PIPE, **options)
                with active.stdin as pipe:
                    pipe.write(ticket[3] + b'\n')
            except OSError:
                stop(active)
                active = None
                send(sock, b'failed')
                continue
            events = queue.SimpleQueue()
            threading.Thread(target=watch, args=(active,events), daemon=True).start()
    finally:
        stop(active)


def start_game(mode, port, nonce):
    if WINDOWS:
        command = [ROOT/'sdk/bin/adl.exe', '-profile', 'extendedDesktop', 'app.xml', '--']
        cwd = ROOT/'build/windows'
    else:
        command = [ROOT/'tools/play-online.sh']
        cwd = ROOT
    return subprocess.Popen([*command, mode, str(port), nonce], cwd=cwd, creationflags=FLAGS,
                            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def launch(probe=PROBE, control=None):
    with socket.socket() as listener:
        listener.bind(('127.0.0.1', 0))
        listener.listen(1)
        listener.settimeout(1)
        nonce = secrets.token_hex(24)
        game = start_game('hosting' if control else 'lobby', listener.getsockname()[1], nonce)
        deadline = time.monotonic() + 90
        while game.poll() is None and time.monotonic() < deadline:
            try:
                sock, _ = listener.accept()
            except socket.timeout:
                continue
            with sock:
                sock.settimeout(3)
                try:
                    if not secrets.compare_digest(receive(sock), nonce.encode()):
                        continue
                    listener.close()
                    if control:
                        control(sock)
                    else:
                        serve(sock, probe)
                except (OSError, ValueError, EOFError):
                    if listener.fileno() != -1:
                        continue
                break
    return game.wait()


if __name__ == '__main__':
    raise SystemExit(launch())
