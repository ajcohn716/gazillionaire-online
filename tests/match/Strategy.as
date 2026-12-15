package {
    // A scripted player. Uses only the same projected facts as the remote peer.
    public final class Strategy {
        private var turn:int;
        private var used:Object;
        private var destination:int;
        private var ticket:int;
        private var bought:Boolean;
        public function choose(v:Array):String {
            var round:int = int(v[2]), here:int = int(v[6]);
            var cash:Number = Number(v[7]);
            if (turn != round) {
                turn = round;
                used = {};
                destination = (here + 1) % 7;
                bought = false;
            }
            switch (v[5]) {
                case "ChooseShip": return int(v[1]) == 0 ? "ship 10" : "ship 3";
                case "Confirm": return "yes 0";
                case "MainMenu":
                    if (int(v[15]) && !int(v[16]) && !used.passengers) {
                        used.passengers = true;
                        return "passengers 0";
                    }
                    if (int(v[10]) < 15 && !used.fuel && cash > int(v[12])) {
                        ticket = Math.min(int(v[11])-int(v[10]), Math.floor(cash/int(v[12])),20);
                        used.fuel = true;
                        return "fuel 0";
                    }
                    if (!used.market) { used.market = true; return "market 0"; }
                    if (int(v[14]) > 0 && cash >= int(v[14]) && !used.crew) {
                        used.crew = true;
                        return "crew 0";
                    }
                    if (Number(v[13]) > 0 && cash > 0 && !used.zinn && (int(v[8]) || cash > Number(v[13]))) {
                        used.zinn = true;
                        return "zinn 0";
                    }
                    return "depart 0";
                case "Passengers": return once("collect");
                case "ZinnLoan": return once("repay");
                case "Employee": return once("pay");
                case "Fuel": return once("buy");
                case "Market":
                    if (int(v[9]) == 0) return "quick 0";
                    if (bought) return "back 0";
                    var best:Number = 0, item:int = -1;
                    for each (var offer:String in String(v[10]).split(",")) {
                        if (!offer) continue;
                        var parts:Array = offer.split(":");
                        var i:int = parseInt(offer.charAt(0),36);
                        if (parseInt(parts[2],36)) return "trade " + i;
                        var price:int = parseInt(parts[0].substr(2),36);
                        var dest:int = int(offer.charAt(1));
                        var gain:Number = ((i+1)*80-price) * Math.min(100,parseInt(parts[1],36),Math.floor(cash/price));
                        if (dest != here && gain > best) {
                            item = i;
                            best = gain;
                            destination = dest;
                        }
                    }
                    bought = true;
                    return item < 0 ? "back 0" : "trade " + item;
                case "LeavePlanet": return "travel " + destination;
                case "AmountNew":
                    var amount:int = ticket;
                    ticket = 0;
                    return "amount " + amount;
                case "YesNoNew": return v[10] == "frm_LeavePlanet" ? "no 0" : "yes 0";
                case "Choice": case "WinGame3": return "no 0";
                default: return "next 0";
            }
        }
        public static function buttonIndex(actions:Array,command:Array):int {
            var names:Object = {market:"Marketplace", crew:"Crew", fuel:"Fuel",
                zinn:"Zinn", passengers:"Passengers", back:"Continue", collect:"Pick up",
                pay:"Pay", repay:"Repay max", buy:"Buy", quick:"Quick switch"};
            for (var i:int=0;i<actions.length;++i) {
                var entry:Array=actions[i];
                if (entry[1] == "control" && entry[0] === names[command[0]]) return i;
                if (entry[1] == command[0] && (command[0] == "amount" || entry[2] == int(command[1])))
                    return i;
            }
            throw new Error("missing "+command+" "+JSON.stringify(actions));
        }
        private function once(action:String):String {
            if (used[action]) return "back 0";
            used[action] = true;
            return action + " 0";
        }
    }
}
