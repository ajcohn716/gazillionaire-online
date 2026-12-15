package {
    import flash.events.*;
    import flash.net.Socket;
    import flash.utils.Timer;

    public final class TcpTransport implements GameTransport {
        private var address:String;
        private var port:int;
        private var socket:Socket;
        private var received:Function;
        private var disconnected:Function;
        private var remaining:uint;
        private var deadline:Timer = new Timer(10000, 1);

        public function TcpTransport(host:String, number:int) {
            address = host;
            port = number;
            deadline.addEventListener(TimerEvent.TIMER_COMPLETE, failed);
        }

        public function open(onOpen:Function, onFrame:Function, onClosed:Function):void {
            if (socket) throw new Error("already open");
            remaining = 0;
            received = onFrame;
            disconnected = onClosed;
            socket = new Socket();
            socket.addEventListener(Event.CONNECT, function(e:Event):void {
                if (e.target === socket) onOpen();
            });
            socket.addEventListener(ProgressEvent.SOCKET_DATA, read);
            socket.addEventListener(Event.CLOSE, failed);
            socket.addEventListener(IOErrorEvent.IO_ERROR, failed);
            socket.addEventListener(SecurityErrorEvent.SECURITY_ERROR, failed);
            deadline.reset();
            deadline.start();
            try { socket.connect(address, port); }
            catch (err:Error) { close(); }
        }

        public function send(frame:String):void {
            if (!socket || !socket.connected || socket.bytesPending > 4096 ||
                frame.length < 1 || frame.length > 256 || /[^ -~]/.test(frame)) {
                close();
                return;
            }
            try {
                socket.writeShort(frame.length);
                socket.writeUTFBytes(frame);
                socket.flush();
                deadline.reset();
                deadline.start();
            } catch (err:Error) { close(); }
        }

        private function read(event:ProgressEvent):void {
            var source:Socket = Socket(event.target);
            if (source !== socket) return;
            if (source.bytesAvailable > 8192) { close(); return; }
            while (socket === source && source.bytesAvailable) {
                if (!remaining) {
                    if (source.bytesAvailable < 2) return;
                    remaining = source.readUnsignedShort();
                    if (remaining == 0 || remaining > 256) { close(); return; }
                }
                if (source.bytesAvailable < remaining) return;
                var message:String = "";
                while (remaining > 0) {
                    var code:int = source.readUnsignedByte();
                    if (code < 32 || code > 126) { close(); return; }
                    message += String.fromCharCode(code);
                    remaining--;
                }
                deadline.stop();
                received(message);
            }
        }

        private function failed(e:Event):void {
            if (e.target === socket || e.target === deadline) close();
        }

        public function close():void {
            if (!socket) return;
            var previous:Socket = socket;
            socket = null;
            deadline.stop();
            try { previous.close(); } catch (ignored:Error) {}
            disconnected();
        }
    }
}
