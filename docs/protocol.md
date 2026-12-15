# Market test protocol v1

TCP on an OS-assigned loopback port. A frame starts with an unsigned 16-bit
big-endian length followed by 1–256 printable ASCII bytes. Fields use one
space. No executable serialization. Session and per-slot bearer credentials
are independent random 24-byte values encoded as lowercase hex.

* Authenticate with `1 SESSION hello TOKEN`. Only one connection per token.
* Request a fresh view with `1 SESSION ping` within 30 seconds.
* Submit `1 SESSION buy ID REVISION ITEM` or substitute sell. IDs are positive,
  strictly increasing on success. ID and revision have up to nine digits.
  No leading zeroes. Items are 0–17, never a client-chosen price or amount.
* Replies are `1 STATUS REVISION OWNER`. Only the owner also receives cash and
  cargo tons. Status is state, ok, turn, phase, duplicate, stale, invalid,
  unavailable, mapping or handler. Use one outstanding command per connection.
  Poll after a lost reply. Accepted IDs survive a socket reconnect in memory.

Close on malformed framing, version, authentication or schema errors. Limit
eight peers, 5 seconds to authenticate, 24 requests per second per connection,
8192 buffered incoming bytes and a 4096-byte outbound high-water mark.
The credentials expire with the process. No TLS, restart recovery, token
rotation or Internet listener. Do not forward this test service publicly.
