// Private, authenticated control connection to the process that started AIR.
// Only this host window can read the selected seat from MatchSession.
import flash.net.Socket;

private var control:Socket;
private var controlLength:uint;
private var available:Boolean;
private var loading:Boolean;
private var inviting:Boolean;
private var joined:Boolean;
private var roster:Array = [];

private function startControl(port:int, token:String):void {
    control = new Socket();
    control.addEventListener(Event.CONNECT, function(e:Event):void { sendControl(token); });
    control.addEventListener(ProgressEvent.SOCKET_DATA, readControl);
    control.addEventListener(IOErrorEvent.IO_ERROR, lostControl);
    control.addEventListener(SecurityErrorEvent.SECURITY_ERROR, lostControl);
    control.addEventListener(Event.CLOSE, lostControl);
    try { control.connect("127.0.0.1",port); }
    catch (err:Error) { lostControl(null); }
}
private function lostControl(e:Event):void {
    if (control && control.connected) control.close();
    available = loading = inviting = joined = false;
    refreshInvite();
    if (directHost) {
        directReady = false;
        guest.text = "";
        message.text = "Direct hosting stopped. Save, close this game and reopen Host direct.";
    } else if (inviteBox.visible) message.text = "Steam helper unavailable. Reopen Play or use a private TCP invitation.";
}
private function sendControl(text:String):void {
    try {
        if (!control.connected || control.bytesPending > 1024 || text.length > 160)
            throw new Error("Steam control closed");
        control.writeUTF(text);
        control.flush();
    } catch (err:Error) { lostControl(null); }
}
private function readControl(e:ProgressEvent):void {
    try {
        while (control.bytesAvailable) {
            if (!controlLength) {
                if (control.bytesAvailable < 2) return;
                controlLength = control.readUnsignedShort();
                if (!controlLength || controlLength > 300) throw new Error("Invalid Steam response");
            }
            if (control.bytesAvailable < controlLength) return;
            var line:String = control.readUTFBytes(controlLength);
            controlLength = 0;
            handleControl(line);
        }
    } catch (err:Error) { lostControl(null); }
}
private function handleControl(line:String):void {
    if (directHost) {
        if (line == "direct") {
            directReady = true;
            updateInvite();
            message.text = "Direct hosting active. Create a lobby and copy a guest invitation.";
        } else if (match) {
            var ticket:Array = /^direct ([1-5]) (GZ1-[0-9.]+:[0-9]+-[a-f0-9]{64})$/.exec(line);
            if (ticket && int(ticket[1]) == inviteSeat.selectedIndex + 1) guest.text = ticket[2];
        }
        return;
    }
    if (line == "available") {
        available = true;
        refreshInvite();
        return;
    }
    if (!match) return;
    var item:Array = /^friend=([0-9]{17}) ((?:[a-f0-9]{2}){0,128})$/.exec(line);
    if (item) {
        if (!loading || roster.length >= 4096) return;
        var bytes:ByteArray = new ByteArray();
        for (var i:int=0; i<item[2].length; i+=2) bytes.writeByte(parseInt(item[2].substr(i,2),16));
        bytes.position = 0;
        var name:String = bytes.readUTFBytes(bytes.length).replace(/[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]/g,"");
        roster.push({label:(name || "Friend")+"  ("+item[1]+")", id:item[1]});
        return;
    }
    if (line == "listed" && loading) {
        loading = false;
        roster.sortOn("label",Array.CASEINSENSITIVE);
        steamFriend.dataProvider = roster;
        steamFriend.selectedIndex = -1;
        message.text = roster.length ? "Choose a friend who is waiting in the Steam launcher." : "No Steam friends found.";
    } else if (line == "unavailable") {
        loading = false;
        message.text = "Cannot load friends. Check Steam sign-in and game ownership, then retry.";
    } else if (line == "sent" && inviting) {
        message.text = "Invitation requested. Waiting for your friend to accept in Steam.";
    } else if (line == "connected" && inviting) {
        joined = true;
        message.text = "Steam connected. Waiting for the guest to join.";
    } else if (line == "ended" || line == "failed" || line == "rejected" || line == "stopped") {
        inviting = joined = false;
        if (inviteBox.visible) message.text = line == "stopped" ? "Steam invitation cancelled." :
            line == "ended" ? "Steam connection ended." : "Steam invitation failed or expired. Check Steam and try again.";
    }
    refreshInvite();
}
private function refreshInvite():void {
    show(steamFriends,available);
    show(steamFriend,available);
    show(steamSend,available);
    show(guest,!available);
    inviteSeat.enabled = !inviting;
    steamFriends.enabled = !loading && !inviting;
    steamFriend.enabled = !loading && !inviting && roster.length > 0;
    steamFriends.label = loading ? "Loading..." : roster.length ? "Refresh friends" : "Steam friends";
    steamSend.label = joined ? "Connected" : inviting ? "Cancel invite" : "Invite";
    steamSend.enabled = !joined && (inviting || (!loading && steamFriend.selectedIndex >= 0 && openGuestSeat()));
}
private function openGuestSeat():Boolean {
    return match && inviteBox.visible && inviteSeat.selectedIndex >= 0 &&
        lastLobby && lastLobby.split(" ")[5+inviteSeat.selectedIndex] === "0";
}
private function loadFriends():void {
    if (!available || !match || !inviteBox.visible || inviting || loading) return;
    roster = [];
    steamFriend.dataProvider = [];
    loading = true;
    refreshInvite();
    message.text = "Loading Steam friends...";
    sendControl("friends");
}
private function sendInvite():void {
    if (!available || !match || !inviteBox.visible || joined) return;
    if (inviting) {
        sendControl("stop");
        return;
    }
    if (!openGuestSeat() || !steamFriend.selectedItem || loading) return;
    var seat:int = inviteSeat.selectedIndex + 1;
    var peer:String = steamFriend.selectedItem.id;
    if (!/^[0-9]{17}$/.test(peer)) return;
    inviting = true;
    refreshInvite();
    message.text = "Requesting Steam invitation for Seat "+(seat+1)+"...";
    sendControl("invite "+peer+" "+match.invitation(seat));
}
private function resetInvites():void {
    if (directReady) sendControl("revoke");
    if (inviting && available) sendControl("stop");
    loading = inviting = joined = false;
    roster = [];
    steamFriend.dataProvider = [];
    refreshInvite();
}
