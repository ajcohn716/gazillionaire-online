"""Exercise original AS3 handlers through local dispatch and two TCP clients."""
import os
from contextlib import contextmanager
from pathlib import Path
import shutil
import socket
import struct
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
SDK = ROOT / 'sdk'


def compile_driver(work):
    # Reuse the upstream driver up to the first original quick trade.
    source = (ROOT / 'tools/difftest/Probe.as').read_text()
    setup = source[:source.index('            app.frame_globals[109] = 0;')]
    helpers = source[source.index('        private function flat('):source.index('        private function report()')]
    setup = setup.replace('import flash.display.*;', 'import flash.display.*; import flash.filesystem.*;')
    setup = setup.replace('target = loaderInfo.parameters.swf;', 'target = "app:/build/Online.swf";')
    setup = setup.replace('testTrading(ad, game);', 'testTrading(ad, game); return;')
    setup = setup.replace('var l:Loader = new Loader();', """var l:Loader = new Loader(); addChild(l);
            l.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, function(e:UncaughtErrorEvent):void {
                e.preventDefault();
                trace((e.error as Error).getStackTrace());
                NativeApplication.nativeApplication.exit(3);
            });""")
    setup = setup.replace('private function runTests(ad:ApplicationDomain):void {', """
        private function runTests(ad:ApplicationDomain):void {
            var fg:Class = ad.getDefinition("mx.core.FlexGlobals") as Class;
            if (!fg.topLevelApplication || !fg.topLevelApplication.currentStrings ||
                !fg.topLevelApplication.initialized) {
                setTimeout(function():void { runTests(ad); }, 100);
                return;
            }
    """)
    driver = setup + """
            var core:Object = app.onlineMarket();
            if (core.submit(0, 1, 0, "buy", 0) != "ok" ||
                bytesHash(app.g.serialize()) != 3294458646 ||
                core.submit(0, 2, 1, "sell", 0) != "ok" ||
                bytesHash(app.g.serialize()) != 939968571)
                throw new Error("baseline mismatch " + core.view(0) + " " + bytesHash(app.g.serialize()));
            var checkpoint:File = new File(File.applicationDirectory.resolvePath("WORK_DIR/session.bin").nativePath);
            server = app.listenMarket(core, checkpoint);
            write(server.invitation(0) + "\\n" + server.invitation(1));
            setInterval(function():void {
                if (File.applicationDirectory.resolvePath("WORK_DIR/restart").exists)
                    NativeApplication.nativeApplication.exit(bytesHash(app.g.serialize()) == 3294458646 ? 0 : 1);
                if (File.applicationDirectory.resolvePath("WORK_DIR/stop").exists)
                    NativeApplication.nativeApplication.exit(bytesHash(app.g.serialize()) == 939968571 ? 0 : 1);
            }, 100);
        }
        private var server:Object;
        private function write(s:String):void {
            var f:FileStream = new FileStream();
            f.open(new File(File.applicationDirectory.resolvePath("WORK_DIR/ready").nativePath), FileMode.WRITE);
            f.writeUTFBytes(s);
            f.close();
        }
        private function report():void {
            write("ERROR " + out.join(" "));
            NativeApplication.nativeApplication.exit(2);
        }
    """ + helpers + "}}"
    (work/'Probe.as').write_text(driver.replace('WORK_DIR', work.relative_to(ROOT).as_posix()))
    desc = (ROOT/'tools/difftest/probe-app.xml').read_text()
    (work/'app.xml').write_text(desc.replace('build/probe.swf', str(work.relative_to(ROOT)/'Probe.swf')))
    subprocess.run([SDK/'bin/amxmlc', '-debug=true', '-target-player=32.0', '-swf-version=43', work/'Probe.as'],
                   env=dict(os.environ, FLEX_HOME=str(SDK), AIR_HOME=str(SDK)), check=True)


def compile_peer(work):
    child = work/'peer'
    child.mkdir()
    shutil.copyfile(ROOT/'tests/AirPeer.as', child/'AirPeer.as')
    desc = (ROOT/'tools/difftest/probe-app.xml').read_text()
    (child/'app.xml').write_text(desc.replace('gazprobe', 'gaztestpeer')
                                .replace('build/probe.swf', 'AirPeer.swf'))
    subprocess.run([SDK/'bin/amxmlc', '-target-player=32.0', '-swf-version=43',
                    '-source-path+=' + str(ROOT/'multiplayer'), child/'AirPeer.as'],
                   env=dict(os.environ, FLEX_HOME=str(SDK), AIR_HOME=str(SDK)), check=True)
    return child


def packet(text):
    return struct.pack('!H', len(text)) + text.encode('ascii')


def receive(sock):
    head = sock.recv(2, socket.MSG_WAITALL)
    if len(head) != 2:
        raise RuntimeError("server disconnected")
    return sock.recv(struct.unpack('!H', head)[0], socket.MSG_WAITALL).decode()


