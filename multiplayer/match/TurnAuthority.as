package {
    // The loaded game owns the Flex controls, scheduler and all gameplay.
    // No reflection from wire data. An unknown screen has no legal action.
    public final class TurnAuthority {
        private var a:Object;
        public var revision:int;
        public var last:Array = [0, 0];
        public var winner:int = -1;
        public var finalRound:int;
        public var seed:uint;
        public var draws:int;
        public var finished:Boolean;
        public var decisions:int;
        public var trades:int;
        private var busy:Boolean;

        public function TurnAuthority(app:Object, fixtureSeed:uint = 0, level:int = 2, players:int = 2) {
            a = app;
            a.sound_enabled = false;
            seed = fixtureSeed;
            if ("matchControlled" in a) a.matchControlled = true;
            if (seed) a.matchDraws(draw);
            switch (level) {
                case 2: a.__frm_Level_button_novice_click(null); break;
                case 3: a.__frm_Level_button_beginner_click(null); break;
                case 4: a.__frm_Level_button_intermediate_click(null); break;
                case 5: a.__frm_Level_button_expert_click(null); break;
                case 6: a.__frm_Level_button_master_click(null); break;
                default: throw new Error("unsupported level");
            }
            settle();
            if (players < 2 || players > 6) throw new Error("unsupported seat count");
            a.frm_HowManyPlayers_setNumPlayers(players);
            while (last.length < players) last.push(0);
            settle();
        }

        public function presentation(slot:int):String {
            if (finished || slot != owner) return "";
            return ScreenView.encode(a,phase);
        }

        private function draw():Number {
            ++draws;
            seed = uint(1664525 * Number(seed) + 1013904223);
            return Number(seed) / 4294967296;
        }

        public function get game():Object { return a.g; }
        public function get owner():int { return finished ? -1 : game.player; }
        public function get round():int { return finished ? finalRound : game.turn; }
        public function get ai():int { return "matchAI" in a ? a.matchAI() : 0; }

        // ViewStack show handlers can synchronously select another screen.
        // Take the game's skip-animation path before exposing a new revision.
        private function settle():void {
            for (var i:int = 0; i < 20; ++i) {
                var screen:Object = a.mainCanvas.selectedChild;
                a.mainCanvas.validateNow();
                a.popup_stack.validateNow();
                if (screen !== a.mainCanvas.selectedChild) continue;
                if (screen === a.frm_Travel1) {
                    a.frm_Travel1_fast();
                    continue;
                }
                return;
            }
            throw new Error("Unsettled transition");
        }

        public function get phase():String {
            if (finished) return "Done";
            if (a.popup.visible) return String(a.popup_stack.selectedChild.id).substr(4);
            var current:Object = a.mainCanvas.selectedChild;
            if (current === a.frm_Planets && a.frm_Planets2.visible) return "Planets2";
            if (current === a.frm_ChooseShip) {
                if (a.frm_ChooseShip3.visible) return "Finance";
                if (a.frm_ChooseShip2.visible) return "Confirm";
            }
            if (current === a.frm_Travel2) {
                var vertical:Boolean = a.frm_Travel2_layout.selectedChild === a.frm_Travel2_layout_vertical;
                var prefix:String = vertical ? "frm_Travel2_vertical_button_" : "frm_Travel2_horizontal_button_";
                if (a[prefix + "yes"].visible && a[prefix + "no"].visible) return "Choice";
                if (!a[prefix + "ok"].visible) return "Blocked";
            }
            return String(current.id).substr(4);
        }

        public function view(slot:int):Array {
            var result:Array = [revision, owner, round, winner, last[slot]];
            if (finished || slot != owner) return result.concat([finished ? "Done" : "Wait"]);
            var p:Object = game.p[slot];
            result.push(phase, p.planet, p.cash, p.cargoTons, p.quickBuy ? 1 : 0);
            if (phase == "Market") {
                var offers:Array = [];
                for (var i:int = 0; i < 18; ++i) {
                    var j:int = int(i / 6), k:int = i % 6;
                    var qty:int = game.comA[p.planet][j][k];
                    var held:int = p.comS[j][k];
                    if (!qty && !held) continue;
                    var dest:int = 0;
                    for (var d:int = 1; d < 7; d++)
                        if (game.comR[d][j][k] < game.comR[dest][j][k]) dest = d;
                    offers.push(i.toString(36) + dest + int(game.comP[p.planet][j][k]).toString(36)
                        + ":" + qty.toString(36) + ":" + held.toString(36));
                }
                result.push(offers.join(","));
            }
            if (phase == "MainMenu") result.push(p.fuel, p.fuelCapacity, game.fuelCost[p.planet],
                p.zinnLoan, p.crewWagesOwed, p.passengers, p.passFlag ? 1 : 0);
            if (phase == "YesNoNew") result.push(a.mainCanvas.selectedChild.id);
            if (phase == "Choice") result.push(a.frame_globals[1]);
            return result;
        }

        public function submit(slot:int, id:int, expected:int, action:String, value:*):String {
            if (busy || finished) return "phase";
            if (slot != owner) return "turn";
            if (id <= last[slot]) return "duplicate";
            if (expected != revision) return "stale";
            var name:String = "";
            if (action == "company") {
                if (!/^[A-Za-z0-9][A-Za-z0-9_-]{0,23}$/.test(String(value))) return "invalid";
                name = String(value).replace(/_/g," ");
            }
            var arg:Number = name ? 0 : Number(value);
            if (!isFinite(arg) || arg != Math.floor(arg) || arg > (action == "amount" ? 100000000000 : 999999999))
                return "invalid";
            if (arg < 0 || (arg != 0 && action != "ship" && action != "travel" &&
                action != "trade" && action != "amount" && action != "control" &&
                action != "chart" && action != "planet" && action != "replace" && action != "select" && action != "store" && action != "target")) return "invalid";
            busy = true;
            try {
                var before:String = phase;
                if (!dispatch(before, action, arg, name)) return "illegal";
                settle();
                last[slot] = id;
                ++revision;
                if (game && game.winner >= 0 && winner < 0) winner = game.winner;
                if (a.mainCanvas.selectedChild === a.frm_NewOrContinue) finished = true;
                trace("step",revision,round,slot,before,action,arg,phase,ai,draws,winner);
            } finally { busy = false; }
            return "ok";
        }

        private function dispatch(screen:String, action:String, n:Number, name:String):Boolean {
            var next:Boolean = action == "next";
            var p:Object = game.p[owner];
            if (action == "control") return ControlCatalog.apply(a,screen,n);
            // Scripted aliases must satisfy the same visibility gates as buttons.
            if (screen == "MainMenu") {
                var key:String = action == "market" ? "marketplace" : action;
                if (action != "depart" && ["marketplace","passengers","crew","fuel","zinn"].indexOf(key) == -1)
                    return false;
                var button:String = action == "depart" ? "leave_planet" : "button_"+key;
                if (!ControlCatalog.available(a,"frm_MainMenu_"+button)) return false;
            }
            switch (screen) {
                case "Planets":
                    if (action == "planet" && n <= 6) a.frm_Planets_select_planet(n);
                    else if (action == "randomize") a.frm_Planets_randomize();
                    else if (next) a.frm_Planets_continue();
                    else return false;
                    break;
                case "Planets2":
                    if (action != "replace" || n > 7) return false;
                    a.frm_Planets2_set_planet(n); break;
                case "Opponents":
                    if (!next) return false;
                    a.frm_Opponents_continue(); break;
                case "NotesNew":
                    if ((!next && !name) || a.mainCanvas.selectedChild !== a.frm_ChooseShip) return false;
                    if (name) a.frm_NotesNew_notes.text = name;
                    a.doNotes(); break;
                case "ChooseShip":
                    if (action != "ship" || n < 1 || n > 12 || !a["frm_ChooseShip_ship_" + n].visible) return false;
                    a.frm_ChooseShip_choose_ship(n); break;
                case "Confirm":
                    if (action == "yes") a.frm_ChooseShip2_confirm_selection();
                    else if (action == "no") a.__frm_ChooseShip2_no_click(null);
                    else return false;
                    break;
                case "Finance":
                    if (!next) return false;
                    a.frm_ChooseShip3_continue(); break;
                case "PlayerTurn":
                    if (!next) return false;
                    a.frm_PlayerTurn_continue(); break;
                case "PlayerTurn2":
                    if (!next) return false;
                    a.frm_PlayerTurn2_continue(); break;
                case "Travel4":
                    if (!next) return false;
                    a.frm_Travel4_ok(); break;
                case "Travel5":
                    if (!next) return false;
                    a.frm_Travel5_ok(); break;
                case "Travel6":
                    if (!next) return false;
                    a.frm_Tutorial_enter(); break;
                case "Graph":
                    if (!next) return false;
                    a.__frm_Graph_button_continue_click(null); break;
                case "MainMenu":
                    if (action == "market") a.frm_MainMenu_marketplace();
                    else if (action == "depart") a.__frm_MainMenu_leave_planet_click(null);
                    else if (action == "passengers") a.frm_MainMenu_passengers();
                    else if (action == "zinn") a.frm_MainMenu_zinn();
                    else if (action == "crew") a.frm_MainMenu_crew();
                    else if (action == "fuel") a.frm_MainMenu_fuel();
                    else return false;
                    break;
                case "Bankrupt1":
                    if (!next) return false;
                    a.__frm_Bankrupt1_button_continue_click(null); break;
                case "Bankrupt2":
                    if (!next) return false;
                    finalRound = game.turn;
                    a.frm_Bankrupt2_continue(); break;
                case "Passengers":
                    if (action == "collect" && !p.passFlag) a.frm_Passengers_pick_up();
                    else if (action == "back") a.__frm_Passengers_button_continue_click(null);
                    else return false;
                    break;
                case "Employee":
                    if (action == "pay" && p.cash >= p.crewWagesOwed && p.crewWagesOwed > 0) a.frm_Employee_pay();
                    else if (action == "back") a.__frm_Employee_button_continue_click(null);
                    else return false;
                    break;
                case "ZinnLoan":
                    if (action == "repay" && p.cash > 0 && p.zinnLoan > 0) a.frm_ZinnLoan_repay_max();
                    else if (action == "back") a.frm_ZinnLoan_exit();
                    else return false;
                    break;
                case "Warehouse":
                    if (action != "store" || n >= 18 || a.frame_globals[75+n] < 0) return false;
                    a.frm_Warehouse_take_store(n); break;
                case "Supply":
                    if (action != "target" || n > 6) return false;
                    a.frm_Supply_select(n); break;
                case "Market":
                    if (action == "back") a.__frm_Market_button_continue_click(null);
                    else if (action == "quick") a.frm_Market_quick();
                    else if (action == "select" && !p.quickBuy && n < 18 && a.frame_globals[111+n] >= 0)
                        a.frm_Market_buy_sell(n);
                    else if (action == "trade" && n < 18 && p.quickBuy) {
                        var row:int = a.frame_globals.indexOf(n,111) - 111;
                        if (row < 0 || row >= 18) return false;
                        var old:Number = p.cargoTons;
                        a.frm_Market_buy_sell(row);
                        if (old != p.cargoTons) ++trades;
                    } else return false;
                    break;
                case "Fuel":
                    if (action == "buy") a.frm_Fuel_buy();
                    else if (action == "back") a.__frm_Fuel_button_continue_click(null);
                    else return false;
                    break;
                case "DistanceChart":
                    if (action != "chart" || n > 6) return false;
                    a.frm_DistanceChart_choose_planet(n); break;
                case "LeavePlanet":
                    if (action != "travel" || n > 6 || n == p.planet) return false;
                    a.frm_LeavePlanet_select_planet(n); break;
                case "Auction":
                    if (!next) return false;
                    a.frm_Auction_ok(); break;
                case "AmountNew":
                    if (action == "cancel" && a.frm_AmountNew_button_x.visible) {
                        a.__frm_AmountNew_button_x_click(null); break;
                    }
                    if (action != "amount" || n > 100000000000) return false;
                    a.frm_AmountNew_amount.text = String(n);
                    a.doAmount(); break;
                case "HelpNew":
                    if (!next || !a.frm_HelpNew_button_x.visible) return false;
                    a.__frm_HelpNew_button_x_click(null); break;
                case "YesNoNew":
                    if (action == "cancel" && ControlCatalog.available(a,"frm_YesNoNew_button_x"))
                        a.__frm_YesNoNew_button_x_click(null);
                    else if (action == "yes") a.doYesNo_yes();
                    else if (action == "no") a.doYesNo_no();
                    else return false;
                    break;
                case "Choice":
                    if (action == "yes") a.frm_Travel2_yes();
                    else if (action == "no") a.frm_Travel2_no();
                    else return false;
                    ++decisions; break;
                case "Travel2":
                    if (!next) return false;
                    a.frm_Travel2_ok(); break;
                case "Travel3":
                    if (!next || !a.frm_Travel3_button_ok.visible) return false;
                    a.frm_Travel3_load(); break;
                case "WinGame":
                    if (!next) return false;
                    a.__frm_WinGame_button_continue_click(null); break;
                case "WinGame2":
                    if (!next) return false;
                    a.__frm_WinGame2_button_ok_click(null); break;
                case "WinGame3":
                    finalRound = game.turn;
                    if (action == "yes" && a.frm_WinGame3_button_yes.visible) a.frm_WinGame3_yes();
                    else if (action == "no" && a.frm_WinGame3_button_no.visible) a.frm_WinGame3_no();
                    else if (next && a.frm_WinGame3_button_ok.visible) a.frm_WinGame3_ok();
                    else return false;
                    break;
                default: return false;
            }
            return true;
        }
    }
}
