package {

    // One server-created market visit. Never accept a client-supplied player,
    // planet, price, quantity, cash balance or simulation snapshot.
    public final class MarketAuthority {
        private var app:Gazillionaire;
        private var state:GameType;
        private var controls:Array;
        private var owner:int;
        private var revision:int = 0;
        private var last:Array = [];
        private var busy:Boolean = false;

        public function MarketAuthority(game:Gazillionaire) {
            app = game;
            state = app.g;
            owner = state.player;
            controls = app.frame_globals;
        }

        public function view(slot:int):Array {
            var result:Array = [revision, owner];
            if (slot == owner) {
                var p:PlayerType = state.p[slot];
                result.push(p.cash, p.cargoTons);
            }
            return result;
        }

        public function submit(slot:int, id:int, expected:int, action:String, item:int):String {
            if (busy || app.g !== state || controls !== app.frame_globals) return "phase";
            if (slot != owner || slot != state.player) return "turn";
            if (id <= 0 || id <= int(last[slot])) return "duplicate";
            if (expected != revision) return "stale";
            if (item < 0 || item >= 18 || (action != "buy" && action != "sell")) return "invalid";
            var p:PlayerType = state.p[owner];
            if (!p.quickBuy) return "phase";
            var tier:int = int(item / 6), index:int = item % 6;
            if (action == "buy") {
                if (p.cash < state.comP[p.planet][tier][index] ||
                    p.cargoTons >= p.cargoCapacity ||
                    state.comA[p.planet][tier][index] <= 0) return "unavailable";
            } else if (p.comS[tier][index] <= 0) return "unavailable";

            // Use a private candidate for the original synchronous handlers.
            // Only publish it if the handler and grid refresh both succeed.
            busy = true;
            try {
                var candidate:GameType = new GameType();
                candidate.deserialize(state.serialize());
                app.g = candidate;
                app.frm_Market_refresh_grid(0);
                if (controls[111 + item] !== item) return "mapping";
                controls[109] = item;
                if (action == "buy") app.frm_Market_buy();
                else app.frm_Market_sell();
                state = candidate;
                ++revision;
                last[slot] = id;
                return "ok";
            } catch (err:Error) {
                return "handler";
            } finally {
                app.g = state;
                busy = false;
            }
            return "handler";
        }
    }
}
