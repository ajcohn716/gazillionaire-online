"""Test the real TLS transport against a disposable two-seat game protocol endpoint."""
from pathlib import Path
import os
import socket
import sys
import threading
import unittest
from contextlib import closing

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import direct
from lobby_host import send

LOCAL = '127.0.0.1'


class DirectTests(unittest.TestCase):
    def setUp(self):
        self.game = socket.create_server((LOCAL, 0))
        self.addCleanup(self.game.close)
        self.game.settimeout(2)
        with socket.create_server((LOCAL, 0)) as sock:
            address = LOCAL + ':' + str(sock.getsockname()[1])
        self.host = direct.Host(address, LOCAL)
        self.addCleanup(self.host.close)
        self.session = os.urandom(24).hex().encode()
        self.token = os.urandom(24).hex().encode()
        self.command = b'publish 1 %d %s %s' % (self.game.getsockname()[1], self.session, self.token)
        self.code = self.host.publish(self.command).split()[2].decode()

    def test_bounds(self):
        for address in ('0.0.0.0:1255','224.0.0.1:2000','127.0.0.1:22','1.2.3.4:65536','a:1234'):
            with self.assertRaises(ValueError):
                direct.endpoint(address)
        for code in ('',self.code+'x', self.command.decode()):
            with self.assertRaises(ValueError):
                direct.connect(code)
        for frame in (b'', b'x'*257, b'bad\x00'):
            with closing(direct.connect(self.code)) as peer:
                send(peer, frame)
                with self.assertRaises((OSError, EOFError)):
                    direct.receive(peer, timeout=2)
        self.game.settimeout(.2)
        with self.assertRaises(TimeoutError):
            self.game.accept()

    def test_seat_authentication(self):
        self.assertEqual(self.code, self.host.publish(self.command).split()[2].decode())
        other = self.host.publish(self.command.replace(b'publish 1 ', b'publish 2 '))
        self.assertNotEqual(other.split()[2].decode(), self.code)
        with self.assertRaises((OSError, EOFError)):
            direct.connect(self.code[:-1] + ('0' if self.code[-1] != '0' else '1'))
        self.host.publish(self.command.replace(self.session, os.urandom(24).hex().encode()))
        with self.assertRaises((OSError, EOFError)):
            direct.connect(self.code)
        self.game.settimeout(.2)
        with self.assertRaises(TimeoutError):
            self.game.accept()

    def test_join_and_reconnect(self):
        for _ in range(2):
            client, bridge = socket.socketpair()
            with client, bridge, direct.connect(self.code) as peer:
                self.assertEqual(peer.version(), 'TLSv1.3')
                nonce = os.urandom(24).hex()
                def guest():
                    try:
                        direct.relay(bridge, peer, nonce)
                    except EOFError:
                        pass
                thread = threading.Thread(target=guest, daemon=True)
                thread.start()
                send(client, b'2 direct hello '+nonce.encode())
                with self.game.accept()[0] as host:
                    for command in (b'hello '+self.token, b'ready', b'ping'):
                        if not command.startswith(b'hello'):
                            send(client, b'2 direct '+command)
                        self.assertEqual(direct.receive(host), b'2 '+self.session+b' '+command)
                        send(host, b'2 lobby 1 2 1 1')
                        self.assertEqual(direct.receive(client), b'2 lobby 1 2 1 1')
                client.close()
                thread.join(3)
                self.assertFalse(thread.is_alive())


if __name__ == '__main__':
    unittest.main()
