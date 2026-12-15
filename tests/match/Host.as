package {
    import flash.display.*;
    import flash.desktop.NativeApplication;
    import flash.events.*;
    import flash.net.*;
    import flash.system.*;
    import flash.utils.*;
    import flash.filesystem.*;

    public class Host extends Sprite {
        private var server:MatchSession;
        private var movie:Loader = new Loader();
        private var core:TurnAuthority;
        private var bots:Array = [new Strategy(), new Strategy()];
        public function Host() {
            loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, fail);
            movie.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, fail);
            movie.contentLoaderInfo.addEventListener(Event.COMPLETE, function(e:Event):void {
                setTimeout(start, 500);
            });
            movie.mouseEnabled = movie.mouseChildren = false;
            addChild(movie);
            movie.load(new URLRequest("app:/Online.swf"), new LoaderContext(false,new ApplicationDomain(null)));
        }
        private function fail(e:UncaughtErrorEvent):void {
            e.preventDefault();
            trace("FAIL",e.error, e.error is Error ? e.error.getStackTrace() : "");
            NativeApplication.nativeApplication.exit(3);
        }
        private function start():void {
            var fg:Class = movie.contentLoaderInfo.applicationDomain.getDefinition("mx.core.FlexGlobals") as Class;
            var app:Object = fg.topLevelApplication;
            if (!app || !app.currentStrings || !app.initialized) { setTimeout(start,100); return; }
            core = new TurnAuthority(app, "matchDraws" in app ? 1234 : 0);
            var rootDir:File = new File(File.applicationDirectory.nativePath);
            if (rootDir.resolvePath("actions").exists) {
                new Actions(core).run();
                NativeApplication.nativeApplication.exit(0);
                return;
            }
            if (!rootDir.resolvePath("network").exists) { step(); return; }
            var journal:File = rootDir.resolvePath("match.log");
            server = new MatchSession(core,journal,journal.exists ? 0 : 3);
            var info:FileStream = new FileStream();
            info.open(rootDir.resolvePath("ready"),FileMode.WRITE);
            info.writeUTFBytes(server.invitation(0) + "\n" + server.invitation(1));
            info.close();
            setInterval(function():void {
                if (rootDir.resolvePath("stop").exists) {
                    if (!server.paused && !core.finished) throw new Error("premature stop");
                    if (core.finished) trace("COMPLETE",core.winner,core.round,core.trades,core.decisions,core.ai);
                    NativeApplication.nativeApplication.exit(0);
                }
            },100);
        }
        // Resolve the scripted intent against the actual list presented to a human.
        private function resolve(actions:Array, command:Array):Array {
            var entry:Array = actions[Strategy.buttonIndex(actions,command)];
            return entry[1] == "control" ? entry.slice(1) : command;
        }
        private var positive:Boolean = File.applicationDirectory.resolvePath("positive").exists;
        private var extend:Boolean = File.applicationDirectory.resolvePath("extend").exists;
        private var accepted:int;
        private var bid:Boolean;
        private var bids:int;
        private var extended:Boolean;
        private function step():void {
            for (var i:int=0; i<8 && !core.finished; ++i) {
                var slot:int = core.owner;
                var view:Array = core.view(slot);
                var page:Array = JSON.parse(decodeURIComponent(core.presentation(slot))) as Array;
                if (!page[2].length || core.presentation(1-slot)) throw new Error("bad page "+core.phase);
                if (core.phase == "Choice" && !page[1].length) throw new Error("missing offer");
                var command:Array = bots[slot].choose(view).split(" ");
                if (positive && core.phase == "Choice") {
                    command = ["yes",0];
                    ++accepted;
                }
                if (positive && bid && core.phase == "AmountNew") {
                    command = ["amount",1];
                    ++bids;
                }
                bid = core.phase == "Auction";
                if (extend && core.phase == "WinGame3" && !extended) {
                    command = ["yes",0];
                    extended = true;
                }
                if (File.applicationDirectory.resolvePath("views").exists) command = resolve(page[2],command);
                var reply:String = core.submit(slot,core.revision+1,core.revision,command[0],int(command[1]));
                if (reply == "ok" && positive && accepted >= 12 && bids >= 2) {
                    trace("PASS positive choices",accepted,"bids",bids);
                    NativeApplication.nativeApplication.exit(0);
                    return;
                }
                if (reply == "ok" && extended && core.game.winningPoint > 5000000) {
                    trace("PASS extended target",core.game.winningPoint,core.round);
                    NativeApplication.nativeApplication.exit(0);
                    return;
                }
                if (reply != "ok" || core.revision > 6000) throw new Error(reply+" "+view+" "+command);
            }
            if (core.finished) {
                if (positive || extend) throw new Error("branch coverage incomplete");
                if (core.winner < 0 || core.round < 3 || core.trades < 4 || !core.decisions || !core.ai) throw new Error("incomplete lifecycle");
                trace("COMPLETE",core.winner,core.round,core.trades,core.decisions,core.ai);
                NativeApplication.nativeApplication.exit(0);
            } else setTimeout(step,10);
        }
    }
}