def exercise(lines):
    port, sid, key = lines[0].split()
    other = lines[1].split()[2]

    def connect():
        return socket.create_connection(('127.0.0.1', int(port)), timeout=4)

    def send(s, action, expected):
        frame = packet(f'1 {sid} {action}')
        s.sendall(frame[:1])
        s.sendall(frame[1:])
        result = receive(s)
        if result != '1 ' + expected:
            raise AssertionError((action.split()[0], expected, result))

    def reject(frame):
        with connect() as s:
            s.sendall(frame)
            if s.recv(1):
                raise AssertionError("invalid request accepted")

    reject(packet(f'2 {sid} hello {key}'))
    reject(packet(f'1 {sid} hello invalid'))
    reject(packet(f'1 wrong hello {key}'))
    reject(b'\x01\x01')
    reject(b'\0\0')
    with connect() as guest, connect() as player:
        send(guest, 'hello ' + other, 'state 2 0')
        send(guest, 'buy 3 2 0', 'turn 2 0')
        send(player, 'hello ' + key, 'state 2 0 100000 0')
        reject(packet(f'1 {sid} hello {key}'))
        send(player, 'sell 3 2 0', 'unavailable 2 0 100000 0')
        send(player, 'buy 3 2 18', 'invalid 2 0 100000 0')
        send(player, 'buy 3 2 0', 'ok 3 0 99184 34')
        send(guest, 'ping', 'state 3 0')
        send(player, 'buy 3 2 0', 'duplicate 3 0 99184 34')
        send(player, 'sell 4 2 0', 'stale 3 0 99184 34')
        player.sendall(packet(f'1 {sid} sell 4 3 0 9999'))
        if player.recv(1):
            raise AssertionError("extra argument accepted")
    with connect() as resumed:
        send(resumed, 'hello ' + key, 'state 3 0 99184 34')
        send(resumed, 'buy 3 3 0', 'duplicate 3 0 99184 34')
        send(resumed, 'sell 4 3 0', 'ok 4 0 100000 0')


@contextmanager
def endpoint(invitation, work):
    if os.getenv("GAZ_STEAM_TEST") != "1":
        yield invitation
        return
    port, session, key = invitation.split()
    probe = ROOT/'build/steam/gaz_probe'
    log = work/'sidecar.log'
    with log.open('w') as output:
        process = subprocess.Popen([probe, 'bridge-self', port], cwd=probe.parent,
                                   stdout=output, stderr=subprocess.STDOUT)
        try:
            for _ in range(200):
                ports = [line[4:] for line in log.read_text().splitlines() if line.startswith('ipc=')]
                if ports:
                    break
                if process.poll() is not None:
                    raise RuntimeError("Steam probe initialization failed")
                time.sleep(.05)
            else:
                raise TimeoutError('Steam sidecar')
            yield f"{int(ports[0])} {session} {key} steam"
            if process.wait(10) or "host 4/4, client 4/4" not in log.read_text():
                raise RuntimeError("Steam frame counts or process status incorrect")
            print("PASS: 4 requests and 4 replies crossed Steam P2P on one account")
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(5)


def main():
    with tempfile.TemporaryDirectory(dir=ROOT/'build') as directory:
        work = Path(directory)
        child = compile_peer(work)
        compile_driver(work)
        def win(path):
            return subprocess.check_output(['winepath', '-w', path], text=True).strip()
        cmd = ['wine', SDK/'bin/adl.exe', '-profile', 'extendedDesktop', win(work/'app.xml'), win(ROOT)]
        with running_server(cmd, work) as (process, data):
            exercise(data.splitlines())
            with endpoint(data.splitlines()[0], work) as invitation:
                (child/'invitation').write_text(invitation)
                subprocess.run(['wine', SDK/'bin/adl.exe', '-profile', 'extendedDesktop',
                                win(child/'app.xml'), win(child)], timeout=30, check=True)
            if (child/'passed').read_text() != 'PASS':
                raise RuntimeError("AIR peer did not finish")
            checkpoint_trade(data, False)
            (work/'restart').touch()
            if process.wait(15):
                raise RuntimeError("pre-restart save differs from buy fixture")
        (work/'restart').unlink()
        (work/'session.bin.pending').write_bytes(b'incomplete')
        with running_server(cmd, work) as (process, restored):
            if [line.split()[1:] for line in restored.splitlines()] != [line.split()[1:] for line in data.splitlines()]:
                raise RuntimeError("session credentials changed on restart")
            checkpoint_trade(restored, True)
            (work/'stop').touch()
            if process.wait(15):
                raise RuntimeError('Final save differs from baseline')
            print('PASS: local and TCP quick trades, baseline hashes, rejection, privacy and reconnect')
        damaged = bytearray((work/'session.bin').read_bytes())
        damaged[-5] ^= 1
        (work/'session.bin').write_bytes(damaged)
        (work/'ready').unlink()
        rejected = subprocess.run(cmd, timeout=45)
        if rejected.returncode != 2 or 'checkpoint checksum' not in (work/'ready').read_text():
            raise RuntimeError("corruption was not rejected")
        print('PASS: restart, replay rejection, pending file isolation and corruption detection')


def checkpoint_trade(data, restored):
    port, sid, key = data.splitlines()[0].split()
    with socket.create_connection(('127.0.0.1', int(port)), timeout=4) as s:
        def expect(request, reply):
            s.sendall(packet(f'1 {sid} {request}'))
            if receive(s) != '1 ' + reply:
                raise RuntimeError('incorrect checkpoint response')
        if restored:
            expect('hello ' + key, 'state 7 0 99184 34')
            expect('buy 7 7 0', 'duplicate 7 0 99184 34')
            expect('sell 8 7 0', 'ok 8 0 100000 0')
        else:
            expect('hello ' + key, 'state 6 0 100000 0')
            expect('buy 7 6 0', 'ok 7 0 99184 34')


@contextmanager
def running_server(cmd, work):
    ready = work/'ready'
    ready.unlink(missing_ok=True)
    process = subprocess.Popen(cmd)
    try:
        for _ in range(450):
            if ready.exists():
                data = ready.read_text()
                if data.startswith('ERROR'):
                    raise RuntimeError(data)
                if len(data.splitlines()) == 2:
                    yield process, data
                    return
            if process.poll() is not None:
                raise RuntimeError('AIR exited before setup')
            time.sleep(.1)
        raise TimeoutError('AIR setup')
    finally:
        if process.poll() is None:
            process.terminate()
            process.wait(10)


if __name__ == '__main__':
    main()
