package {
    import flash.filesystem.*;
    import flash.utils.ByteArray;

    // A private deterministic journal restores the game and its Flex continuations
    // through their normal entry points. Never deserialize network objects.
    public final class MatchSession {
        private var core:TurnAuthority;
        private var server:SessionServer;
        private var journal:File;
        private var tape:DrawTape;
        public function get failed():Boolean { return stopped; }
        private var hash:uint = 5381;
        private var stopped:Boolean;
        private var checkpointWeek:int;
        public var paused:Boolean;
        private var lobby:Boolean;
        private var ready:Array = [false,false];
        private var snapshot:String;
        private var snapshotRevision:int = -1;

        public function shutdown():void { server.shutdown(); }

        public function MatchSession(authority:TurnAuthority, file:File, pauseAt:int = 0, waiting:Boolean = false, random:DrawTape = null) {
            tape = random;
            core = authority;
            journal = file;
            lobby = waiting;
            checkpointWeek = pauseAt;
            server = new SessionServer(core.last.length, "2", route, file ? restore : null);
            server.onDrop = function(slot:int):void { ready[slot] = false; };
        }
        public function invitation(slot:int):String { return server.invitation(slot); }

        private function digest(value:String):uint {
            for (var i:int=0; i<value.length; ++i) hash = uint(33 * Number(hash) + value.charCodeAt(i));
            return hash;
        }
        private function fingerprint():String {
            var bytes:ByteArray = core.game ? core.game.serialize() : new ByteArray();
            var value:uint = 5381;
            bytes.position = 0;
            while (bytes.bytesAvailable) value = uint(33 * Number(value) + bytes.readUnsignedByte());
            return [core.phase,core.revision,core.round,core.owner,core.seed,core.ai,value].join(":");
        }
        private function append(line:String):void {
            if (tape) line += " " + tape.finish();
            if ((journal.exists ? journal.size : 0) + line.length + 12 > 8388608)
                throw new Error("journal full");
            var stream:FileStream = new FileStream();
            stream.open(journal, FileMode.APPEND);
            try { stream.writeUTFBytes(line + " " + digest(line) + "\n"); }
            finally { stream.close(); }
        }
        private function restore(keys:Array):void {
            if (!journal.exists) {
                if (tape) append("gaz3 "+core.game.level+" "+keys.join(" ")+" "+fingerprint());
                else append("gaz2 " + core.seed + " " + keys.join(" "));
                return;
            }
            if (journal.size > 8388608) throw new Error("oversized match journal");
            var stream:FileStream = new FileStream();
            stream.open(journal, FileMode.READ);
            var lines:Array;
            try { lines = stream.readUTFBytes(stream.bytesAvailable).split("\n"); }
            finally { stream.close(); }
            if (lines.pop() !== "" || !lines.length) throw new Error("incomplete journal");
            for (var i:int=0; i<lines.length; ++i) {
                var fields:Array = lines[i].split(" ");
                var check:String = fields.pop();
                if (String(digest(fields.join(" "))) != check) throw new Error("damaged journal");
                if (tape) {
                    var batch:String = fields.pop();
                    if (i == 0) {
                        tape.finish();
                        if (fields.pop() !== fingerprint()) throw new Error("initial state mismatch");
                    } else tape.load(batch);
                }
                if (i == 0) {
                    if (fields.length != keys.length+2 || fields[0] != (tape ? "gaz3" : "gaz2") ||
                        fields[1] != String(tape ? core.game.level : core.seed))
                        throw new Error("different game setup");
                    for (var j:int=0; j<keys.length; ++j) {
                        if (!/^[a-f0-9]{48}$/.test(fields[j+2])) throw new Error("invalid credential");
                        keys[j] = fields[j+2];
                    }
                } else {
                    if (fields.length != 6 || core.submit(int(fields[0]),int(fields[1]),int(fields[2]),
                        fields[3],fields[4]) != "ok" || fingerprint() !== fields[5])
                        throw new Error("divergent replay at " + i);
                    if (tape) tape.finish();
                }
            }
            trace("RECOVERED", core.revision, fingerprint());
        }

        private function route(slot:int, parts:Array):String {
            if (stopped) return null;
            var result:String = "state";
            if (lobby) {
                if (parts.length != 3) return null;
                if (parts[2] == "ready") ready[slot] = !ready[slot];
                else if (parts[2] != "ping" && parts[2] != "start") return null;
                var state:Array = ["2","lobby",slot,core.game.level];
                var allReady:Boolean = true;
                for (var i:int=0; i<core.last.length;++i) {
                    var status:int = server.connected(i) ? (ready[i] ? 2 : 1) : 0;
                    state.push(status);
                    if (status != 2) allReady = false;
                }
                if (parts[2] != "start" || slot != 0 || !allReady) return state.join(" ");
                lobby = false;
                parts = ["","","ping"];
            }
            if (parts.length == 5 && parts[2] == "page" && parts[3] === String(core.revision) &&
                slot == core.owner && /^(0|[1-9][0-9]{0,2})$/.test(parts[4])) {
                if (snapshotRevision != core.revision) {
                    snapshot = core.presentation(slot);
                    snapshotRevision = core.revision;
                }
                var offset:int = int(parts[4])*220;
                if (offset >= snapshot.length) return null;
                return "2 page "+(offset+220 < snapshot.length ? "more " : "end ")+snapshot.substr(offset,220);
            }
            if (parts.length == 6 && /^[a-z]{1,20}$/.test(parts[2]) &&
                /^[1-9][0-9]{0,8}$/.test(parts[3]) && /^(0|[1-9][0-9]{0,8})$/.test(parts[4]) &&
                (parts[2] == "company" ? /^[A-Za-z0-9][A-Za-z0-9_-]{0,23}$/.test(parts[5]) :
                /^(0|[1-9][0-9]{0,11})$/.test(parts[5]))) {
                if (paused) return null;
                try {
                    result = core.submit(slot,int(parts[3]),int(parts[4]),parts[2],parts[5]);
                    if (result == "ok") {
                        if (journal) append([slot,parts[3],parts[4],parts[2],parts[5],fingerprint()].join(" "));
                        if (checkpointWeek && core.round == checkpointWeek && core.phase == "PlayerTurn")
                            paused = true;
                    }
                } catch (err:Error) {
                    stopped = true;
                    trace("HALTED",err.getStackTrace());
                    return null;
                }
            } else if (parts.length != 3 || parts[2] != "ping") return null;
            var v:Array = core.view(slot);
            if (paused) v = v.slice(0,5).concat(["Pause"]);
            return "2 " + result + " " + v.join(" ");
        }
    }
}
