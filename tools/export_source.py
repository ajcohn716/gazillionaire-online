"""Reproduce the upstream application export without FFDec's optional SWCs."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from paths import DATA, ROOT


def check(path, expected, *, source=False):
    content = path.read_text(encoding="utf-8").encode() if source else path.read_bytes()
    actual = hashlib.sha256(content).hexdigest()
    if actual != expected:
        raise SystemExit(f"{path}: expected {expected}, got {actual}")


def main():
    original = Path(sys.argv[1]) if len(sys.argv) > 1 else DATA / "original/Gazillionaire.swf"
    jar = Path(os.environ.get("FFDEC_JAR", "/usr/share/java/ffdec/ffdec.jar")).resolve()
    report = json.loads((ROOT / "docs/reference/code_match_report.json").read_text())
    check(original, report["original_sha256"])
    check(jar, report["jpexs_jar_sha256"])
    target = DATA / "src/decompiled"
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
        stage = Path(tmp)
        # FFDec locates flashlib relative to its installation. Copy the Java
        # dependencies only and isolate both Unix settings locations.
        shutil.copyfile(jar, stage / "ffdec.jar")
        shutil.copytree(jar.parent / "lib", stage / "lib")
        out = stage / "export"
        subprocess.run(["java", "-Xmx4g", "-Djava.awt.headless=true",
                        f"-Duser.home={stage}", "-jar", str(stage / "ffdec.jar"),
                        "-export", "script", str(out), str(original)], check=True,
                       env=dict(os.environ, XDG_CONFIG_HOME=tmp, HOME=tmp))
        plan = json.loads((ROOT / "tools/initializer_cleanup.json").read_text())
        check(out / "scripts/Gazillionaire.as", plan["source_sha256"], source=True)
        scripts = out / "scripts"
        if len(list(scripts.rglob("*.as"))) != 700:
            raise SystemExit("Incomplete FFDec export")
        if target.exists():
            target.rename(stage / "previous")
        try:
            out.rename(target)
        except OSError:
            if (stage / "previous").exists():
                (stage / "previous").rename(target)
            raise


if __name__ == "__main__":
    main()
