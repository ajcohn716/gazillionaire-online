import flash.desktop.NativeApplication;
import flash.display.Loader;
import flash.filesystem.*;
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
private var saveFolder:File = File.applicationStorageDirectory.resolvePath("matches");
private var journal:File;
private var saved:Array;
private var mySeat:int;
private var lastLog:String;
private var reconnectReason:String;

private function logEvent(event:String):void {
    if (!diagnostics.selected || event == lastLog) return;
    lastLog = event;
    var file:File = File.applicationStorageDirectory.resolvePath("connection.log");
    var stream:FileStream = new FileStream();
    try {
        stream.open(file,file.exists && file.size > 262144 ? FileMode.WRITE : FileMode.APPEND);
        stream.writeUTFBytes(new Date().toUTCString()+" "+event+"\n");
    } catch (e:Error) { diagnostics.selected = false; }
    finally { stream.close(); }
}
private function copyReport():void {
    var file:File = File.applicationStorageDirectory.resolvePath("connection.log");
    if (!file.exists) { message.text = "Enable diagnostics and try connecting first."; return; }
    var stream:FileStream = new FileStream();
    stream.open(file,FileMode.READ);
    System.setClipboard(stream.readUTFBytes(Math.min(262400,stream.bytesAvailable)));
    stream.close();
    message.text = "Connection report copied. Review before sharing.";
}
private function listGames():void {
    saved = [];
    if (!saveFolder.exists) saveFolder.createDirectory();
    for each (var file:File in saveFolder.getDirectoryListing()) {
        if (/^match-[0-9]+\.log$/.test(file.name))
            saved.push({label:file.modificationDate.toLocaleString(),path:file,stamp:file.modificationDate.time});
    }
    saved.sortOn("stamp",Array.NUMERIC|Array.DESCENDING);
    savedGames.dataProvider = saved;
    resume.enabled = savedGames.enabled = saved.length > 0;
    if (saved.length) savedGames.selectedIndex = 0;
}
private var directHost:Boolean;
private var directReady:Boolean;
private function updateInvite():void {
    if (directHost) {
        guest.text = "";
        if (match && directReady && inviteSeat.selectedIndex >= 0) {
            var seat:int = inviteSeat.selectedIndex + 1;
            sendControl("publish "+seat+" "+match.invitation(seat));
        }
        return;
    }
    if (match && inviteSeat.selectedIndex >= 0)
        guest.text = match.invitation(inviteSeat.selectedIndex+1);
    refreshInvite();
}

