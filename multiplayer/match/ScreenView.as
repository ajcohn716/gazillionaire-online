package {
    // Build text and action data only from the current player's active panel.
    // The client receives no object references, executable markup or paths.
    public final class ScreenView {
        private static function collect(node:Object, lines:Array):void {
            if (!node || !node.visible || lines.length > 180) return;
            if ("selectedChild" in node) {
                collect(node.selectedChild, lines);
            } else if ("getChildren" in node) {
                for each (var child:Object in node.getChildren()) collect(child, lines);
            } else if ("text" in node && node.text) {
                var s:String = String(node.text).replace(/^\s+|\s+$/g,"");
                if (s.length > 0) lines.push(s);
            }
        }

        public static function encode(a:Object, screen:String):String {
            var g:Object = a.g, p:Object = g.p[g.player];
            var lines:Array = [], actions:Array = [];
            var title:String = screen.replace(/([a-z])([A-Z])/g,"$1 $2");
            var panel:Object = a.popup.visible ? a.popup_stack.selectedChild : a.mainCanvas.selectedChild;
            if (screen == "Finance") panel = a.frm_ChooseShip3;
            if (screen == "Confirm") panel = a.frm_ChooseShip2;
            var plain:Boolean = true;
            var i:int, item:int, t:int, k:int;
            var label:String;
            function add(text:String, op:String, arg:int=0):void { actions.push([text,op,arg]); }
            function planet(index:int):String { return a.currentStrings.getString("planet_"+g.planetIndex[index]); }
            switch (screen) {
                case "Planets":
                    plain = false;
                    lines.push("Choose a planet to see possible replacements.");
                    for (i=0;i<7;++i) add(planet(i),"planet",i);
                    add("Randomize","randomize"); add("Continue","next"); break;
                case "Planets2":
                    plain = false;
                    title = "Replace "+planet(a.frame_globals[0]);
                    for (i=0;i<8;++i) {
                        label = a.currentStrings.getString("planet_"+a.frame_globals[31+i]);
                        lines.push(label+"   "+a.frame_globals[23+i].text);
                        add((i ? "" : "Keep ")+label,"replace",i);
                    }
                    break;
                case "ChooseShip":
                    plain = false;
                    lines.push("Select a ship to review its specifications and financing.");
                    for (i=1;i<=12;++i) if (a["frm_ChooseShip_ship_"+i].visible) add("Ship "+i,"ship",i);
                    break;
                case "Confirm": case "YesNoNew": case "Choice":
                    title = screen == "Choice" ? "Travel event" : "Confirm";
                    add("Yes","yes"); add("No","no");
                    if (screen == "YesNoNew" && ControlCatalog.available(a,"frm_YesNoNew_button_x"))
                        add("Cancel","cancel");
                    break;
                case "NotesNew":
                    title = "Company name"; add("Use default name","next"); add("Name company","company"); break;
                case "AmountNew":
                    title = "Enter amount"; add("Confirm amount","amount"); add("Cancel","cancel"); break;
                case "File":
                    plain = false;
                    title = "Company options";
                    lines.push("Choose Shortcuts to change automated actions for your company.");
                    break;
                case "Quick":
                    title = "Company shortcuts";
                    break;
                case "DistanceChart":
                    for (i=0;i<7;++i) add(planet(i),"chart",i);
                    break;
                case "MainMenu":
                    plain = false;
                    title = planet(p.planet);
                    lines.push("Fuel  "+p.fuel+" / "+p.fuelCapacity+"    •    "+g.fuelCost[p.planet]+" per unit",
                        "Passengers  "+p.passengers+"    •    Wages  "+p.crewWagesOwed,
                        "Savings  "+p.savings+"    •    Loan  "+p.loan+"    •    Zinn  "+p.zinnLoan,
                        "Tax and tariffs  "+(p.tax+p.tariff));
                    add("Leave planet","depart"); break;
                case "LeavePlanet":
                    plain = false;
                    lines.push("Choose your destination from "+planet(p.planet)+".");
                    for (i=0;i<7;++i) if (i!=p.planet) add(planet(i),"travel",i);
                    break;
                case "Market": case "Warehouse":
                    plain = false;
                    var market:Boolean = screen == "Market";
                    lines.push(market ? "Commodity  /  hold  /  available  /  price" : "Commodity  /  hold  /  stored");
                    for (i=0;i<18;++i) {
                        item = a.frame_globals[(market?111:75)+i];
                        if (item < 0) continue;
                        t = int(item/6); k = item%6;
                        label = a.currentStrings.getString("comName_"+t+"_"+k);
                        lines.push((a.frame_globals[market?109:73] == i ? "> " : "") + label+"   "+p.comS[t][k]+"   "+
                            (market ? g.comA[p.planet][t][k]+"   "+g.comP[p.planet][t][k] : p.warehouse[p.planet][t][k]));
                        if (market && p.quickBuy) add((p.comS[t][k]?"Sell ":"Buy ")+label,"trade",item);
                        else add(label,market?"select":"store",i);
                    }
                    break;
                case "Supply":
                    plain = false;
                    var headings:Array = [];
                    for (i=0;i<7;++i) {
                        label = planet(a.frame_globals[i]);
                        headings.push(label);
                        add(i ? "Mark "+label : "Clear target","target",i);
                    }
                    lines.push(headings.join("   "));
                    // Preserve the original grid's filtered order and localized values.
                    for (item=0;item<18;++item) {
                        var base:int = 14+8*item;
                        if (!a.frame_globals[base].visible) continue;
                        var row:Array = [];
                        for (i=0;i<8;++i) row.push(a.frame_globals[base+i].text);
                        lines.push(row.join("   "));
                    }
                    lines.push(p.supplyPlanet < 0 ? "No target" : "Target  "+planet(p.supplyPlanet));
                    break;
                case "WinGame3":
                    if (a.frm_WinGame3_button_ok.visible) add("Finish","next");
                    else {
                        if (a.frm_WinGame3_button_yes.visible) add("Keep playing","yes");
                        if (a.frm_WinGame3_button_no.visible) add("Retire","no");
                    }
                    break;
                case "Graph": case "Opponents": case "Finance": case "PlayerTurn": case "PlayerTurn2":
                case "Bankrupt1": case "Bankrupt2": case "Travel2": case "Travel3": case "Travel4":
                case "Travel5": case "Travel6": case "Auction": case "WinGame": case "WinGame2":
                    add("Continue","next"); break;
            }
            if (plain) collect(panel,lines);
            if (screen == "Travel6") lines.push(a.frm_Travel6_extra_label.text);
            var list:Array = ControlCatalog.controls(screen);
            for (i=0;i<list.length;++i) {
                if (!ControlCatalog.available(a,list[i])) continue;
                label = list[i].substr(("frm_"+screen+"_").length).replace(/^button_|_button$/g,"").replace(/_/g," ");
                label = label.charAt(0).toUpperCase()+label.substr(1);
                add(label,"control",i);
            }
            var page:Array = [title,lines.join("\n").substr(0,6000),actions];
            if (screen == "AmountNew") page.push(a.frm_AmountNew_amount.text);
            return encodeURIComponent(JSON.stringify(page));
        }
    }
}
