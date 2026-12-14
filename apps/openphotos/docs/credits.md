# OpenPhotos sample media

These 35 photographs and one silent video are **local fixtures** for the iPhone build and the matching Apple Photos screenshots. File order is deterministic. Display dates, titles, trip names and tags are example catalog data. They do not identify the actual date or location of a photographer, animal or person. The publisher links below are the authoritative sources.

The stills were downloaded through [Lorem Picsum](https://picsum.photos/) by ID with a 4 × 3 crop. The [Unsplash license](https://unsplash.com/license) covers the underlying photographs. Each original credit and source link is preserved in [sample-library.json](../Sources/Resources/sample-library.json) and under Collections → Profile → Example photos & credits. A fixture preparation pass set synthetic capture timestamps and author fields. The app never calls Picsum or Unsplash to populate a library.

The 12-second motion sample is an excerpt beginning at 8.5 seconds in [ISS Timelapse, West Coast of the Americas](https://svs.gsfc.nasa.gov/30180/), credited to Earth Science and Remote Sensing Unit, NASA Johnson Space Center. The [source WebM](https://svs.gsfc.nasa.gov/vis/a030000/a030100/a030180/iss028_nighttime_20110819_720p.webm) was transcoded to a silent 1280 × 720 H.264 MP4. [NASA media guidelines](https://www.nasa.gov/nasa-brand-center/images-and-media/) apply. No endorsement is implied.

## Video editing test

The isolated debug library can replace the silent sample with [Orbit with Blue Hour](../Sources/Resources/OrbitExample.mp4). This 640 × 360 copy of the same NASA excerpt adds twelve seconds of the original [Blue Hour](../Sources/Resources/BlueHour.m4a) soundtrack with a half-second fade at the end. It lets the playback and trim tests check a real audio stream without a microphone or personal media. The sample requires both `-fixture-library` and `-audible-example` on a fresh test catalog. The release target excludes the file. Its SHA-256 is `1620da72f2fedcf9ae1856f320b1f80a87fca7db2ab83c502b20d9fa7034fc22`.

## App artwork

The isolated editing walkthrough also uses [Jonathan Wilson’s studio portrait](https://unsplash.com/photos/a-man-in-a-blue-shirt-is-smiling-A_hJ5wTBi_c) under the [Unsplash license](https://unsplash.com/license). The 1,440 × 1,440 JPEG is a separate example for portrait markup, red-eye and cropping. It is absent from the default sample catalog and the Apple runtime comparison. Its SHA-256 is `0e28ce3e164da247687b90566c051fdbce944188d94508ba29dd2750abe129b0`.

The [original vector drawing](../media/OpenPhotos.svg) uses overlapping picture cards and a layered landscape. The [catalog image](../Sources/Resources/Assets.xcassets/AppIcon.appiconset/OpenPhotos.png) is its opaque 1024 × 1024 RGB rendering. It follows [Apple’s app icon asset catalog guidance](https://developer.apple.com/documentation/xcode/configuring-your-app-icon). Its SHA-256 is `43b62b6d375061f1ce99cc2ff073e9736c5a054f4fd85d1b6ccd036c1d8560ab`.

## Memory playback examples

The simulator's isolated `-fixture-library -portrait-fixtures -memory-fixtures` profile creates two original PNGs from [drawing code](../Sources/MemoryExamples.swift). **Noon** uses system lettering on black. **Ribbon** uses three polygons. They enter the test catalog as still images alongside the credited portrait and eight stock examples. The UI tests choose these photos in Add Photos and adjust the same playback, music and look controls available to users. The default library, stock comparison images and release builds do not include these two generated images.

The separate simulator selection journey uses `-fixture-library -portrait-fixtures -selection-fixtures`. Its [18-image workshop](../Sources/StudioExamples.swift) includes the portrait, **Noon** and **Ribbon**, eight nondestructive variations, and seven contact prints made from those three originals. This exercises batch deletion while the remaining edits still share files with the removed rows. No application interface or reference screenshot is part of a contact print.

## Flash correction example

The `-fixture-library -reflection-example` simulator profile draws [Owl at dusk](../Sources/ReflectionExample.swift), an original illustration with two small red reflections, white glints and a large red scarf. It tests localized correction independently of human subjects. The illustration is generated inside the isolated library and does not ship in the application.

## Mixed media test

The simulator profile `-fixture-library -audible-example -memory-film-example` limits the fresh catalog to The old pier, Above the clouds and Orbit with Blue Hour. It copies the original Footsteps track below to a separate file named Morning Walk. A debug-only button passes that local file through the same coordinated copy, decoding and catalog update as the Files picker. This verifies the local import path without granting access to personal files. Choosing a document in Files and the document provider's security-scoped handoff still require a separate device check.

## Memory soundtracks

These eight-bar instrumental loops were composed and synthesized for OpenPhotos. [The generator](../media/make_music.py) contains the note patterns, instrument envelopes and stereo placement. It uses no samples, audio services or commercial recordings. The tracks are optional in the slideshow player and are excluded from the 36-item photo catalog. The durations and peak levels below were measured after decoding the bundled AAC files with FFmpeg.

| Music | Duration | Peak level | SHA-256 |
| --- | --- | --- | --- |
| [Stillwater](../Sources/Resources/Stillwater.m4a) | 26.67 s | −5.2 dBFS | `8e6efdfe99c1df210416c8f6b2ff92624287ec6af9e15fa40a0528e5ff8b1a4c` |
| [Footsteps](../Sources/Resources/Footsteps.m4a) | 19.20 s | −5.2 dBFS | `4599a5fde8f01fbf4ab72fe38e8cfe642f58138445a97f88d99921c6007e01dd` |
| [Blue Hour](../Sources/Resources/BlueHour.m4a) | 22.86 s | −5.2 dBFS | `65d69a3d5e90a2906089e4853fde3406438c0e648010bc8896427a521cf1e9e9` |

## Photo library

| Bundled file | Display title | Photographer or studio | Delivery ID | SHA-256 |
| --- | --- | --- | --- | --- |
| [IMG_6350.jpg](../Sources/Resources/IMG_6350.jpg) | Basalt reflection | [Rosan Harmens](https://unsplash.com/photos/Sd8O2SgKDJA) | [1049](https://picsum.photos/id/1049/1440/1080) | `7d445fe6de1a98341ef571b70c20771914548ee72acb76e814d3c29db5dd0435` |
| [IMG_6351.jpg](../Sources/Resources/IMG_6351.jpg) | Under the waterfall | [Jared Erondu](https://unsplash.com/photos/j4PaE7E2_Ws) | [1035](https://picsum.photos/id/1035/1440/1080) | `e9338ff1f7260db59211ee2dcd8f62406102e7a16cc0433410f42794fcf25034` |
| [IMG_6352.jpg](../Sources/Resources/IMG_6352.jpg) | Green valley | [Andrew Coelho](https://unsplash.com/photos/VB-w_3dnyvI) | [1039](https://picsum.photos/id/1039/1440/1080) | `419b971da978e67a9560262667dcc225ae232663a1607c5aed152835bf914e30` |
| [IMG_6353.jpg](../Sources/Resources/IMG_6353.jpg) | The northern lights | [Vashishtha Jogi](https://unsplash.com/photos/bClr95glx6k) | [1022](https://picsum.photos/id/1022/1440/1080) | `bde913cadd7fa8fa77905d3ea32fd4f2b5471a13eee83f2b1c1abc9ffd8fb5d7` |
| [IMG_6354.jpg](../Sources/Resources/IMG_6354.jpg) | The alley | [Bertrand Zuchuat](https://unsplash.com/photos/Uax2bg5EizU) | [1065](https://picsum.photos/id/1065/1440/1080) | `5d7a950fa0d76fe45ec5166f4f5b5a580bedf2ed5fb5c10126d3351cd60f7a2b` |
| [IMG_6355.jpg](../Sources/Resources/IMG_6355.jpg) | Up the coast | [Stefan Kunze](https://unsplash.com/photos/_SmZSuZwkHg) | [1057](https://picsum.photos/id/1057/1440/1080) | `98d67e29ddbd91a01e07fe053a8a77b58e54d66e202445ef77b2093bd8def20b` |
| [IMG_6356.jpg](../Sources/Resources/IMG_6356.jpg) | Blue cove | [Joseph Barrientos](https://unsplash.com/photos/xcC5ozHk_N8) | [1050](https://picsum.photos/id/1050/1440/1080) | `8160afd4d68198b2d06e28d1a39885a8a6d09ddbfa53305b1450d8beb02e76fd` |
| [IMG_6357.jpg](../Sources/Resources/IMG_6357.jpg) | Last light | [Eric Huang](https://unsplash.com/photos/r75qppvP-FE) | [993](https://picsum.photos/id/993/1440/1080) | `a64fd116dbfdaa7d0435452a5ee657ca9e4178d3cce147b045b41d55133a2e17` |
| [IMG_6358.jpg](../Sources/Resources/IMG_6358.jpg) | Late at the office | [Vladimir Kudinov](https://unsplash.com/photos/KBX9XHk266s) | [1078](https://picsum.photos/id/1078/1440/1080) | `485e78009fa9b427d8c7d25f55ec27aee0287ef736afe008e5e7efcaca4e5921` |
| [IMG_6359.jpg](../Sources/Resources/IMG_6359.jpg) | Above the park | [freddie marriage](https://unsplash.com/photos/utwYoEu9SU8) | [1029](https://picsum.photos/id/1029/1440/1080) | `e7b7af3b7cc1db571df71d06e36db2f7237f17da752a213f26443402ec4e3194` |
| [IMG_6360.jpg](../Sources/Resources/IMG_6360.jpg) | Sunset in the city | [Kevin Young](https://unsplash.com/photos/-icmOdYWXuQ) | [1067](https://picsum.photos/id/1067/1440/1080) | `65a24a0aa6cdcf1107bbbcc3ff9a9204bae1fd277792df0b019704cb6c3db9dd` |
| [IMG_6361.jpg](../Sources/Resources/IMG_6361.jpg) | Looking up | [Anthony DELANOIX](https://unsplash.com/photos/b5POxb2aL9o) | [1048](https://picsum.photos/id/1048/1440/1080) | `05e4036f3124801d92eb6e0a413bd454b605002f9102de59f5457c7ee1a86e73` |
| [IMG_6362.jpg](../Sources/Resources/IMG_6362.jpg) | Morning coffee | [Karl Fredrickson](https://unsplash.com/photos/TYIzeCiZ_60) | [1060](https://picsum.photos/id/1060/1440/1080) | `b6d53d07f0430dba6b111f5592dd50f60848a21e96f187ade728a143c2a59c5b` |
| [IMG_6363.jpg](../Sources/Resources/IMG_6363.jpg) | Blanket day | [Matthew Wiebe](https://unsplash.com/photos/2Ts5HnA67k8) | [1062](https://picsum.photos/id/1062/1440/1080) | `72b5a0233ddd852bd73ffce970b96b7a39424d4210cdf5de47abafaac7f38219` |
| [IMG_6364.jpg](../Sources/Resources/IMG_6364.jpg) | In the window light | [Benjamin Combs](https://unsplash.com/photos/5L4XAgMSno0) | [1008](https://picsum.photos/id/1008/1440/1080) | `c9d5782b6d2ea322f8120ab447971f46ab9d1bc3e5f5b3b71312bc1835e71edc` |
| [IMG_6365.jpg](../Sources/Resources/IMG_6365.jpg) | Dinner | [davide ragusa](https://unsplash.com/photos/4jcFu1byopQ) | [995](https://picsum.photos/id/995/1440/1080) | `a6a141329975925aa117b462d3f48f43c42b6cff6e995897af45eb42471cb2e4` |
| [IMG_6366.jpg](../Sources/Resources/IMG_6366.jpg) | Beside the river | [Adam Willoughby-Knox](https://unsplash.com/photos/_snqARKTgoc) | [1020](https://picsum.photos/id/1020/1440/1080) | `789cea5d93df903cd3e84d63a2cbc9daa271a5247bf92e8b9c4c67ae8114882a` |
| [IMG_6367.jpg](../Sources/Resources/IMG_6367.jpg) | Winter camp | [Wolfgang Lutz](https://unsplash.com/photos/yOujaSETXlo) | [1036](https://picsum.photos/id/1036/1440/1080) | `18831687a53fcd72ecb956713b21ccb711c13a007c4bbae31e8f40da355099cb` |
| [IMG_6368.jpg](../Sources/Resources/IMG_6368.jpg) | A quiet visitor | [E+N Photographies](https://unsplash.com/photos/GYumuBnTqKc) | [1003](https://picsum.photos/id/1003/1440/1080) | `3f1650a63cd994c3e91426b209106adc605f82e82c2d38bc5eb83dedfb67158f` |
| [IMG_6369.jpg](../Sources/Resources/IMG_6369.jpg) | First crossing | [Steve Carter](https://unsplash.com/photos/Ixp4YhCKZkI) | [1044](https://picsum.photos/id/1044/1440/1080) | `3f1d5a8bbe4c59bd892a2e3fd6087b6f88763acdcb0131e01aec8e16a82cb687` |
| [IMG_6370.jpg](../Sources/Resources/IMG_6370.jpg) | Summer market | [veeterzy](https://unsplash.com/photos/OJJIaFZOeX4) | [1080](https://picsum.photos/id/1080/1440/1080) | `e4ba369802470169161270aff9a0f0482f8314bb0c1b8980743dfe8e66f1242d` |
| [IMG_6371.jpg](../Sources/Resources/IMG_6371.jpg) | On the road | [jamie mink](https://unsplash.com/photos/5Qwz2KyfIBE) | [1072](https://picsum.photos/id/1072/1440/1080) | `306a709c4df998c66f8f31f33a635c4a6be1171f3077e8a00cf40c061bc48d8a` |
| [IMG_6372.jpg](../Sources/Resources/IMG_6372.jpg) | Morning tide | [Annie Spratt](https://unsplash.com/photos/x8R2oSWZRSE) | [1052](https://picsum.photos/id/1052/1440/1080) | `d6569b58d2e99c179923999fb30220ad7b88880ae1d9bf8690d531362ea9cc80` |
| [IMG_6373.jpg](../Sources/Resources/IMG_6373.jpg) | Out past the break | [Tim Marshall](https://unsplash.com/photos/yEOCA6oiVqg) | [1041](https://picsum.photos/id/1041/1440/1080) | `93a15c3160ab0ebc47c701ac353a17285f88505f6aef2c0fd3adb6cc9e2dcd96` |
| [IMG_6374.jpg](../Sources/Resources/IMG_6374.jpg) | Floating | [Marat Gilyadzinov](https://unsplash.com/photos/wpTWYBll4_w) | [1069](https://picsum.photos/id/1069/1440/1080) | `b9cbbbcae597d7734e15a4a5a945fe145e86ba8ba2452e8aea2e1c75e8c94b15` |
| [IMG_6375.jpg](../Sources/Resources/IMG_6375.jpg) | Ready to go | [Matthew Wiebe](https://unsplash.com/photos/U5rMrSI7Pn4) | [1025](https://picsum.photos/id/1025/1440/1080) | `9c1a697c1415650ee685cf332c727b4b8b2096d198edec30eeb119c80ff8757e` |
| [IMG_6376.mp4](../Sources/Resources/IMG_6376.mp4) | Over the Pacific | [Earth Science and Remote Sensing Unit, NASA Johnson Space Center](https://svs.gsfc.nasa.gov/30180/) | NASA 30180 | `5d1dc192c3d3b6a2943a94c367b4cfd8c7aef61f707229f1719748a984d1e9b6` |
| [IMG_6377.jpg](../Sources/Resources/IMG_6377.jpg) | At the river | [Christian Joudrey](https://unsplash.com/photos/mWRR1xj95hg) | [1043](https://picsum.photos/id/1043/1440/1080) | `95941e2dd8e8f1e2fe2c27a38c626f413fb4e6973f4e16c478463c0a5c8d60c1` |
| [IMG_6378.jpg](../Sources/Resources/IMG_6378.jpg) | Golden hour | [Jordan McQueen](https://unsplash.com/photos/93g2k8D1Mi8) | [1037](https://picsum.photos/id/1037/1440/1080) | `197c78a2717a5a1ba6ba09f09084cefa95f4fc17e1ea9f8c000bca3c30098f76` |
| [IMG_6379.jpg](../Sources/Resources/IMG_6379.jpg) | Stars over camp | [Jeremy Thomas](https://unsplash.com/photos/rMmibFe4czY) | [1042](https://picsum.photos/id/1042/1440/1080) | `002df70014158475243841248346a46a020f7f08bf3f6b997c8ab1dc38afe55b` |
| [IMG_6380.jpg](../Sources/Resources/IMG_6380.jpg) | At sea | [Marcelo Quinan](https://unsplash.com/photos/upywS5QFwr8) | [1038](https://picsum.photos/id/1038/1440/1080) | `5dc4daa96be4e056a799cc3b9950a8636223cfe4b04a1c58d1f88920595f57ac` |
| [IMG_6381.jpg](../Sources/Resources/IMG_6381.jpg) | Along the fjord | [Alexey Topolyanskiy](https://unsplash.com/photos/-oWyJoSqBRM) | [1015](https://picsum.photos/id/1015/1440/1080) | `600660b3c40afb88bce7b1b817788f113a678195a7bc0e427e88affdfb3ab004` |
| [IMG_6382.jpg](../Sources/Resources/IMG_6382.jpg) | Island greens | [Mickey O'neil](https://unsplash.com/photos/GSzD6vGIWKM) | [997](https://picsum.photos/id/997/1440/1080) | `45733260cd4bf57df4c5599d3e9feed41637d16291879ffd6430a3cd7cbd09b5` |
| [IMG_6383.jpg](../Sources/Resources/IMG_6383.jpg) | In the canoe | [Roberto Nickson](https://unsplash.com/photos/7BjmDICVloE) | [1011](https://picsum.photos/id/1011/1440/1080) | `d358ac79d09cf9a80a5649112c849ba2d9f2110f6eec3a8ca05522e0c11cae16` |
| [IMG_6384.jpg](../Sources/Resources/IMG_6384.jpg) | The old pier | [Ales Krivec](https://unsplash.com/photos/HkTMcmlMOUQ) | [1051](https://picsum.photos/id/1051/1440/1080) | `fbe2dae45bb5ffe4d6c79c4eeefe78ba8510f7c6b92aefc964349fdbde4bc69d` |
| [IMG_6385.jpg](../Sources/Resources/IMG_6385.jpg) | Above the clouds | [Sebastien Gabriel](https://unsplash.com/photos/2W5LoumSdfw) | [987](https://picsum.photos/id/987/1440/1080) | `a8c7853afe9e004c58d657706d469216f40b3adeb118fa7e37a2f26835fe98b8` |

## Scope

The Apple Photos reference images belong to the research folder only. OpenPhotos bundles no Apple Photos screenshots, Mobbin exports, system sample originals, or contact data. The default catalog contains the 36 media files in the table. Separate examples support the isolated editing tests. Own imports are copied into the app container. Removing an example moves its catalog entry to Recently Deleted and never rewrites the signed app bundle.
