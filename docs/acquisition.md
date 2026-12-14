# Reference files and versions

The Linux cache contains 128 checked App Store images for 18 studies. The four indexed collections cover 999 screens and 263 flows. The smaller preview sets contain 171 frames. A project’s screen guide explains which images can be compared directly.

Store versions describe the US mobile listing when it was recorded. The last column identifies the separate artifact available for inspection. No retail iOS or Android package was acquired. The [file inventory](acquisition.json) contains exact byte counts and SHA-256 digests.

| Study | Mobile listing | Store images | Screen references | Other material |
| --- | --- | ---: | --- | --- |
| [OpenFlighty](../apps/openflighty/docs/atlas.md) | [4.12.4](https://apps.apple.com/us/app/flighty-live-flight-tracker/id1358823008) | 10 | See guide | Publisher images and videos |
| [OpenPhotos](../apps/openphotos/docs/atlas.md) | [3.6](https://apps.apple.com/us/app/photos/id1584215428) | 5 | 128 screens · 52 flows | iOS 27.2 Simulator · Photos 1.0 (916.57.154) |
| [OpenAppleBooks](../apps/openapplebooks/docs/atlas.md) | [8.17](https://apps.apple.com/us/app/apple-books/id364709193) | 5 | 273 screens · 82 flows | macOS 26.7.3 · Books 8.5 (6570) |
| [OpenHeadspace](../apps/openheadspace/docs/atlas.md) | [8.44.1](https://apps.apple.com/us/app/headspace-sleep-meditation/id493145008) | 8 | 240 screens · 59 flows | [Public web page](https://www.headspace.com/) · 60 files |
| [OpenFlo](../apps/openflo/docs/atlas.md) | [10.12.0](https://apps.apple.com/us/app/flo-cycle-period-tracker/id1038369065) | 8 | 358 screens · 70 flows | [Public web page](https://app.flo.health/) · 11 files |
| [OpenThings](../apps/openthings/docs/atlas.md) | [3.25.3](https://apps.apple.com/us/app/things-3/id904237743) | 8 | 11 previews | [macOS ZIP 3.25](https://culturedcode.com/things/download/) |
| [OpenIAWriter](../apps/openiawriter/docs/atlas.md) | [8.2.5](https://apps.apple.com/us/app/ia-writer-focused-writing/id775737172) | 10 | See guide | [macOS ZIP 8.3](https://ia.net/writer/download) |
| [OpenRoam](../apps/openroam/docs/atlas.md) | [1.1.22](https://apps.apple.com/us/app/roam-mobile/id1609277273) | 3 | See guide | [Linux DEB 0.0.43](https://roamresearch.com/) |
| [OpenTolan](../apps/opentolan/docs/atlas.md) | [26.49.0](https://apps.apple.com/us/app/tolan-your-friendly-guide/id6477549878) | 7 | 18 previews | Store and publisher images only |
| [OpenDuolingo](../apps/openduolingo/docs/atlas.md) | [7.151.1](https://apps.apple.com/us/app/duolingo-learn-languages/id570060128) | 8 | 64 previews | [Public web page](https://www.duolingo.com/) · 8 files |
| [OpenClaude](../apps/openclaude/docs/atlas.md) | [1.261209.19](https://apps.apple.com/us/app/claude-by-anthropic/id6473753684) | 9 | 5 previews | [Linux DEB 19.9903.1](https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_19.9903.1_amd64.deb) |
| [OpenChantlings](../apps/openchantlings/docs/atlas.md) | [1.3](https://apps.apple.com/us/app/chantlings/id1560632579) | 3 | See guide | Store and publisher images only |
| [OpenWeather](../apps/openweather/docs/atlas.md) | [3.55(0)](https://apps.apple.com/us/app/not-boring-weather/id1531063436) | 8 | 20 previews | Store and publisher images only |
| [OpenProcreate](../apps/openprocreate/docs/atlas.md) | [5.4.15](https://apps.apple.com/us/app/procreate/id425073498) | 10 | See guide | Store and publisher images only |
| [OpenPinterest](../apps/openpinterest/docs/atlas.md) | [14.47](https://apps.apple.com/us/app/pinterest/id429047995) | 6 | 23 previews | [Public web page](https://www.pinterest.com/) · 73 files |
| [OpenMuse](../apps/openmuse/docs/atlas.md) | [4.0.2](https://apps.apple.com/us/app/allume-for-focused-thinking/id1501563902) | 3 | See guide | Store and publisher images only |
| [OpenMercury](../apps/openmercury/docs/atlas.md) | [6.19.5](https://apps.apple.com/us/app/mercury-bank-differently/id1491984028) | 10 | 5 previews | [Public web page](https://app.mercury.com/login) · 3 files |
| [OpenLinear](../apps/openlinear/docs/atlas.md) | [1.112.2](https://apps.apple.com/us/app/linear-mobile/id1645587184) | 7 | 25 previews | [macOS DMG](https://releases.linear.app/mac) |
| [Duskvale](../apps/openvoxel/docs/atlas.md) | — | — | Playtests | Original Rust and WebAssembly build |
| [Kiteyard](../apps/openplay/docs/atlas.md) | — | — | Playtests | Original Rust and WebAssembly build |

## What the checks establish

- The macOS ZIP files contain application property lists with version and bundle identifiers. The Linux packages report their names, versions and architectures. The Linear disk image has a verified hash and a disk image footer. It was left unmounted.
- The Claude download also passed the signed repository metadata check, the package index digest and the package digest. The other desktop records describe the downloaded bytes and format only.
- The [system observations](system-apps.json) record the main executable in the AWS simulator for Photos and the Mac system application for Books. The tested simulator did not include Books. The executables stayed on the host.
- The web archives contain public resources directly linked from the selected entry pages. The [collector](../scripts/public_client.py) keeps the JavaScript files for four pages. [Flo’s separate record](../apps/openflo/references/binary.json) also includes the entry HTML and a stylesheet. These files were saved without running their code. They do not establish account behavior or mobile implementation.
- Duskvale and Kiteyard have original mechanics, assets and playtest records. Performance reports identify the renderer and viewport for each run.

## Verification

Run the following from the repository root. The first command checks public metadata and this table. The second requires the complete private Linux cache, Python environments for all 20 folders and dpkg-deb.

~~~sh
.venv/bin/python scripts/acquisition.py
.venv/bin/python scripts/acquisition.py --audit
~~~

The private audit checks file hashes, package metadata, the contents of every web archive, all store and preview hashes and the readability of the indexed images. A replacement artifact needs a separate review before the inventory is refreshed with --write.
