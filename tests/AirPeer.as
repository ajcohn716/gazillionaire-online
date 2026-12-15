package {
    import flash.display.Sprite;
    import flash.desktop.NativeApplication;
    import flash.filesystem.*;

    // Independent AIR peer. Reads just one invitation from private test storage.
    public final class AirPeer extends Sprite {
        private var transport:GameTransport;
        private var session:String;
        private var step:int;
        private var expected:Array = ["1 state 4 0 100000 0", "1 ok 5 0 99184 34",
                                      "1 duplicate 5 0 99184 34", "1 ok 6 0 100000 0"];
        private var commands:Array = ["buy 5 4 0", "buy 5 4 0", "sell 6 5 0"];

        public function AirPeer() {
            var input:FileStream = new FileStream();
            input.open(File.applicationDirectory.resolvePath("invitation"), FileMode.READ);
            var parts:Array = input.readUTFBytes(input.bytesAvailable).split(" ");
            input.close();
            session = parts[1];
            transport = parts[3] == "steam" ? new SteamTransport(int(parts[0])) : new TcpTransport("127.0.0.1", int(parts[0]));
            transport.open(function():void { send("hello " + parts[2]); }, reply,
                           function():void { NativeApplication.nativeApplication.exit(4); });
        }

        private function send(command:String):void {
            transport.send("1 " + session + " " + command);
        }

        private function reply(frame:String):void {
            if (frame !== expected[step]) {
                trace("Unexpected response at step " + step);
                NativeApplication.nativeApplication.exit(5);
                return;
            }
            if (step == commands.length) {
                trace("AIR peer accepted all four replies");
                var file:FileStream = new FileStream();
                file.open(new File(File.applicationDirectory.resolvePath("passed").nativePath), FileMode.WRITE);
                file.writeUTFBytes("PASS");
                file.close();
                NativeApplication.nativeApplication.exit(0);
                return;
            }
            send(commands[step++]);
        }
    }
}
