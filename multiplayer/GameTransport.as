package {
    // Message boundaries belong to the transport. Callbacks run on AIR's event loop.
    public interface GameTransport {
        function open(onOpen:Function, onFrame:Function, onClosed:Function):void;
        function send(frame:String):void;
        function close():void;
    }
}
