# Playing over TCP

For internet or LAN play, use the [direct TCP launcher](direct.md).
It provides encrypted hosting and GZ1 seat invitations.

## Local play and optional SSH forwarding

For a [private Steam invitation](steam-test.md#private-steam-invitation)
use the Steam test launcher. The tunnel steps below apply only to legacy numeric codes.

Open **Play Online** and choose **Play** after the
[first-time setup](alpha-qa.md). No Steam helper is needed.

Use **Create lobby** to host. Novice is the tested difficulty. Choose 2–6 human seats. The original rules add six AI opponents. Select each guest seat and privately send its unique code. It contains a port, a
session identifier and a reusable credential. Keep a copy until the match
ends. On the same computer choose **Second window** in the launcher to open a separate AIR application. On another computer each
owner needs their own build and an authenticated private tunnel. For a prepared SSH connection select **Private TCP tunnel** on the
guest launcher. Enter the trusted user@host and paste the invitation.
Wait for **Tunnel ready**. Keep the launcher running until disconnect.
This requires a known host key, an available login key and the default
SSH port. Use a dedicated forwarding-only account. Custom SSH configuration
is ignored. Never accept login details or host keys from a stranger.

For an existing manually managed SSH tunnel, replace PORT with the first number in the invitation and use a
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
text reports in place of some graphical screens and a compact set of
original actions. Report any screen with no usable action. See the
[action inventory](action-coverage.md). Steam is still experimental.
