package {
    import flash.events.*;
    import flash.net.*;
    import flash.utils.*;
    import flash.crypto.generateRandomBytes;

    public final class SessionServer {
        private var listener:ServerSocket = new ServerSocket();
        private var peers:Dictionary = new Dictionary();
        private var monitor:Timer = new Timer(1000);
        private var handler:Function;
        public var onDrop:Function;
        private var protocol:String;
        private var count:int;
        private var keys:Array = [];
        private var session:String;
        private var slots:Array = [];

        public function SessionServer(players:int, version:String, routeFrame:Function, restore:Function) {
            protocol = version;
            handler = routeFrame;
            session = token();
            for (var i:int = 0; i < players; i++) keys.push(token());
            if (restore != null) {
                var credentials:Array = [session].concat(keys);
                restore(credentials);
                session = credentials[0];
                keys = credentials.slice(1);
            }
            listener.addEventListener(ServerSocketConnectEvent.CONNECT, accept);
            listener.bind(0, "127.0.0.1");
            listener.listen(8);
            monitor.addEventListener(TimerEvent.TIMER, expire);
            monitor.start();
        }

        public function connected(slot:int):Boolean { return slots[slot] != null; }
        public function shutdown():void {
            monitor.stop();
            listener.close();
            for (var key:Object in peers) drop(Socket(key));
        }

        private function token():String {
            var bytes:ByteArray = generateRandomBytes(24);
            var s:String = "";
            while (bytes.bytesAvailable) s += ("0" + bytes.readUnsignedByte().toString(16)).substr(-2);
            return s;
        }

        // Trusted local code receives only the requested slot's credential.
        public function invitation(slot:int):String {
            return listener.localPort + " " + session + " " + keys[slot];
        }

        private function accept(e:ServerSocketConnectEvent):void {
            var socket:Socket = e.socket;
            if (count >= 8) { socket.close(); return; }
            ++count;
            peers[socket] = {slot:-1, size:0, seen:getTimer(), start:getTimer(), requests:0};
            socket.addEventListener(ProgressEvent.SOCKET_DATA, read);
            socket.addEventListener(Event.CLOSE, closed);
            socket.addEventListener(IOErrorEvent.IO_ERROR, closed);
        }

        private function expire(e:TimerEvent):void {
            for (var key:Object in peers) {
                var peer:Object = peers[key];
                if (int(getTimer() - peer.seen) > (peer.slot < 0 ? 5000 : 30000)) drop(Socket(key));
            }
        }

        private function closed(e:Event):void { drop(Socket(e.target)); }
        private function drop(s:Socket):void {
            if (!peers[s]) return;
            var slot:int = peers[s].slot;
            if (slot >= 0 && slots[slot] === s) {
                slots[slot] = null;
                if (onDrop != null) onDrop(slot);
            }
            delete peers[s];
            --count;
            if (s.connected) s.close();
        }

        private function read(e:ProgressEvent):void {
            var s:Socket = Socket(e.target);
            var peer:Object = peers[s];
            if (!peer) return;
            try {
                if (s.bytesAvailable > 8192) { drop(s); return; }
                while (s.bytesAvailable) {
                    if (!peer.size) {
                        if (s.bytesAvailable < 2) return;
                        peer.size = s.readUnsignedShort();
                        if (!peer.size || peer.size > 256) { drop(s); return; }
                    }
                    if (s.bytesAvailable < peer.size) return;
                    if (int(getTimer() - peer.start) >= 1000) {
                        peer.start = getTimer();
                        peer.requests = 0;
                    }
                    if (++peer.requests > (protocol == "1" ? 24 : 128) || s.bytesPending > 4096) {
                        trace("Socket limit", peer.slot, peer.requests, s.bytesPending);
                        drop(s); return;
                    }
                    var frame:String = "";
                    while (peer.size > 0) {
                        var c:int = s.readUnsignedByte();
                        if (c < 32 || c > 126) { drop(s); return; }
                        frame += String.fromCharCode(c);
                        --peer.size;
                    }
                    var reply:String = route(s, peer, frame);
                    if (!reply || reply.length > 256) { trace("Rejected frame",peer.slot); drop(s); return; }
                    peer.seen = getTimer();
                    s.writeShort(reply.length);
                    s.writeUTFBytes(reply);
                    s.flush();
                }
            } catch (err:Error) { drop(s); }
        }

        private function route(s:Socket, peer:Object, frame:String):String {
            var parts:Array = frame.split(" ");
            if (parts[0] !== protocol || parts[1] !== session) return null;
            if (peer.slot == -1) {
                if (parts.length != 4 || parts[2] != "hello") return null;
                var slot:int = keys.indexOf(parts[3]);
                if (slot < 0 || slots[slot]) return null;
                slots[slot] = s;
                peer.slot = slot;
                parts = ["", "", "ping"];
            }
            return handler(peer.slot, parts);
        }
    }
}
