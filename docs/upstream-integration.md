# Reconstruction and overlay

Use [the build instructions](BUILD.md) to create and verify the baseline.
The local Steam installation is read only. Keep the FFDec portable package
intact. The strict reference applies to build/Gazillionaire.swf alone.

`tools/build.sh online` regenerates app/src, copies it to build/online
at the same depth for relative embeds, adds original multiplayer sources,
checks its injection point and builds build/Online.swf. The mod target keeps
the original compiler include order and namespace site assertions.
Generated trees are disposable. Regenerate from a purchased game after
changing upstream. Never accept new hashes merely because a compile succeeds.
Run the baseline and market tests before integrating upstream changes.
