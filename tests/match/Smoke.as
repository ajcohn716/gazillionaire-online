// Included in the isolated smoke build only.
import flash.desktop.NativeApplication;
import flash.filesystem.*;
private var isHost:Boolean;
private var step:int;
private var inviteFile:File;
private var tickId:uint;
private function beginSmoke():void {
    var dir:File = new File(File.applicationDirectory.nativePath);
    inviteFile = dir.parent.resolvePath("invite");
    isHost = dir.name == "host";
    tickId = setInterval(tick,150);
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
        if (isHost) {
            if (heading.text != "Lobby") return;
            file.open(inviteFile,FileMode.WRITE);
            file.writeUTFBytes(guest.text);
            file.close();
        } else {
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
    if (revision >= 10 && (heading.text == "Waiting for your turn" || choices.numChildren)) {
        clearInterval(tickId);
        trace("UI PASS",isHost,revision,heading.text);
        setTimeout(function():void { NativeApplication.nativeApplication.exit(0); },2200);
        return;
    }
    for each (var label:String in ["Continue","Use default name",isHost?"Ship 10":"Ship 3","Yes"])
        if (clickLabel(label)) break;
}
