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
            trace("PASS finance, partial trade, warehouse, supply and fares",core.revision);
        }
    }
}
