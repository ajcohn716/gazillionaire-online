Gazillionaire \
[![linked](https://img.shields.io/badge/linked-100%25-blue)](docs/CODE_MATCH.md) [![code matched](https://img.shields.io/badge/code_matched-100%25-blue)](docs/CODE_MATCH.md)
======
Reconstructs the Steam AIR/Flex release of Gazillionaire.

For the private 0.1.0-alpha.1 candidate, open **Play Online** on Linux or use the
[Windows setup wizard](docs/alpha-qa.md#start-here-on-windows).
For the private Steam build, see [invite a friend](docs/steam-test.md#private-steam-invitation).
Maintainers can follow the [Windows release guide](docs/releasing.md).
See [first-time setup and QA](docs/alpha-qa.md), [online build](docs/online-kit.md),
[host and join guide](docs/play-online.md), [private server](docs/deployment.md)
and [verified milestones](ROADMAP.md). The commands below build the offline game.

```bash
tools/export_all.sh "/path/to/Gazillionaire"
tools/fetch_sdk.sh
tools/build.sh
tools/run.sh air
```

[Setup](docs/BUILD.md) · [Verification](docs/CODE_MATCH.md) · [MIT](LICENSE)

[Game reference](docs/GAME_MECHANICS.md) · [Code map](docs/CODE_MAP.md)

Gazillionaire is copyright LavaMind LLC. This project is not affiliated with
or endorsed by LavaMind LLC. MIT covers original project contributions,
excluding extracted game and third-party material.
