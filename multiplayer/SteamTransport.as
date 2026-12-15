package {
    // The Linux sidecar owns lobby and peer authentication. Only connect to
    // a port reported by our locally launched child, never a remote address.
    public final class SteamTransport implements GameTransport {
        private var ipc:TcpTransport;

        public function SteamTransport(sidecarPort:int) {
            if (sidecarPort < 1024 || sidecarPort > 65535) throw new ArgumentError("IPC port");
            ipc = new TcpTransport("127.0.0.1", sidecarPort);
        }

        public function open(onOpen:Function, onFrame:Function, onClosed:Function):void {
            ipc.open(onOpen, onFrame, onClosed);
        }

        public function send(frame:String):void { ipc.send(frame); }
        public function close():void { ipc.close(); }
    }
}
