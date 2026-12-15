# Deployment status

Only local testing is supported. Use [the test runner](testing.md) on a
disposable user account or in a dedicated Wine prefix. Linux requires Wine,
Xvfb, xauth and the build toolchain. No root service or Steam dependency
is needed for the TCP fixture. The listener is bound to 127.0.0.1.

Do not deploy the fixture as a dedicated server. It has no general game session
store, independent startup configuration, migration, health checks or clean
production shutdown yet. Keep public ports closed. Later remote deployments
require an authenticated encrypted tunnel until transport encryption exists.
