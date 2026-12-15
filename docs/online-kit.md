# Online development kit 0.1.0-alpha.1

This source kit needs a local purchased Steam installation. Nothing is
installed over the original. Keep each version in its own directory.
The verified environment is Linux, Java 17, Python 3.14, FFDec 24.1.1,
Flex 4.16.1 and AIR 32 under Wine. The optional Steam probe builds separately.
Standalone Proton 10 passed the lobby test. Native Windows play remains unverified.

Use [first-time setup](alpha-qa.md) for the graphical installer.
The optional helper needs CMake, a C++17 compiler and authorized access
to the Valve SDK. Do not exchange SDK archives.

## Command-line build for maintainers

From the directory containing the archive and checksum file run the
following. Inspect the archive source before executing any build scripts.

```sh
sha256sum -c gazillionaire-online-0.1.0-alpha.1.tar.gz.sha256
tar -xzf gazillionaire-online-0.1.0-alpha.1.tar.gz
cd gazillionaire-online-0.1.0-alpha.1
export JAVA_HOME=/path/to/jdk-17
export FFDEC_JAR=/path/to/ffdec.jar
tools/build-online.sh "/path/to/steamapps/common/Gazillionaire"
tools/play-online.sh
```

Install the [build prerequisites](BUILD.md) first. The ffdec command and
FFDEC_JAR must refer to the same release. Keep its lib directory beside
the JAR. On a prepared checkout use `tools/build-online.sh --reuse-assets`.
It reruns the strict baseline before building the separate online targets.
A rebuild replaces generated files. Stop running games before rebuilding.

See [client instructions](play-online.md), [private server](deployment.md),
[testing](testing.md), [Steam status](steamworks-feasibility.md) and
[action coverage](action-coverage.md). The TCP lobby has two to six human seats.
Unexercised interactive branches could still block play. There is no automatic
migration between versions. Keep your working build alongside its saves.

## Troubleshooting and removal

* A checksum or cleanup failure means the local inputs need investigation.
  Check the Steam build, FFDec JAR, dependencies and the selected Java.
  Keep strict checks enabled. Review [verification](CODE_MATCH.md).
* For a blank AIR window, confirm the four runtime links in build/client
  resolve to the same local game data used during compilation. Run from the
  supplied launcher. A second local window needs the second descriptor.
* If a seat is occupied, close the previous client and wait 30 seconds.
  Recheck the invitation and private tunnel port after a server restart.
* To uninstall, close clients, stop the dedicated process, and if installed
  disable and remove the example unit and reload systemd. Back up private
  saves, including any custom GAZ_STATE_DIR. Remove only this kit's own
  extracted directory and disposable prefixes. Data outside it, including
  a custom GAZ_DATA_DIR, stays in place. The Steam installation is unchanged.

## Windows packaging

On a maintainer machine with Python 3 and Mono mcs, run
`tests/windows-setup.sh` to compile the Windows EXE, write its SHA-256
under build/releases and check tunnel inputs. To exercise downloads and
extraction, provide a cache directory and a fresh disposable output path,
for example `tests/windows-setup.sh build/win-cache build/win-stage`.
The embedded payload includes the MIT license and reviewed text sources.
Only share the EXE and its checksum privately. The downloaded tools and
reconstructed client stay on the owner's machine. See the
[Windows guide](alpha-qa.md#start-here-on-windows).

## Maintainers

Run `python3 tools/package_online.py` to produce a local archive and SHA-256
file under build/releases. Review tools/online-files.txt explicitly when
changing package contents. The kit contains only listed project text files.
Never add SDKs, generated game code, game assets, saves or credentials.
The archive checksum verifies file integrity, without authenticating its
publisher. This development build has not been published.

For a build check on a prepared checkout, `tests/source-kit.sh` creates
two archives, compares their bytes, verifies the checksum and path list,
then rebuilds the offline baseline, client and dedicated host in a new
directory using only the local SDK and existing original assets. Flex
requires a nonzero file timestamp. Packaged files use January 1, 2000 UTC.

If a dev.1 host reports error #1069 for currentStrings, use the updated
build scripts and run `tools/build-client.sh` with the existing Online.swf.
Close any older running client before relaunching. No game data changes
are required.
