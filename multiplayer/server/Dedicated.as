package {
    import flash.desktop.NativeApplication;
    import flash.display.*;
    import flash.events.*;
    import flash.filesystem.*;
    import flash.net.URLRequest;
    import flash.system.*;
    import flash.utils.*;

    public class Dedicated extends Sprite {
        private var rootDir:File = new File(File.applicationDirectory.nativePath);
        private var movie:Loader = new Loader();
        private var core:TurnAuthority;
        private var match:MatchSession;
        private var reported:int = -1;

        public function Dedicated() {
            loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR,fail);
            movie.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR,fail);
            movie.mouseChildren = movie.mouseEnabled = false;
            addChild(movie);
            movie.contentLoaderInfo.addEventListener(Event.COMPLETE,function(e:Event):void {
                setTimeout(start,500);
            });
            movie.load(new URLRequest("app:/Online.swf"),new LoaderContext(false,new ApplicationDomain(null)));
        }
        private function fail(e:UncaughtErrorEvent):void {
            e.preventDefault();
            trace("SERVER ERROR",e.error);
            NativeApplication.nativeApplication.exit(3);
        }
        private function write(name:String,value:String):void {
            var f:File = rootDir.resolvePath(name+".tmp");
            var stream:FileStream = new FileStream();
            stream.open(f,FileMode.WRITE);
            stream.writeUTFBytes(value+"\n");
            stream.close();
            f.moveTo(rootDir.resolvePath(name),true);
        }
        private function start():void {
            var fg:Class = movie.contentLoaderInfo.applicationDomain.getDefinition("mx.core.FlexGlobals") as Class;
            var app:Object = fg.topLevelApplication;
            if (!app || !app.currentStrings || !app.initialized) { setTimeout(start,100); return; }
            var journal:File = rootDir.resolvePath("match.log");
            var tape:DrawTape = new DrawTape(journal);
            app.matchDraws(tape.draw);
            var config:FileStream = new FileStream();
            config.open(rootDir.resolvePath("setup.txt"),FileMode.READ);
            var settings:Array = config.readUTFBytes(3).split(" ");
            config.close();
            var players:int = tape.seats || int(settings[0]);
            core = new TurnAuthority(app,0,tape.level || int(settings[1]),players);
            match = new MatchSession(core,journal,0,true,tape);
            var invites:Array = [];
            for (var i:int=0; i<players; ++i) invites.push(match.invitation(i));
            write("seats",invites.join("\n"));
            setInterval(tick,1000);
            tick();
        }
        private function tick():void {
            if (match.failed || rootDir.resolvePath("stop").exists) {
                match.shutdown();
                NativeApplication.nativeApplication.exit(match.failed ? 4 : 0);
                return;
            }
            var value:String = JSON.stringify({revision:core.revision,week:core.round,
                owner:core.owner,finished:core.finished,winner:core.winner});
            if (reported != core.revision) { trace(value); reported = core.revision; }
            write("status.json",value);
        }
    }
}
