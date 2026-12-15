package {
    import flash.filesystem.*;
    import flash.utils.ByteArray;

    // A private deterministic journal restores the game and its Flex continuations
    // through their normal entry points. Never deserialize network objects.
    public final class MatchSession {
        private var core:TurnAuthority;
        private var server:SessionServer;
        private var journal:File;
        private var hash:uint = 5381;
        private var stopped:Boolean;
        private var checkpointWeek:int;
        public var paused:Boolean;

        public function MatchSession(authority:TurnAuthority, file:File, pauseAt:int = 0) {
            core = authority;
            journal = file;
            checkpointWeek = pauseAt;
            server = new SessionServer(2, "2", route, restore);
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
            var stream:FileStream = new FileStream();
            stream.open(journal, FileMode.APPEND);
            try { stream.writeUTFBytes(line + " " + digest(line) + "\n"); }
            finally { stream.close(); }
        }
        private function restore(keys:Array):void {
            if (!journal.exists) {
                append("gaz2 " + core.seed + " " + keys.join(" "));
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
                if (i == 0) {
                    if (fields.length != 5 || fields[0] != "gaz2" || fields[1] != String(core.seed))
                        throw new Error("different game setup");
                    for (var j:int=0; j<3; ++j) {
                        if (!/^[a-f0-9]{48}$/.test(fields[j+2])) throw new Error("invalid credential");
                        keys[j] = fields[j+2];
                    }
                } else {
                    if (fields.length != 6 || core.submit(int(fields[0]),int(fields[1]),int(fields[2]),
                        fields[3],int(fields[4])) != "ok" || fingerprint() !== fields[5])
                        throw new Error("divergent replay at " + i);
                }
            }
            trace("RECOVERED", core.revision, fingerprint());
        }

        private function route(slot:int, parts:Array):String {
            if (stopped) return null;
            var result:String = "state";
            if (parts.length == 6 && /^[a-z]{1,20}$/.test(parts[2]) &&
                /^[1-9][0-9]{0,8}$/.test(parts[3]) && /^(0|[1-9][0-9]{0,8})$/.test(parts[4]) &&
                /^(0|[1-9][0-9]{0,8})$/.test(parts[5])) {
                if (paused) return null;
                try {
                    result = core.submit(slot,int(parts[3]),int(parts[4]),parts[2],int(parts[5]));
                    if (result == "ok") {
                        append([slot,parts[3],parts[4],parts[2],parts[5],fingerprint()].join(" "));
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
