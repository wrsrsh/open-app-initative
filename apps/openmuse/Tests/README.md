# OpenMuse checks

From the root of the repository, run `sh apps/openmuse/Tests/run.sh` on macOS or Linux with Swift 6. The script builds in a temporary directory under `/tmp` and removes its executable and module cache on exit. Test archives, sample files and incoming shares use separate temporary directories.

## Portable checks

- Move a card under zoom, resize it, undo and redo. Switch boards and check that their viewports survive a save and a change of screen size.
- Place the same card in several locations, remove just one link and follow the original through search. A deep board copy has independent edits and shared immutable attachment data.
- Send a captioned image to a board and a plain note to the inbox. Check the timestamp, retained asset, duplicate rejection and recovery after a failed index write.
- Keep a page or a text selection from a document. Follow a second excerpt back to its source and reject broken links and cycles.
- Check the original ink drawings and the WAV example, including the six seconds of audio, nine notes and silent gaps. Verify that a temporary copy can be removed without modifying its source.
- Check all combinations of offline speech support, service availability and consent. Incomplete recognition results leave the previous annotation intact.

## Device walkthroughs

The `OpenMuseUITests` target creates a separate workspace with `-checkpoints` and starts each journey using `-fresh`. Relaunches inside a journey reuse that workspace. The test share queue and capture order are separate from those used in the app.

| Journey | What to inspect |
| --- | --- |
| `testCaptionedImageToBoardAndCloseEmptyDraft` | Cancel an attachment, then send an original illustration with a caption to a named board. Follow its timestamped entry after relaunch. |
| `testKeepFieldPageInInboxAndPlaceOnBoard` | Read both pages, zoom into the second, keep it and place it on a board. The source still opens on page one. |
| `testImportPDFPageReferenceAndLocalLink` | Import the generated PDF through the same file validation and copy path as a local document, cancel a second import and reopen a page and URL. |
| `testZoomMoveResizeAndRestoreView` | Check screen coordinates before and after zoom, drag, resize and restoration. |
| `testSearchLinkEditAndRemovePlacement` | Follow one nested note through two boards. Removing a placement preserves the edited note. |
| `testAudioDraftSurvivesDenialAndRelaunch` | Decline the simulator microphone request. Keep the edited annotation, reopen the audio and seek within it. |
| `testFileTranscriptionPreservesAudioAndNotes` | Choose a saved recording and request offline transcription. Inspect the actual service response and reopen both the original and its separately annotated copy. |

## Audio evidence

The two audio journeys are simulator-only. They use a six-second synthesized bird-call example with a written annotation. The test never treats that annotation as speech recognition output. A permission prompt is declined if it appears. An unsupported or denied service can demonstrate recovery while leaving recognition accuracy unverified.

For a live check on a supported device, record a spoken sentence with consent or choose a local recording from Files. Play it before requesting transcription. Check that a returned transcript matches the recording and confirm that declining a replacement keeps the original text. OpenMuse checks [local recognition support](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportsondevicerecognition) and [service availability](https://developer.apple.com/documentation/speech/sfspeechrecognizer/isavailable) before submitting a [file request](https://developer.apple.com/documentation/speech/sfspeechurlrecognitionrequest) with on-device recognition required.
