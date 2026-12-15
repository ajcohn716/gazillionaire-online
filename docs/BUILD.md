# Build

Requires Bash, Python 3, JDK 17+, JPEXS ffdec 24.1.1, curl and unzip.
`fetch_sdk.sh` installs Flex 4.16.1 and AIR 32 into `sdk/`.

```bash
tools/export_all.sh "/path/to/Gazillionaire"
tools/fetch_sdk.sh
tools/build.sh
tools/run.sh air               # Wine + AIR 32
# tools/run.sh                # optional Ruffle launcher
```

Game data defaults to ignored `.local-data/`. Set `GAZ_DATA_DIR` to an absolute
path to use another location; keep it consistent across commands.

| Path | Contents |
|---|---|
| `$GAZ_DATA_DIR/src/` | Local raw decompiler output |
| `$GAZ_DATA_DIR/original/` | Original SWFs and AIR metadata |
| `$GAZ_DATA_DIR/assets/` | Embedded images/data and runtime audio/images |
| `app/src/` | Generated buildable source |
| `build/` | Rebuilt SWF, recovered artwork and runtime directory |
| `sdk/` | Downloaded toolchain |

Edit `tools/prepare_build.py`, `tools/clean_source.py` and their manifests.
Preparation checks the baseline source hash, repairs decompiler artifacts and
recovers synthetic artwork embeds without copying executable code. The build
uses SDK framework classes and places the preloader/application on two frames.
The original has two ABC blocks; the rebuild has one. The ten recovered
`en_US$*_properties` classes are force-linked with SDK locale generation disabled,
preserving original resource literal order and return-local code generation.
The `-includes` order in `tools/build.sh` also preserves script-initializer
code generation: `GameType` analyzes before `PlayerType`/`OpponentType` generate,
while 37 other dependencies generate before their referrers inherit their slots.
The gradient skins' SDK inheritance/interface prerequisites are explicitly
included so they generate early enough. Keep this ordering when changing the
build invocation, and recheck with `python3 tools/measure_code.py`.

After `amxmlc`, the build runs `RestoreMxmlNamespaces.java` to restore six
MXML-generated methods' namespace encodings. It checks exact method/site
counts; see [code matching](CODE_MATCH.md#reconstruction-details).
The JPEXS jar defaults to `/usr/share/java/ffdec/ffdec.jar`;
override it with `FFDEC_JAR=/path/to/ffdec.jar tools/build.sh`.

Launch through `run.sh`: it assembles the relative asset directories the game
loads. AIR is preferred for fidelity; Ruffle's AIR support is incomplete.

[Verification](VERIFICATION.md) · [Architecture](ARCHITECTURE.md)

## FFDec 24.1.1 portable installation

Set `FFDEC_JAR` to the absolute path of ffdec.jar and put the corresponding
ffdec launcher on PATH. Set JAVA_HOME to JDK 17. Run `tools/bootstrap.sh`
with an optional Steam game directory for fresh extraction. After a previous
extraction, run `tools/bootstrap.sh --reuse-assets` to regenerate only the raw
application scripts, build and enforce the strict reference report. This
replaces generated source. Keep edits in the tools.

The fork and remote upstream HEAD both started at 7667c9fbc39240ce6b5efcc468b0171c7fcfe87d.
Steam build 4594973 and its extracted SWF match original_sha256 in
[the reference report](reference/code_match_report.json). The JAR matches too.
The portable distribution additionally supplies flashlib with playerglobal32_0
and airglobal. With those SWCs available FFDec infers return types and omits
casts around Math.max in CustomComboBoxSkin and Math.floor in Gazillionaire.
The latter's newline-normalized digest starts a4620d7d instead of 1635c6bf.
Changing just the Java runtime (17.0.21.1 vs 27.0.1.1) produced identical
skin files for each library configuration. Both simplification and automatic
deobfuscation defaulted off. Python 3.14.10 observed the differences in files
already emitted by Java.

The isolated export stages the JAR and lib dependencies without flashlib,
uses fresh preferences, checks the input and normalized main source against
upstream and requires all 700 files before replacing the generated tree.
The original cleanup assertions remain mandatory. Flex 4.16.1 / AIR 32 with
JDK 17 matched 9,120 scoped bodies and 666,482 code bytes. The rebuilt SWF
container digest differs from upstream. The gate compares all report fields
except that output digest. Run `tools/verify_runtime.sh` with a dedicated
Wine prefix for additional behavioral coverage.
