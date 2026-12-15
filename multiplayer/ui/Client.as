import flash.display.Loader;
import flash.display.StageDisplayState;
import flash.display.StageScaleMode;
import flash.geom.Rectangle;
import flash.events.*;
import flash.net.URLRequest;
import flash.system.*;
import flash.utils.*;
import mx.controls.Button;
import mx.core.UIComponent;

[Bindable] private var levels:Array = ["Novice","Beginner","Intermediate","Expert","Master"];
private var movie:Loader;
private var clientBounds:Rectangle;
private var match:MatchSession;
private var link:GameTransport;
private var auth:Array;
private var timerId:uint;
private var pending:Boolean;
private var revision:int;
private var serial:int;
private var buffer:String;
private var chunk:int;
private var lastLobby:String;

private function show(c:UIComponent, on:Boolean):void { c.visible = c.includeInLayout = on; }
private function clearPanel(title:String):void {
    heading.text = title;
    report.text = "";
    choices.removeAllChildren();
    choices.verticalScrollPosition = 0;
    show(amount,false);
    show(inviteBox,false);
    show(setup,false);
    show(choices,true);
    show(report,true);
}
private function openMenu():void {
    clearTimeout(timerId);
    if (link) link.close();
    link = null;
    if (match) match.shutdown();
    match = null;
    if (movie) {
        stage.removeChild(movie);
        movie.unloadAndStop();
        movie = null;
    }
    auth = null;
    guest.text = code.text = scoreline.text = message.text = "";
    clearPanel("Online play");
    show(leave,false);
    show(home,false);
    show(report,false);
    show(choices,false);
    show(setup,true);
}
private function hostGame():void {
    clearPanel("Loading game…");
    clientBounds = stage.nativeWindow.bounds;
    movie = new Loader();
    movie.mouseChildren = movie.mouseEnabled = movie.visible = false;
    stage.addChild(movie);
    movie.contentLoaderInfo.addEventListener(Event.COMPLETE,function(e:Event):void {
        timerId = setTimeout(startHost,500);
    });
    movie.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR,function(e:Event):void {
        openMenu(); message.text = "Cannot load the online game. Rebuild the client.";
    });
    movie.load(new URLRequest("app:/Online.swf"),new LoaderContext(false,new ApplicationDomain(null)));
}
private function startHost():void {
    var globals:Class = movie.contentLoaderInfo.applicationDomain.getDefinition("mx.core.FlexGlobals") as Class;
    var app:Object = globals.topLevelApplication;
    if (!app || !app.initialized || !app.currentStrings) { timerId=setTimeout(startHost,100); return; }
    // The embedded WindowedApplication applies the offline window size and
    // fullscreen preference to our shared stage during startup.
    stage.displayState = StageDisplayState.NORMAL;
    stage.scaleMode = StageScaleMode.NO_SCALE;
    stage.nativeWindow.bounds = clientBounds;
    match = new MatchSession(new TurnAuthority(app,0,level.selectedIndex+2),null,0,true);
    guest.text = match.invitation(1);
    auth = match.invitation(0).split(" ");
    connectSeat();
}
private function joinGame():void {
    var value:String = code.text.replace(/^\s+|\s+$/g,"");
    if (!/^[1-9][0-9]{0,4} [a-f0-9]{48} [a-f0-9]{48}$/.test(value) || parseInt(value)>65535) {
        message.text = "Paste the entire invitation, including the port.";
        return;
    }
    auth = value.split(" ");
    connectSeat();
}
private function connectSeat():void {
    clearPanel("Connecting…");
    revision = -1;
    lastLobby = message.text = scoreline.text = "";
    show(home,false);
    show(leave,true);
    link = new TcpTransport("127.0.0.1",int(auth[0]));
    link.open(function():void { request("hello "+auth[2]); },receiveFrame,disconnected);
}
private function disconnected():void {
    if (heading.text == "Game over") return;
    clearTimeout(timerId);
    pending = false;
    clearPanel("Disconnected");
    scoreline.text = "";
    report.text = match ? "Hosting continues. Reconnect to reclaim your seat." :
        "Check the invitation and tunnel. Only one connection per seat is allowed.";
    choices.enabled = true;
    button("Reconnect",connectSeat);
    button(match ? "End hosted game" : "Back to menu",openMenu);
    show(leave,false);
}
private function button(label:String, fn:Function, enabled:Boolean=true):void {
    var b:Button = new Button();
    b.label = label;
    b.height = 34;
    b.enabled = enabled;
    b.addEventListener(MouseEvent.CLICK,function(e:Event):void { if (!pending) fn(); });
    choices.addChild(b);
}
private function request(command:String):void {
    clearTimeout(timerId);
    pending = true;
    if (command != "ping") choices.enabled = false;
    link.send("2 "+auth[1]+" "+command);
}
private function poll():void { request("ping"); }
private function action(entry:Array):void {
    button(entry[0],function():void {
        var n:String = String(entry[2]);
        if (entry[1] == "amount") {
            if (!amount.length) { message.text = "Enter a number."; return; }
            n = String(int(amount.text));
        }
        request([entry[1],serial+1,revision,n].join(" "));
    });
}
private function receiveFrame(frame:String):void {
    pending = false;
    choices.enabled = true;
    var f:Array = frame.split(" ");
    if (f[0] != "2") { link.close(); return; }
    if (f[1] == "lobby") {
        if (lastLobby != frame) {
            lastLobby = frame;
            clearPanel("Lobby");
            show(inviteBox,match != null);
            scoreline.text = levels[int(f[3])-2]+"    •    Seat "+(int(f[2])+1);
            var states:Array = ["Open","Connected","Ready"];
            report.text = "01    Host         "+states[int(f[4])]+"\n\n02    Guest       "+states[int(f[5])];
            button(f[4+int(f[2])] == "2" ? "Unready" : "Ready",function():void { request("ready"); });
            if (f[2]=="0") button("Start game",function():void { request("start"); },f[4]=="2" && f[5]=="2");
            message.text = "Both players must be ready before the host starts.";
        }
    } else if (f[1] == "page") {
        if (f.length != 4 || chunk >= 999) { link.close(); return; }
        buffer += f[3];
        if (f[2] == "more") {
            ++chunk;
            timerId = setTimeout(request,12,"page "+revision+" "+chunk);
            return;
        }
        try {
            var page:Array = JSON.parse(decodeURIComponent(buffer)) as Array;
            clearPanel(page[0]);
            report.text = page[1];
            report.verticalScrollPosition = 0;
            amount.text = page.length > 3 ? page[3] : "";
            for each (var entry:Array in page[2]) {
                if (entry[1] == "amount") show(amount,true);
                action(entry);
            }
            if (!choices.numChildren) message.text = "This screen has no mapped actions yet.";
        } catch (error:Error) { link.close(); return; }
    } else if (f.length >= 8) {
        if (revision != int(f[2]) || f[1] != "state") {
            revision = int(f[2]);
            serial = int(f[6]);
            scoreline.text = "Week "+f[4]+"    •    Turn "+(int(f[3])+1);
            message.text = f[1]=="ok" || f[1]=="state" ? "" : "Command rejected ("+f[1]+").";
            if (f[7] == "Done") {
                clearPanel("Game over");
                scoreline.text = "Week "+f[4];
                report.text = int(f[5]) >= 7 ? "Opponent "+(int(f[5])-6)+" wins." : "Player "+(int(f[5])+1)+" wins.";
                show(leave,false);
                show(home,true);
                return;
            } else if (f[7] == "Wait") {
                clearPanel("Waiting for your turn");
                report.text = "Player "+(int(f[3])+1)+" is playing. Your controls will appear automatically.";
            } else {
                scoreline.text += "    •    Cash "+f[9]+"    •    Cargo "+f[10];
                clearPanel("Your turn");
                buffer = "";
                chunk = 0;
                request("page "+revision+" 0");
                return;
            }
        }
    } else { link.close(); return; }
    timerId = setTimeout(poll,700);
}
