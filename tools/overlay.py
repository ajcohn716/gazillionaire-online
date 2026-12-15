"""Generate the mod source beside the baseline without editing app/src."""
from pathlib import Path
import shutil

from paths import ROOT

out = ROOT / "build/online"
if out.exists():
    shutil.rmtree(out)
shutil.copytree(ROOT / "app/src", out)
for source in sorted((ROOT / "multiplayer").glob("*.as")):
    if (out / source.name).exists():
        raise ValueError(f"Overlay collision: {source.name}")
    shutil.copyfile(source, out / source.name)
game = out / "Gazillionaire.as"
text = game.read_text()
anchor = "      internal function frm_Market_load() : void"
if text.count(anchor) != 1:
    raise ValueError("Unexpected market entry point")
game.write_text(text.replace(anchor, """      public function onlineMarket() : Object
      {
         return new MarketAuthority(this);
      }

      public function listenMarket(core:Object, file:File = null) : Object
      {
         return new MarketServer(MarketAuthority(core), g.playerNumberOf, file);
      }

""" + anchor))

# Normal launches always fall through to Math.random. A fixture can supply
# a repeatable draw stream without changing the game's integer mapping.
for path, count in ((game, 2), (out / 'PlayerType.as', 1)):
    code = path.read_text()
    if code.count('Math.random()') != count:
        raise ValueError(f"Unexpected RNG sites in {path.name}")
    code = code.replace('Math.random()', 'MatchRandom.draw()')
    if path == game:
        marker = 'internal function frm_Travel3_opponentTurn(param1:int) : Boolean\n      {'
        if code.count(marker) != 1:
            raise ValueError("Unexpected AI scheduler")
        code = code.replace(marker, marker + '\n         if (MatchRandom.source != null) ++MatchRandom.aiTurns;')
        # Only the outer application may resize or take over its stage.
        # Flex can run the Init show callback after the online lobby starts.
        if code.count("this.init_fullscreen();") != 1 or code.count("stage.displayState = ") != 11 or code.count("stage.scaleMode = ") != 11:
            raise ValueError("Unexpected fullscreen sites")
        code = code.replace("this.init_fullscreen();",
                            "if (!root.loaderInfo.loader) this.init_fullscreen();")
        for prop in ("displayState", "scaleMode"):
            code = code.replace("stage." + prop + " = ", "if (!matchControlled) stage." + prop + " = ")
        # Never give the invisible authority keyboard focus or allow Enter
        # to resolve a dialog without a validated, journalled command.
        for control in ("AmountNew_amount", "NotesNew_notes"):
            focus = f"setTimeout(this.frm_{control}.setFocus,10);"
            handler = f"public function __frm_{control}_keyDown(param1:KeyboardEvent) : void\n      {{"
            for site in (focus, handler):
                if code.count(site) != 1:
                    raise ValueError(f"Unexpected dialog callback {site}")
            code = code.replace(focus, "if (!matchControlled) " + focus)
            code = code.replace(handler, handler + "\n         if (matchControlled) return;")
        code = code.replace(anchor, '''      public var matchControlled:Boolean = false;

      public function matchDraws(source:Function) : void
      {
         MatchRandom.source = source;
         MatchRandom.aiTurns = 0;
      }

      public function matchAI() : int { return MatchRandom.aiTurns; }

''' + anchor)
    path.write_text(code)
