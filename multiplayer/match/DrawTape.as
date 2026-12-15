package {
    import flash.filesystem.*;
    import flash.utils.ByteArray;

    // Keep original random results in the same committed line as the command.
    // The dedicated process reads the first batch before game initialization.
    public final class DrawTape {
        private var data:ByteArray = new ByteArray();
        private var replay:Boolean;
        public var level:int;
        public var seats:int;

        public function DrawTape(file:File) {
            if (!file.exists) return;
            if (file.size > 8388608) throw new Error("oversized journal");
            var input:FileStream = new FileStream();
            input.open(file,FileMode.READ);
            var header:String;
            try { header = input.readUTFBytes(Math.min(file.size,262144)).split("\n")[0]; }
            finally { input.close(); }
            var fields:Array = header.split(" ");
            level = int(fields[1]);
            seats = fields.length-6;
            if (fields[0] != "gaz3" || level < 2 || level > 6 || seats < 2 || seats > 6)
                throw new Error("invalid match setup");
            load(fields[fields.length-2]);
        }
        public function load(batch:String):void {
            if (!batch || batch.charAt(0) != "r" || batch.length % 16 != 1 || /[^0-9a-f]/.test(batch.substr(1)))
                throw new Error("invalid random batch");
            data.clear();
            for (var i:int=1; i<batch.length; i+=2) data.writeByte(parseInt(batch.substr(i,2),16));
            data.position = 0;
            replay = true;
        }
        public function draw():Number {
            if (replay) {
                var value:Number = data.readDouble();
                if (!(value >= 0 && value < 1)) throw new Error("invalid random value");
                return value;
            }
            value = Math.random();
            data.writeDouble(value);
            return value;
        }
        public function finish():String {
            if (data.bytesAvailable) throw new Error("unused random values");
            var text:String = "r";
            if (!replay) {
                for (var i:int=0; i<data.length; ++i)
                    text += ("0"+int(data[i]).toString(16)).substr(-2);
            }
            data.clear();
            replay = false;
            return text;
        }
    }
}
