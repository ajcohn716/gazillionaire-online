// Included in the isolated smoke build only.
import flash.desktop.NativeApplication;

private var isHost:Boolean;
private var resuming:Boolean;
private var checkResume:Boolean;
private var originalSeat:String;
private var fixtureSeed:uint;
private var currentView:Array;
private var currentActions:Array;
private var policy:Strategy = new Strategy();
private var step:int;
private var inviteFile:File;
private var tickId:uint;
private function beginSmoke():void {
    var dir:File = new File(File.applicationDirectory.nativePath);
    inviteFile = dir.parent.resolvePath("invite");
    checkResume = dir.parent.resolvePath("resume").exists;
    isHost = dir.name == "host";
    if (dir.parent.resolvePath("full").exists) fixtureSeed = 1234;
    tickId = setInterval(tick,fixtureSeed ? 18 : 150);
    if (isHost) setTimeout(hostGame,800);
}
private function clickLabel(label:String):Boolean {
    for each (var b:Button in choices.getChildren()) {
        if (b.label == label && b.enabled) {
            trace("CLICK",label,revision);
            b.dispatchEvent(new MouseEvent(MouseEvent.CLICK));
            return true;
        }
    }
    return false;
}
private function tick():void {
    if (pending || !choices.enabled) return;
    var file:FileStream = new FileStream();
    if (step == 0) {
        if (resuming && !isHost && heading.text == "Disconnected") openMenu();
        if (isHost) {
            if (heading.text != "Lobby") return;
            if (resuming && originalSeat != guest.text.substr(guest.text.indexOf(" ")))
                throw new Error("seat changed");
            originalSeat = guest.text.substr(guest.text.indexOf(" "));
            file.open(inviteFile,FileMode.WRITE);
            file.writeUTFBytes(guest.text);
            file.close();
        } else {
            if (resuming && heading.text != "Online play") return;
            if (!inviteFile.exists || inviteFile.size < 98) return;
            file.open(inviteFile,FileMode.READ);
            code.text = file.readUTFBytes(file.bytesAvailable);
            file.close();
            joinGame();
        }
        step++;
        return;
    }
    if (step == 1 && clickLabel("Ready")) { step++; return; }
    if (!isHost && step == 2 && heading.text=="Lobby" && report.text.indexOf("Guest       Ready")!=-1) {
        step++; link.close(); return;
    }
    if (!isHost && step == 3 && clickLabel("Reconnect")) { step++; return; }
    if (!isHost && step == 4 && clickLabel("Ready")) { step++; return; }
    if (isHost && step == 2 && report.text.indexOf("Guest       Ready")!=-1) {
        step++;
        setTimeout(function():void { step++; },1500);
    }
    if (isHost && step == 4 && clickLabel("Start game")) { step++; return; }
    if (step < 5) return;
    if (fixtureSeed) {
        if (heading.text == "Game over") {
            clearInterval(tickId);
            if (revision != 3237 || currentView[2] != "91" || currentView[3] != "12")
                throw new Error("unexpected result "+currentView);
            trace("UI PASS",isHost,revision,heading.text);
            setTimeout(function():void { NativeApplication.nativeApplication.exit(0); },2200);
        } else if (revision >= 0 && choices.numChildren && currentActions) {
            var command:Array = policy.choose(currentView).split(" ");
            var index:int = Strategy.buttonIndex(currentActions,command);
            currentActions = null;
            if (command[0] == "amount") amount.text = command[1];
            choices.getChildAt(index).dispatchEvent(new MouseEvent(MouseEvent.CLICK));
        }
        return;
    }
    if (revision >= 10 && (heading.text == "Waiting for your turn" || choices.numChildren)) {
        if (checkResume && !resuming) {
            resuming = true;
            inviteFile = inviteFile.parent.resolvePath("again");
            step = 0;
            if (isHost) setTimeout(function():void {
                openMenu();
                setTimeout(hostGame,500,true);
            },1500);
            return;
        }
        clearInterval(tickId);
        if (resuming) trace("RESUME PASS",isHost,revision);
        trace("UI PASS",isHost,revision,heading.text);
        setTimeout(function():void { NativeApplication.nativeApplication.exit(0); },2200);
        return;
    }
    for each (var label:String in ["Continue","Use default name",isHost?"Ship 10":"Ship 3","Yes"])
        if (clickLabel(label)) break;
}
