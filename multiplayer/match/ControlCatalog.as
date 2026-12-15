package {
    // Explicit offline controls allowed in the match. Entries are stable within
    // one build and scoped by screen. A peer supplies only a numeric index.
    public final class ControlCatalog {
        private static const buttons:Object = {
            MainMenu:"marketplace supply warehouse passengers ad crew tax insure explore stock money bank loan zinn fuel options",
            File:"shortcuts continue",
            Quick:"buy warehouse deposit bank borrow passengers ad crew tax insurance fuel journey explore continue all",
            AmountNew:"lower middle upper",
            Bank:"deposit deposit_max withdraw withdraw_max continue",
            Loan:"borrow borrow_max repay repay_max continue",
            ZinnLoan:"repay repay_max continue",
            Market:"quick_switch buy sell view_available view_cargo view_all supply warehouse continue",
            Warehouse:"quick store take view_available view_cargo view_all other supply market continue",
            Supply:"view_available view_cargo view_all market warehouse continue",
            Stock:"buy sell show_next show_all show_shares continue",
            Advertising:"place_ad continue",
            Passengers:"pick_up set_price continue",
            Insurance:"buy continue",
            Employee:"pay continue",
            Tax:"pay continue",
            Money:"graph opponents shipinfo continue",
            ShipInfo:"size larger fuel_tank crew engine passenger cargo fuel_use continue",
            Explore:"special weather news time history continue",
            Weather:"return continue",
            News:"return continue",
            Special:"action continue",
            Time:"prev next continue",
            History:"prev next continue",
            Fuel:"buy continue",
            LeavePlanet:"mainmenu distance facilities",
            DistanceChart:"distance facility continue",
            Graph:"net history size",
            HelpNew:"x next",
            HelpNew2:"x next prev close",
            HelpNew3:"x next prev close",
            HelpNew4:"x next prev close",
            HelpNew5:"x prev close"
        };

        public static function controls(screen:String):Array {
            var list:Array = [];
            if (!buttons.hasOwnProperty(screen)) return list;
            var prefix:String = "frm_" + screen + "_";
            for each (var key:String in buttons[screen].split(" ")) list.push(prefix + "button_" + key);
            if (screen == "Advertising") {
                for each (key in ["passenger","commodity"]) {
                    list.push(prefix + key + "_head_button");
                    for (var i:int=0; i<=6; ++i) list.push(prefix + key + "_" + i + "_button");
                }
            }
            return list;
        }

        public static function available(a:Object, name:String):Boolean {
            var node:Object = a[name];
            var root:Object = a.popup.visible ? a.popup_stack.selectedChild : a.mainCanvas.selectedChild;
            while (node && node != root) {
                if (!node.visible || ("enabled" in node && !node.enabled)) return false;
                if (node.parent && "selectedChild" in node.parent && node.parent.selectedChild !== node) return false;
                node = node.parent;
            }
            return node === root;
        }

        public static function apply(a:Object, screen:String, index:int):Boolean {
            var list:Array = controls(screen);
            if (index < 0 || index >= list.length || !available(a,list[index])) return false;
            // Both name and callback come from the checked-in list above.
            a["__" + list[index] + "_click"](null);
            return true;
        }
    }
}
