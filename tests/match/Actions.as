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
            while (core.phase != "MainMenu" && core.revision < 20) {
                var cmd:Array = policy[core.owner].choose(core.view(core.owner)).split(" ");
                act(cmd[0],int(cmd[1]));
            }
            var p:Object = core.game.p[0];
            var cash:Number = p.cash;
            assertState(core.submit(1,1,core.revision,"control",0) == "turn");
            assertState(core.submit(0,20,core.revision-1,"control",0) == "stale");
            assertState(core.submit(0,20,core.revision,"control",999) == "illegal");
            press("bank");
            press("deposit");
            press("upper");
            var preset:Array = JSON.parse(decodeURIComponent(core.presentation(0))) as Array;
            assertState(int(preset[3]) == cash && p.cash == cash && !p.savings);
            act("amount",100);
            assertState(p.savings == 100 && p.cash == cash-100);
            press("withdraw_max");
            assertState(p.savings == 0 && p.cash == cash);
            press("continue");
            press("loan");
            press("borrow");
            act("amount",200);
            assertState(p.loan == 200 && p.cash == cash+200);
            press("repay_max");
            assertState(p.loan == 0 && p.cash == cash);
            press("continue");
            press("marketplace");
            act("select",0);
            press("buy");
            act("amount",1);
            assertState(p.cargoTons == 1 && p.cash < cash);
            press("warehouse");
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
            act("target",1);
            assertState(p.supplyPlanet != p.planet);
            press("continue");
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
            press("money"); press("graph"); act("next"); press("continue");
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
            act("control",3);
            press("place_ad");
            assertState(p.advertInvestedP == p.advertFixP && p.cash+p.advertInvestedC+p.advertInvestedP == cash);
            press("continue");
            assertState(core.phase=="MainMenu");
            trace("PASS finance, partial trade, warehouse, supply and fares",core.revision);
        }
    }
}
