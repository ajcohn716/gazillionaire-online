# Windows playtest releases

Pushes and pull requests run `tests/ci.sh` on Ubuntu with Mono and C++.
The checks use no purchased game files or Steamworks SDK. Run them locally
with Python 3, mono-devel, mono-utils, g++, libgdiplus, xvfb and xauth.

To release a private build, use an authorized workstation with the SDK
under `build/valve/sdk`, LLVM-MinGW under `build/llvm-mingw`, CMake, jq
and authenticated GitHub CLI access. Update the Steam version in the
packager and launcher before each new release. Push the reviewed commit
to the private repository's main branch. From a clean checkout run

```bash
tools/release-windows.sh OWNER/PRIVATE-REPO
```

The script builds locally, tests the installer and uploads only the EXE
and checksum as a draft. It starts **Windows playtest** with the draft ID
and expected digest. Actions checks the commit, assets and embedded source
kit, validates the runtime and simulates receiving an invitation. The same
runner rechecks the files and publishes a prerelease. Check the Actions run
before sharing its Releases page. A failed check leaves the draft unpublished.
For a transient failure rerun the failed job. For a changed build remove
the stale draft after review and start again.

Never upload the SDK. Keep the repository private and restrict access to
trusted testers. Repository access includes source history. The installer
is unsigned. Send testers the verified digest separately.
