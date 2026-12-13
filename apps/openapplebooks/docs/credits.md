# Publication and recording credits

The [media manifest](media.sha256) contains SHA-256 values for all 22 files in [Sources/Resources](../Sources/Resources). Run `shasum -a 256 -c ../../docs/media.sha256` from that resource directory to verify the distributed bytes.

## Books

These 15 complete EPUBs retain their original contents, metadata and cover artwork. Their filenames use local catalog identifiers. [Standard Ebooks](https://standardebooks.org/about) distributes editions of works it identifies as public domain in the United States and dedicates its own new contributions to the public domain under CC0. Each edition includes its own colophon and publication notices. Check the status of each work in the intended market before redistribution outside the United States.

| File | Title and source | Creator |
| --- | --- | --- |
| `pride.epub` | [Pride and Prejudice](https://standardebooks.org/ebooks/jane-austen/pride-and-prejudice) | Jane Austen |
| `gatsby.epub` | [The Great Gatsby](https://standardebooks.org/ebooks/f-scott-fitzgerald/the-great-gatsby) | F. Scott Fitzgerald |
| `styles.epub` | [The Mysterious Affair at Styles](https://standardebooks.org/ebooks/agatha-christie/the-mysterious-affair-at-styles) | Agatha Christie |
| `garden.epub` | [The Secret Garden](https://standardebooks.org/ebooks/frances-hodgson-burnett/the-secret-garden) | Frances Hodgson Burnett |
| `frankenstein.epub` | [Frankenstein](https://standardebooks.org/ebooks/mary-shelley/frankenstein) | Mary Shelley |
| `gulliver.epub` | [Gulliver’s Travels](https://standardebooks.org/ebooks/jonathan-swift/gullivers-travels) | Jonathan Swift |
| `holmes.epub` | [The Adventures of Sherlock Holmes](https://standardebooks.org/ebooks/arthur-conan-doyle/the-adventures-of-sherlock-holmes) | Arthur Conan Doyle |
| `dorian.epub` | [The Picture of Dorian Gray](https://standardebooks.org/ebooks/oscar-wilde/the-picture-of-dorian-gray) | Oscar Wilde |
| `dalloway.epub` | [Mrs Dalloway](https://standardebooks.org/ebooks/virginia-woolf/mrs-dalloway) | Virginia Woolf |
| `dracula.epub` | [Dracula](https://standardebooks.org/ebooks/bram-stoker/dracula) | Bram Stoker |
| `time.epub` | [The Time Machine](https://standardebooks.org/ebooks/h-g-wells/the-time-machine) | H. G. Wells |
| `treasure.epub` | [Treasure Island](https://standardebooks.org/ebooks/robert-louis-stevenson/treasure-island) | Robert Louis Stevenson |
| `meditations.epub` | [Meditations](https://standardebooks.org/ebooks/marcus-aurelius/meditations/george-long) | Marcus Aurelius, translated by George Long |
| `walden.epub` | [Walden](https://standardebooks.org/ebooks/henry-david-thoreau/walden) | Henry David Thoreau |
| `douglass.epub` | [Narrative of the Life of Frederick Douglass](https://standardebooks.org/ebooks/frederick-douglass/narrative-of-the-life-of-frederick-douglass) | Frederick Douglass |

## Spoken editions

[LibriVox](https://librivox.org/pages/public-domain/) describes its recordings as public domain in the United States. The distribution files use mono AAC at 22,050 Hz, approximately 36 kbps. The source projects below identify the readers. The bundled audio files cover three complete short stories, eight poems and three chapters of one novel.

| Local M4A | Source | Read by | Approximate duration |
| --- | --- | --- | --- |
| `magi` | [The Gift of the Magi by O. Henry](https://librivox.org/the-gift-of-the-magi-by-o-henry/) | Betsie Bush | 13 min 22 s |
| `heart` | [The Tell-Tale Heart by Edgar Allan Poe](https://librivox.org/296), track 10 | Don Morgan | 18 min 9 s |
| `cat` | [The Black Cat by Edgar Allan Poe](https://librivox.org/296), track 1 | Tom Yates | 26 min 58 s |
| `prideAudio01` | [Pride and Prejudice by Jane Austen, version 4](https://librivox.org/4023), chapter 1 | Elizabeth Klett | 5 min 28 s |
| `prideAudio02` | [Pride and Prejudice](https://librivox.org/4023), chapter 2 | Elizabeth Klett | 4 min 56 s |
| `prideAudio05` | [Pride and Prejudice](https://librivox.org/4023), chapter 5 | Elizabeth Klett | 5 min 44 s |

The poetry selections come from [LibriVox Short Poetry Collection 001](https://librivox.org/short-poetry-collection-001/). The complete readings include their introductions. See the [source collection](https://archive.org/details/short_poetry_001_librivox) for the original files. The app draws new covers in SwiftUI.

| File | Track | Title | Author | Reader | Time |
| --- | ---: | --- | --- | --- | ---: |
| `daffodils` | 7 | Daffodils | William Wordsworth | Aldon Hynes | 1:48 |
| `dover` | 9 | Dover Beach | Matthew Arnold | Catharine Eastman | 2:34 |
| `shadow` | 22 | My Shadow | Robert Louis Stevenson | Henry Frigon | 1:36 |
| `kingfishers` | 3 | As Kingfishers Catch Fire | Gerard Manley Hopkins | Dave Foss | 1:40 |
| `kubla` | 16 | Kubla Khan | Samuel Taylor Coleridge | Peter Yearsley | 3:39 |
| `rose` | 18 | The Last Rose of Summer | Thomas Moore | Peter Yearsley | 1:29 |
| `beauty` | 14 | I Died for Beauty, but Was Scarce | Emily Dickinson | Annie Coleman Rothenberg | 1:10 |
| `abou` | 1 | Abou Ben Adhem | Leigh Hunt | Peter Yearsley | 1:48 |

All 61 chapters are indexed in the player. Choosing another chapter or letting playback advance to an uncached chapter requests the corresponding MP3 from the [Internet Archive recording](https://archive.org/details/prideandprejudice_1005_librivox). The player checks the HTTP response, decodability and duration before moving the file into its cache. Playback of a bundled or previously cached chapter can continue offline. No catalog search, annotation, account or library data is sent with the media request.

## Jacket art and interface

The orange book with a coral bookmark is an original app icon. Its [editable SVG](artwork/OpenAppleBooks.svg) supplies the artwork for the [opaque 1024-pixel PNG](../Sources/Resources/Assets.xcassets/AppIcon.appiconset/OpenAppleBooks.png). The app icon is packaged as an asset catalog, separately from the reading-media checksum list.

The [historical portrait of Jane Austen attributed to Cassandra Austen, circa 1810](https://commons.wikimedia.org/wiki/File%3ACassandra_Austen-Jane_Austen%28c.1810%29.jpg) is a public-domain image distributed through Wikimedia Commons. The bundled `AustenPortrait.jpg` is the [source JPEG](https://upload.wikimedia.org/wikipedia/commons/1/18/Cassandra_Austen-Jane_Austen%28c.1810%29.jpg). [AustenJacket.swift](../Sources/AustenJacket.swift) combines this portrait with independently composed typography, color and layout.

The interface uses system typefaces and SF Symbols. The edition summaries and local editorial copy are original. The [reference atlas](atlas.md) links to Apple and Mobbin material for review. The reference screenshots, recorded UI, account information and Apple recordings are outside the app bundle.
