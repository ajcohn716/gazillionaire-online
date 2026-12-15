package {
    import flash.filesystem.File;

    public final class MarketServer {
        private var server:SessionServer;
        private var authority:MarketAuthority;

        public function MarketServer(core:MarketAuthority, players:int, file:File = null) {
            authority = core;
            server = new SessionServer(players, "1", dispatch, function(keys:Array):void {
                if (file) core.attach(new MarketCheckpoint(file, keys));
            });
        }

        public function invitation(slot:int):String { return server.invitation(slot); }

        private function dispatch(slot:int, parts:Array):String {
            var status:String = "state";
            if (parts.length == 6 && /^(buy|sell)$/.test(parts[2]) &&
                       /^[1-9][0-9]{0,8}$/.test(parts[3]) &&
                       /^(0|[1-9][0-9]{0,8})$/.test(parts[4]) &&
                       /^(0|[1-9][0-9]?)$/.test(parts[5])) {
                status = authority.submit(slot, int(parts[3]), int(parts[4]), parts[2], int(parts[5]));
            } else if (parts.length != 3 || parts[2] != "ping") return null;
            return "1 " + status + " " + authority.view(slot).join(" ");
        }
    }
}
