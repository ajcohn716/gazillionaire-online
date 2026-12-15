# Playing over TCP

Prepare the verified local game and SDK as in the main README. With Java 17
and FFDEC_JAR configured, run these in the checkout.

```sh
tools/build.sh online
tools/build-client.sh
tools/play-online.sh
```

Use **Create lobby** to host. Novice is the tested difficulty. Choose 2–6 human seats. The original rules add six AI opponents. Select each guest seat and privately send its unique code. It contains a port, a
session identifier and a reusable credential. Keep a copy until the match
ends. On the same computer use `tools/play-online.sh second` in another
terminal to open a separate AIR application. On another computer each
owner needs their own build and an authenticated private tunnel. For
example, replace PORT with the first number in the invitation and use a
trusted SSH login on the host.

```sh
ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:PORT:127.0.0.1:PORT user@host
```

Paste the entire code into the guest window and choose **Join game**.
All seats choose **Ready**. The first seat starts. Reconnect from the
disconnected screen or rejoin with the same guest code. After a lost
connection the old socket can take 30 seconds to expire. The listener
is loopback only. Never forward this cleartext port publicly.

The host uses the same protocol as the guest. The original game runs
inside the host, with a separate Flex interface showing reports, amounts,
choices and the active player's controls. Wait screens poll automatically.
The host records commands and game draws in AIR application storage.
Use **Save and exit**, then choose the timestamp and **Resume**. Issue fresh
invitations since the port can change. All seats ready again. Never share
the match files. Company names accept up to 24 letters, digits, spaces or
hyphens. The first letter or digit is required. This development build uses
text reports in place of some graphical screens and a subset of the
original controls. An unmapped screen can stall a game. See the
[action inventory](action-coverage.md). Steam is still experimental.
