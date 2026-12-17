# Windows playtest releases

For direct TCP, update the direct version in the launcher, packager and
release notes, then push a matching tag such as `v0.1.0-alpha.1-direct.1`
from the reviewed commit. The Direct TCP workflow checks the transport on
Windows and Linux and builds both assets before publishing. No SDK is needed.

## Optional Steam build

Pushes and pull requests run `tests/ci.sh` on Ubuntu with Mono and C++.
The checks use no purchased game files or Steamworks SDK. Run them locally
with Python 3, mono-devel, mono-utils, g++, libgdiplus, xvfb and xauth.

To release a build, use an authorized workstation with the SDK
under `build/valve/sdk`, LLVM-MinGW under `build/llvm-mingw`, CMake, jq
and authenticated GitHub CLI access. Update the Steam version in the
packager and launcher before each new release. Push the reviewed commit
to main. For the public fork run

```bash
tools/release-windows.sh ajcohn716/gazillionaire-online --public
```

The script builds locally, tests the installer and uploads only the EXE
and checksum as a draft. It starts **Windows playtest** with the draft ID
and expected digest. Actions checks the commit, assets and embedded source
kit, validates the runtime and simulates receiving an invitation. The same
runner rechecks the files and publishes a prerelease. Check the Actions run
before sharing its Releases page. A failed check leaves the draft unpublished.
For a transient failure rerun the failed job. For a changed build remove
the stale draft after review and start again.

Only this fork is enabled for public releases. For a private repository use
`tools/release-windows.sh OWNER/PRIVATE-REPO` without the flag. Never upload
the SDK. Only the Windows redistributable DLL goes into the installer.
The installer is unsigned. Send testers the verified digest separately.
