package {
    public final class Actions {
        private var core:TurnAuthority;
        private var policy:Array = [new Strategy(),new Strategy()];
        public function Actions(authority:TurnAuthority) { core = authority; }
        private function act(command:String, value:int=0):void {
            var result:String = core.submit(core.owner,core.revision+1,core.revision,command,value);
            if (result != "ok") throw new Error([core.phase,command,value,result].join(" "));
        }
        private function press(name:String):void {
            var id:int = ControlCatalog.controls(core.phase).indexOf("frm_"+core.phase+"_button_"+name);
            if (id < 0) throw new Error("unknown control " + core.phase + " " + name);
            act("control",id);
        }
        private function assertState(valid:Boolean):void {
            if (!valid) throw new Error("unexpected state at " + core.revision + " " + core.phase);
        }
        public function run():void {
            var before:Array = core.game.planetIndex.slice(0,7);
            assertState(core.submit(0,1,0,"planet",7) == "illegal");
            act("planet",6);
            assertState(core.phase == "Planets2" && core.submit(0,2,1,"next",0) == "illegal");
            var options:Array = JSON.parse(decodeURIComponent(core.presentation(0)))[2];
            assertState(options.length == 8 && core.submit(0,2,1,"replace",8) == "illegal");
            act("replace",1);
            assertState(core.phase == "Planets" && before.indexOf(core.game.planetIndex[6]) == -1);
            for (var index:int=0;index<7;index++) {
                var saved:int = core.game.planetIndex[index];
                act("planet",index);
                act("replace",0);
                assertState(core.game.planetIndex[index] == saved);
            }
            for (index=2;index<=7;index++) {
                // Replacement labels depend on the retail RNG. The available
                // planet IDs are the sorted complement of the current system.
                var available:Array = [];
                for (var body:int=0;body<14;body++)
                    if (core.game.planetIndex.slice(0,7).indexOf(body) < 0) available.push(body);
                act("planet",6);
                act("replace",index);
                assertState(core.phase == "Planets" && core.game.planetIndex[6] == available[index-1]);
            }
            var reviewed:Boolean;
            while (core.phase != "MainMenu" && core.revision < 94) {
                if (core.phase == "ChooseShip" && !reviewed) {
                    reviewed = true;
                    for each (var ship:Array in JSON.parse(decodeURIComponent(core.presentation(0)))[2]) {
                        if (ship[1] != "ship") continue;
                        act("ship",ship[2]);
                        act("no");
                        assertState(core.phase == "ChooseShip");
                    }
                }
                var cmd:Array = policy[core.owner].choose(core.view(core.owner)).split(" ");
                act(cmd[0],int(cmd[1]));
            }
            var p:Object = core.game.p[0];
            var cash:Number = p.cash;
            assertState(core.submit(1,1,core.revision,"control",0) == "turn");
            assertState(core.submit(0,core.revision+1,core.revision-1,"control",0) == "stale");
            assertState(core.submit(0,core.revision+1,core.revision,"control",999) == "illegal");
            press("bank");
            press("deposit");
            press("lower"); press("middle"); press("upper");
            var preset:Array = JSON.parse(decodeURIComponent(core.presentation(0))) as Array;
            assertState(int(preset[3]) == cash && p.cash == cash && !p.savings);
            act("amount",100);
            assertState(p.savings == 100 && p.cash == cash-100);
            press("withdraw_max");
            assertState(p.savings == 0 && p.cash == cash);
            press("deposit_max");
            press("withdraw"); act("amount",1);
            press("withdraw_max");
            assertState(!p.savings && p.cash == cash);
            press("continue");
            press("loan");
            press("borrow");
            act("amount",200);
            assertState(p.loan == 200 && p.cash == cash+200);
            press("repay_max");
            assertState(p.loan == 0 && p.cash == cash);
            press("borrow_max");
            press("repay"); act("amount",1);
            press("repay_max");
            assertState(!p.loan && p.cash == cash);
            press("continue");
            press("marketplace");
            press("view_all");
            for (index=0;index<18;index++) act("select",index);
            press("view_cargo"); press("view_available");
            assertState(p.cash == cash && !p.cargoTons);
            act("select",0);
            press("buy");
            act("amount",1);
            assertState(p.cargoTons == 1 && p.cash < cash);
            var purchase:Number = p.cash;
            press("warehouse");
            press("view_all");
            for (index=0;index<18;index++) act("store",index);
            press("view_cargo"); press("view_available");
            assertState(p.cash == purchase && p.cargoTons == 1);
            act("store",0);
            press("store");
            act("amount",1);
            assertState(p.cargoTons == 0 && p.warehouseT[p.planet] == 1);
            act("store",0);
            press("take");
            act("amount",1);
            assertState(p.cargoTons == 1 && p.warehouseT[p.planet] == 0);
            press("market");
            act("select",0);
            press("sell");
            act("amount",1);
            assertState(p.cargoTons == 0 && p.cash == cash);
            press("supply");
            press("view_all");
            assertState(JSON.parse(decodeURIComponent(core.presentation(0)))[1].split("\n").length == 20);
            press("view_cargo");
            assertState(JSON.parse(decodeURIComponent(core.presentation(0)))[1].split("\n").length == 2);
            press("view_available");
            for (index=6;index>=0;--index) {
                act("target",index);
                assertState(index ? p.supplyPlanet != p.planet : p.supplyPlanet == -1);
            }
            act("target",1);
            assertState(p.supplyPlanet != p.planet);
            press("continue");
            press("warehouse"); press("other"); act("next");
            press("quick"); press("quick"); press("supply");
            press("warehouse"); press("continue");
            press("supply"); press("market"); press("continue");
            press("passengers");
            press("set_price");
            act("amount",1200);
            assertState(p.passTicketPrice == 1200);
            press("continue");
            press("options");
            assertState(core.phase=="File" && ControlCatalog.controls("File").length == 2);
            press("shortcuts");
            var names:Array = ["buy","warehouse","deposit","bank","borrow","passengers","ad",
                "crew","tax","insurance","fuel","journey","explore"];
            var flags:Array = ["Buy","Warehouse","Deposit","Bank","Loan","Passengers","Advertising",
                "Crew","Tax","Insurance","Fuel","Travel","Explore"];
            var initial:Array = [];
            for (var j:int=0;j<flags.length;++j) {
                var field:String = "quick"+flags[j];
                initial.push(p[field]);
                press(names[j]);
                assertState(p[field] !== initial[j]);
                press(names[j]);
                assertState(p[field] === initial[j]);
            }
            press("all");
            for each (var flag:String in flags) assertState(p["quick"+flag] === !initial[1]);
            press("all");
            for (j=0;j<flags.length;++j) if (p["quick"+flags[j]] !== initial[j]) press(names[j]);
            press("continue"); press("continue");
            act("depart");
            press("distance");
            for (j=0;j<7;++j) act("chart",j);
            press("facility"); press("distance"); press("continue");
            press("mainmenu");
            assertState(core.phase=="MainMenu" && p.cash == cash);
            press("money"); press("shipinfo");
            for (index=0;index<8;index++) {
                act("control",index);
                act("next");
                assertState(core.phase == "ShipInfo");
            }
            press("continue"); press("graph"); act("next"); press("continue");
            press("explore");
            press("news"); press("continue");
            press("time"); press("continue");
            press("history"); press("continue");
            press("continue");
            press("explore"); press("weather"); press("return");
            press("bank"); press("deposit"); act("cancel");
            assertState(p.cash == cash && !p.savings);
            press("continue");
            press("tax"); press("pay"); act("next"); press("continue");
            press("stock"); press("buy"); act("amount",1); act("next");
            assertState(p.share[p.planet] == 1 && p.cash < cash);
            press("sell"); act("amount",1); act("next");
            assertState(!p.share[p.planet]);
            press("show_next"); press("show_all"); press("show_shares"); act("next"); press("continue");
            press("insure"); cash = p.cash; press("buy");
            assertState(p.insurance && p.cash == cash - p.insuranceCost);
            press("continue");
            press("ad");
            cash = p.cash + p.advertInvestedC + p.advertInvestedP;
            for (index=3;index<=9;index++) act("control",index);
            act("control",10);
            for (index=11;index<=17;index++) act("control",index);
            act("control",11);
            act("control",2);
            act("control",3);
            press("place_ad");
            assertState(p.advertInvestedP == p.advertFixP && p.cash+p.advertInvestedC+p.advertInvestedP == cash);
            press("continue");
            assertState(core.phase=="MainMenu");
            press("zinn"); press("repay");
            if (core.phase == "HelpNew") act("next");
            else act("cancel");
            press("continue");
            press("explore"); press("special"); press("continue");
            press("continue");
            trace("PASS finance, partial trade, warehouse, supply and fares",core.revision);
        }
    }
}
