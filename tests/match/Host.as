package {
    import flash.display.*;
    import flash.desktop.NativeApplication;
    import flash.events.*;
    import flash.net.*;
    import flash.system.*;
    import flash.utils.*;
    import flash.filesystem.*;

    public class Host extends Sprite {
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
            core = new TurnAuthority(app,1234);
            step();
        }
        private function step():void {
            for (var i:int=0; i<8 && !core.finished; ++i) {
                var slot:int = core.owner;
                var view:Array = core.view(slot);
                var command:Array = bots[slot].choose(view).split(" ");
                var reply:String = core.submit(slot,core.revision+1,core.revision,command[0],int(command[1]));
                if (reply != "ok" || core.revision > 4000) throw new Error(reply+" "+view+" "+command);
            }
            if (core.finished) {
                if (core.winner < 0 || core.round < 3 || core.trades < 4 || !core.decisions || !core.ai) throw new Error("incomplete lifecycle");
                trace("COMPLETE",core.winner,core.round,core.trades,core.decisions,core.ai);
                NativeApplication.nativeApplication.exit(0);
            } else setTimeout(step,10);
        }
    }
}
