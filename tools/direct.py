"""Direct TCP. Only the explicitly started host exposes a TLS 1.3 listener."""
import hashlib
import ipaddress
from pathlib import Path
import re
import secrets
import select
import socket
import ssl
import sys
import threading
import time

# Windows embedded Python runs in isolated mode.
sys.path.insert(0, str(Path(__file__).resolve().parent))
import lobby_host as lobby

LOCAL = '127.0.0.1'
SEAT = re.compile(rb'publish ([1-5]) ([1-9][0-9]{3,4}) ([a-f0-9]{48}) ([a-f0-9]{48})')
CODE = re.compile(r'GZ1-([0-9.]{7,15}:[1-9][0-9]{3,4})-([0-9a-f]{64})')


def endpoint(text):
    addr, _, port = text.partition(':')
    ip = ipaddress.IPv4Address(addr)
    if (ip.is_unspecified or ip.is_multicast or ip.is_reserved or
            not re.fullmatch('[1-9][0-9]{3,4}', port) or not 1024 <= int(port) <= 65535):
        raise ValueError('Invalid address or port')
    return addr, int(port)


def identity(key):
    return hashlib.sha256(key).hexdigest()[:32]


def context(server):
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER if server else ssl.PROTOCOL_TLS_CLIENT)
    ctx.minimum_version = ssl.TLSVersion.TLSv1_3
    if server:
        ctx.num_tickets = 0
    else:
        # The 256-bit invitation PSK authenticates both peers. No CA store.
        ctx.check_hostname = False
    return ctx


def receive(sock, limit=256, timeout=30):
    deadline = time.monotonic() + timeout
    def read(size):
        data = bytearray()
        while len(data) < size:
            sock.settimeout(max(.001, deadline - time.monotonic()))
            part = sock.recv(size - len(data))
            if not part or time.monotonic() > deadline:
                raise EOFError
            data.extend(part)
        return bytes(data)
    n = int.from_bytes(read(2), 'big')
    if not 1 <= n <= limit:
        raise ValueError('Invalid frame length')
    frame = read(n)
    sock.settimeout(10)
    if not re.fullmatch(rb'[ -~]+', frame):
        raise ValueError('Invalid frame')
    return frame


class Host:
    def __init__(self, address, bind='0.0.0.0'):
        _, port = endpoint(address)
        self.address = address
        self.seats = {}
        self.lock = threading.Lock()
        self.slots = threading.BoundedSemaphore(16)
        self.listener = socket.create_server((bind, port), backlog=16)
        self.listener.settimeout(.5)
        threading.Thread(target=self.accept, daemon=True).start()

    def close(self):
        self.listener.close()
        with self.lock:
            self.seats.clear()

    def publish(self, command):
        seat = SEAT.fullmatch(command)
        if not seat or not 1024 <= int(seat[2]) <= 65535:
            raise ValueError('Invalid seat')
        number, port, session, token = seat.groups()
        with self.lock:
            if any(item[1] != session for item in self.seats.values()):
                self.seats.clear()
            if number not in self.seats or self.seats[number][:3] != (port, session, token):
                self.seats[number] = (port, session, token, secrets.token_bytes(32))
            key = self.seats[number][3]
        return b'direct ' + number + b' GZ1-' + self.address.encode() + b'-' + key.hex().encode()

    def control(self, sock):
        lobby.send(sock, b'direct')
        sock.settimeout(None)
        while True:
            if not select.select([sock], [], [], 1)[0]:
                continue
            sock.settimeout(5)
            command = lobby.receive(sock)
            if command == b'revoke':
                with self.lock:
                    self.seats.clear()
            else:
                lobby.send(sock, self.publish(command))

    def accept(self):
        while True:
            try:
                raw, _ = self.listener.accept()
            except TimeoutError:
                continue
            except OSError:
                return
            if self.slots.acquire(False):
                threading.Thread(target=self.handle, args=(raw,), daemon=True).start()
            else:
                raw.close()

    def handle(self, raw):
        selected = None
        def lookup(name):
            nonlocal selected
            with self.lock:
                selected = next((s for s in self.seats.values() if identity(s[3]) == name), None)
            return selected[3] if selected else b''
        try:
            with raw:
                raw.settimeout(6)
                ctx = context(True)
                ctx.set_psk_server_callback(lookup)
                with ctx.wrap_socket(raw, server_side=True) as peer:
                    if not selected:
                        return
                    lobby.send(peer, b'GZ1')
                    if receive(peer, 5, 90) != b'hello':
                        return
                    with self.lock:
                        if selected not in self.seats.values():
                            return
                    port, session, token, _ = selected
                    prefix = b'2 ' + session + b' '
                    # Only the host knows the AIR session and per-seat credential.
                    with socket.create_connection((LOCAL, int(port)), 5) as game:
                        command = b'hello ' + token
                        while True:
                            lobby.send(game, prefix + command)
                            lobby.send(peer, receive(game))
                            command = receive(peer, 256-len(prefix))
        except (OSError, EOFError, ValueError):
            pass
        finally:
            self.slots.release()


