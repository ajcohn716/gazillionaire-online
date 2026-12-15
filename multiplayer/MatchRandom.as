package {
    public final class MatchRandom {
        public static var source:Function;
        public static var aiTurns:int;
        public static function draw():Number {
            return source == null ? Math.random() : source();
        }
    }
}
