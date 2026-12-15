package {
    import flash.desktop.NativeApplication;
    import flash.display.Sprite;
    import flash.filesystem.*;
    import flash.utils.*;

    public class Peer extends Sprite {
        private var link:GameTransport;
        private var policy:Strategy = new Strategy();
        private var slot:int;
        private var session:String;
        private var expected:String = "state";
        private var lastRevision:int = -1;
        private var sent:int;
        private var rejected:Boolean;

        private var decision:String;
        private var reconnecting:Boolean;
        private var ticket:String;

        public function Peer() {
            var info:FileStream = new FileStream();
            info.open(File.applicationDirectory.resolvePath("invitation"),FileMode.READ);
            var parts:Array = info.readUTFBytes(info.bytesAvailable).split(" ");
            info.close();
            slot = int(parts[3]);
            session = parts[1];
            link = parts[4] == "steam" ? new SteamTransport(int(parts[0])) :
                                        new TcpTransport("127.0.0.1",int(parts[0]));
            ticket = parts[2];
            connect();
        }
        private function connect():void {
            link.open(function():void { send("hello " + ticket); }, receive, function():void {
                if (reconnecting) {
                    reconnecting = false;
                    setTimeout(connect,350);
                    return;
                }
                trace("DISCONNECTED",slot,lastRevision);
                NativeApplication.nativeApplication.exit(5);
            });
        }
        private function send(text:String):void { link.send("2 " + session + " " + text); }
        private function ping():void { send("ping"); }
        private function receive(frame:String):void {
            var fields:Array = frame.split(" ");
            var version:String = fields.shift(), result:String = fields.shift();
            var revision:int = int(fields[0]);
            if (version != "2" || result != expected || revision < lastRevision ||
                (expected == "ok" && revision != lastRevision + 1)) {
                trace("INVALID",expected,frame);
                NativeApplication.nativeApplication.exit(6);
                return;
            }
            if (decision && decision != "passed") {
                if (fields.join(" ") != decision) {
                    NativeApplication.nativeApplication.exit(10);
                    return;
                }
                decision = "passed";
                trace("RESUMED CHOICE",slot,revision);
            }
            lastRevision = revision;
            if (!decision && fields[5] == "Choice" && link is TcpTransport) {
                decision = fields.join(" ");
                expected = "state";
                reconnecting = true;
                link.close();
                return;
            }
            if (fields[5] == "Pause" || fields[5] == "Done") {
                trace("RESULT",slot,fields.slice(0,4).join(" "),fields[5],sent);
                NativeApplication.nativeApplication.exit(sent > 0 ? 0 : 7);
                return;
            }
            if (fields[5] == "Wait") {
                if (fields.length != 6 || int(fields[1]) == slot) {
                    NativeApplication.nativeApplication.exit(8);
                    return;
                }
                expected = "state";
                setTimeout(ping,45);
                return;
            }
            if (int(fields[1]) != slot || fields.length < 10) {
                NativeApplication.nativeApplication.exit(9);
                return;
            }
            if (!rejected && int(fields[4]) > 0) {
                rejected = true;
                expected = "duplicate";
                send("next " + fields[4] + " " + revision + " 0");
                return;
            }
            var choice:Array = policy.choose(fields).split(" ");
            expected = "ok";
            ++sent;
            setTimeout(send, 10, [choice[0],int(fields[4])+1,revision,choice[1]].join(" "));
        }
    }
}