private function show(c:UIComponent, on:Boolean):void { c.visible = c.includeInLayout = on; }
private function clearPanel(title:String):void {
    heading.text = title;
    report.text = "";
    choices.removeAllChildren();
    choices.verticalScrollPosition = 0;
    show(amount,false);
    show(company,false);
    show(inviteBox,false);
    show(setup,false);
    show(choices,true);
    show(report,true);
}
private var initialLaunch:Boolean = true;
private function steamLaunch(e:InvokeEvent):void {
    NativeApplication.nativeApplication.removeEventListener(InvokeEvent.INVOKE, steamLaunch);
    var args:Array = e.arguments;
    if (!setup.visible || match || link || args.length != 3 || (args[0] !== "steam" && args[0] !== "lobby" && args[0] !== "direct" && args[0] !== "hosting") ||
        !/^[1-9][0-9]{3,4}$/.test(args[1]) || int(args[1]) < 1024 || int(args[1]) > 65535 ||
        !/^[a-f0-9]{48}$/.test(args[2])) return;
    directHost = args[0] == "hosting";
    if (directHost || args[0] == "lobby") {
        startControl(int(args[1]),args[2]);
        return;
    }
    auth = [args[1], args[0], args[2]];
    connectSeat();
}
private function openMenu():void {
    clearTimeout(timerId);
    if (link) link.close();
    link = null;
    resetInvites();
    if (match) match.shutdown();
    match = null;
    if (movie) {
        stage.removeChild(movie);
        movie.unloadAndStop();
        movie = null;
    }
    auth = null;
    listGames();
    show(saveExit,false);
    guest.text = code.text = scoreline.text = message.text = "";
    clearPanel("Online play");
    show(leave,false);
    show(home,false);
    show(report,false);
    show(choices,false);
    show(setup,true);
    if (initialLaunch) {
        initialLaunch = false;
        NativeApplication.nativeApplication.addEventListener(InvokeEvent.INVOKE, steamLaunch);
    }
}
private function hostGame(restore:Boolean=false):void {
    journal = restore ? savedGames.selectedItem.path :
        saveFolder.resolvePath("match-"+new Date().time+".log");
    logEvent(restore ? "resume" : "new host");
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
    try {
        var tape:DrawTape = new DrawTape(journal);
        var players:int = tape.seats || (seats.selectedIndex+2);
        var difficulty:int = tape.level || (level.selectedIndex+2);
        app.matchDraws(tape.draw);
        var core:TurnAuthority = new TurnAuthority(app,0,difficulty,players);
        match = new MatchSession(core,journal,0,true,tape);
        var labels:Array = [];
        for (var i:int=2;i<=players;++i) labels.push("Seat "+i);
        inviteSeat.dataProvider = labels;
        inviteSeat.selectedIndex = 0;
        updateInvite();
    } catch (error:Error) {
        logEvent("host initialization failed "+error.errorID);
        openMenu();
        message.text = "Could not open this match. Check save integrity, version and free space.";
        return;
    }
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
    reconnectReason = "Check your invitation and connection. A seat can take 30 seconds to release.";
    logEvent("connecting");
    show(saveExit,match != null);
    lastLobby = message.text = scoreline.text = "";
    show(home,false);
    show(leave,true);
    if (auth[1] == "direct") {
        link = new TcpTransport("127.0.0.1",int(auth[0]));
        reconnectReason = "Close this guest window and use Join direct in the launcher with your GZ1 invitation. A seat can take 30 seconds to release.";
    } else if (auth[1] == "steam") {
        link = new SteamTransport(int(auth[0]));
        reconnectReason = "Close this guest window and accept a new Steam invitation from the launcher.";
    } else link = new TcpTransport("127.0.0.1",int(auth[0]));
    link.open(function():void { request("hello "+auth[2]); },receiveFrame,disconnected);
}
private function disconnected():void {
    if (heading.text == "Game over") return;
    clearTimeout(timerId);
    pending = false;
    logEvent("disconnected revision "+revision);
    clearPanel("Disconnected");
    scoreline.text = "";
    report.text = match ? (match.failed ? "Host stopped. Check free space and resume the last saved match." :
        "Hosting continues. Reconnect to reclaim your seat or save and exit.") : reconnectReason;
    choices.enabled = true;
    if (auth && auth[1] != "steam" && auth[1] != "direct" && (!match || !match.failed)) button("Reconnect",connectSeat);
    if (!match) button("Back to menu",openMenu);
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
            n = String(Number(amount.text));
        } else if (entry[1] == "company") {
            n = company.text.replace(/^\s+|\s+$/g,"").replace(/ /g,"_");
            if (!/^[A-Za-z0-9][A-Za-z0-9_-]{0,23}$/.test(n)) {
                message.text = "Use 1–24 letters, digits, spaces or hyphens. Begin with a letter or digit.";
                return;
            }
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
            mySeat = int(f[2]);
            logEvent("lobby seat "+mySeat);
            scoreline.text = "Connected   •   "+levels[int(f[3])-2]+"    •    Seat "+(int(f[2])+1);
            var states:Array = ["Open","Connected","Ready"];
            var list:Array = [];
            var readyToStart:Boolean = true;
            for (var i:int=4; i<f.length; ++i) {
                list.push("0"+(i-3)+(i == 4 ? "    Host         " : "    Guest       ")+states[int(f[i])]+
                    (i == mySeat+4 ? "   (you)" : ""));
                if (f[i] != "2") readyToStart = false;
            }
            report.text = list.join("\n")+"\n\nSix computer opponents play automatically.";
            button(f[4+int(f[2])] == "2" ? "Unready" : "Ready",function():void { request("ready"); });
            if (f[2]=="0") button("Start game",function():void { request("start"); },readyToStart);
            refreshInvite();
            if (!inviting || joined) message.text = "All seats must be ready before the host can start.";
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
            company.text = "";
            amount.text = page.length > 3 ? page[3] : "";
            for each (var entry:Array in page[2]) {
                if (entry[1] == "company") show(company,true);
                if (entry[1] == "amount") show(amount,true);
                action(entry);
            }
            if (!choices.numChildren) message.text = "This screen has no mapped actions yet.";
        } catch (error:Error) { link.close(); return; }
    } else if (f.length >= 8) {
        if (revision != int(f[2]) || f[1] != "state") {
            revision = int(f[2]);
            serial = int(f[6]);
            logEvent("revision "+revision+" owner "+int(f[3])+" week "+int(f[4]));
            reconnectReason = "Connection lost. Reconnect with this seat. If the host resumed a save, use a new invitation.";
            scoreline.text = "Week "+f[4]+"    •    Turn "+(int(f[3])+1);
            message.text = f[1]=="ok" || f[1]=="state" ? "" : "Command rejected ("+f[1]+").";
            if (f[7] == "Done") {
                clearPanel("Game over");
                scoreline.text = "Week "+f[4];
                report.text = int(f[5]) < 0 ? "Match ended without a winner." :
                    "First to reach the goal  •  "+(int(f[5]) >= 7 ?
                    "Opponent "+(int(f[5])-6) : "Player "+(int(f[5])+1));
                show(leave,false);
                show(saveExit,false);
                show(home,true);
                return;
            } else if (f[7] == "Wait") {
                clearPanel("Waiting for your turn");
                report.text = "Player "+(int(f[3])+1)+" is playing. Your controls will appear automatically.";
            } else {
                scoreline.text = "You  •  P"+(int(f[3])+1)+"  •  Week "+f[4]+"  •  "+f[9]+" cr  •  "+f[10]+" t";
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