def connect(code):
    parsed = CODE.fullmatch(code)
    if not parsed:
        raise ValueError('Expected a GZ1 invitation')
    key = bytes.fromhex(parsed[2])
    ctx = context(False)
    ctx.set_psk_client_callback(lambda hint: (identity(key), key))
    with socket.create_connection(endpoint(parsed[1]), 10) as raw:
        peer = ctx.wrap_socket(raw)
    try:
        if peer.getpeercert(binary_form=True) or receive(peer, 3, 8) != b'GZ1':
            raise ValueError('Invalid host')
        return peer
    except BaseException:
        peer.close()
        raise


def relay(game, peer, nonce):
    if not secrets.compare_digest(receive(game, 80, 5), b'2 direct hello ' + nonce.encode()):
        return
    command = b'hello'
    while True:
        lobby.send(peer, command)
        lobby.send(game, receive(peer))
        frame = receive(game)
        if not frame.startswith(b'2 direct '):
            raise ValueError('Invalid request')
        command = frame[9:]


def join(code):
    with connect(code) as peer, socket.create_server((LOCAL, 0)) as local:
        print('Encrypted connection established. Opening guest window.', flush=True)
        nonce = secrets.token_hex(24)
        game = lobby.start_game('direct', local.getsockname()[1], nonce)
        local.settimeout(1)
        deadline = time.monotonic() + 85
        while game.poll() is None and time.monotonic() < deadline:
            try:
                sock, _ = local.accept()
            except TimeoutError:
                continue
            with sock:
                relay(sock, peer, nonce)
            return
        raise RuntimeError('Guest startup timed out. Close other game windows and retry.')


def main():
    if not getattr(ssl, 'HAS_PSK', False) or not hasattr(ssl.SSLContext, 'set_psk_client_callback'):
        raise RuntimeError('Direct play needs Python 3.13+ with OpenSSL PSK support.')
    line = sys.stdin.readline(128).strip()
    if sys.argv[1:] == ['host']:
        host = Host(line)
        try:
            print('Hosting TCP ' + line + '. Create a lobby and copy the GZ1 invitation.', flush=True)
            return lobby.launch(control=host.control)
        finally:
            host.close()
    if sys.argv[1:] == ['join']:
        join(line)
        return 0
    raise ValueError('Invalid mode')


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, ValueError, EOFError) as exc:
        if isinstance(exc, RuntimeError):
            msg = str(exc)
        elif isinstance(exc, ssl.SSLError):
            msg = 'Cannot authenticate. Ask for the current GZ1 invitation.'
        elif isinstance(exc, ValueError):
            msg = 'Check the IPv4 address and port or paste the entire GZ1 invitation.'
        elif sys.argv[1:] == ['host']:
            msg = 'Cannot host. Check the port is free and the game is installed.'
        elif isinstance(exc, EOFError):
            msg = 'Connection closed. Close the guest game and rejoin after 30 seconds.'
        else:
            msg = 'Cannot reach the host. Check the address, TCP forwarding and firewall.'
        print(msg, flush=True)
        raise SystemExit(1)
