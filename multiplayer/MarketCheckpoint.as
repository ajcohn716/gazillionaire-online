package {
    import flash.filesystem.*;
    import flash.utils.ByteArray;

    // Private, trusted server storage only. CRC detects accidental damage.
    public final class MarketCheckpoint {
        private static const VERSION:uint = 0x474D0001;
        private var target:File;
        private var credentials:Array;

        public function MarketCheckpoint(file:File, secrets:Array) {
            target = file;
            credentials = secrets;
        }

        private function checksum(data:ByteArray, length:uint):uint {
            var crc:uint = 0xffffffff;
            for (var i:uint = 0; i < length; ++i) {
                crc ^= data[i];
                for (var j:int = 0; j < 8; ++j)
                    crc = (crc >>> 1) ^ ((crc & 1) ? 0xedb88320 : 0);
            }
            return ~crc;
        }

        public function save(state:GameType, revision:int, last:int):void {
            var bytes:ByteArray = new ByteArray();
            bytes.writeUnsignedInt(VERSION);
            bytes.writeInt(revision);
            bytes.writeInt(last);
            bytes.writeInt(state.player);
            bytes.writeInt(credentials.length);
            for each (var token:String in credentials) bytes.writeUTF(token);
            bytes.writeBytes(state.serialize());
            bytes.writeUnsignedInt(checksum(bytes, bytes.length));
            var temporary:File = target.parent.resolvePath(target.name + ".pending");
            var stream:FileStream = new FileStream();
            stream.open(temporary, FileMode.WRITE);
            try { stream.writeBytes(bytes); }
            finally { stream.close(); }
            temporary.moveTo(target, true);
        }

        public function load():Object {
            if (!target.exists) return null;
            if (target.size < 24 || target.size > 1048576) throw new Error("checkpoint size");
            var stream:FileStream = new FileStream();
            var bytes:ByteArray = new ByteArray();
            stream.open(target, FileMode.READ);
            try { stream.readBytes(bytes); }
            finally { stream.close(); }
            bytes.position = bytes.length - 4;
            if (bytes.readUnsignedInt() != checksum(bytes, bytes.length - 4))
                throw new Error("checkpoint checksum");
            bytes.position = 0;
            if (bytes.readUnsignedInt() != VERSION) throw new Error("checkpoint version");
            var revision:int = bytes.readInt(), last:int = bytes.readInt(), owner:int = bytes.readInt();
            var count:int = bytes.readInt();
            if (revision < 0 || last < revision || count != credentials.length ||
                count < 2 || count > 7 || owner < 0 || owner >= count-1)
                throw new Error("checkpoint metadata");
            var secrets:Array = [];
            for (var i:int = 0; i < count; ++i) {
                var key:String = bytes.readUTF();
                if (!/^[a-f0-9]{48}$/.test(key) || secrets.indexOf(key) != -1)
                    throw new Error("checkpoint credential");
                secrets.push(key);
            }
            var payload:ByteArray = new ByteArray();
            bytes.readBytes(payload, 0, bytes.bytesAvailable - 4);
            var game:GameType = new GameType();
            game.deserialize(payload);
            if (payload.bytesAvailable || game.playerNumberOf != count-1 || game.player != owner ||
                !game.p[owner].quickBuy) throw new Error("checkpoint game");
            for (i = 0; i < count; ++i) credentials[i] = secrets[i];
            return {game:game, revision:revision, last:last};
        }
    }
}
