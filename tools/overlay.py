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
