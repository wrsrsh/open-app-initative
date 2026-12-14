# OpenMuse

Think spatially with cards, nested boards, ink and related material.

This project studies Muse · now Allume from Milestone Made, LLC.

[Hug project](https://linear.app/taicu/project/openmuse-3c57357ee2e0) · [Review recordings on HUG-419](https://linear.app/taicu/issue/HUG-419) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openmuse)

## How the experience works

Place two related ideas near each other, leave the board and come back. The relationship depends on position as much as on the words on the cards. Navigation needs to preserve scale, selection and the surrounding landmarks while a board changes from an overview to a detailed workspace.

Put fragments next to one another before settling on a structure. Zoom into a board, rearrange its contents and come back to the same position on its parent.

A warm background, light card shadows and sparse controls leave space for material. Scale and movement should preserve the sense of place across nested boards.

## Method and sources

Persist board transforms and card identities. Exercise dragging under zoom, text editing, ink, links, nested navigation and recovery. Separate historical Muse behavior from the current Allume release.

A complete Mobbin catalog has not been verified. Use the linked publisher documentation and App Store images for context. Only score an explicitly matched screen or unobstructed region.

The [publisher listing](https://apps.apple.com/us/app/allume-for-focused-thinking/id1501563902) identifies Milestone Made, LLC and version 4.0.2. The linked store illustrations show the product in context. They do not establish a pixel comparison.

[Muse 2.0](https://allume.com/memos/2022-05-dive-into-big-ideas-with-muse-2.0/) · [Allume](https://allume.com/) · [Release history](https://allume.com/updates/)

The available public pages did not establish a matching Mobbin sequence. Start with the publisher links below. Keep original walkthroughs as behavioral evidence until the same state can be identified in a reference.

## Capture

### Collect a thought without opening a board

Enter a text note, attach a sample photo and choose a destination from the capture sheet. Open Capture again and inspect recent entries.

A quick capture begins with the thing being saved. Leave the board closed, give a note a short first line and send it to the inbox. The destination and the time of the new entry are more useful to inspect than a generic success message. When a board is open, repeat the capture and check its destination explicitly.

The accepted payload is visible once with a timestamp. Closing an empty entry leaves the inbox unchanged.

[HUG-411](https://linear.app/taicu/issue/HUG-411) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/f4/7a/7e/f47a7e3b-ab24-90de-0847-db4bba627581/495b7469-ced4-4b99-b5da-7e075b52644e_iPhone_6.5_-_11.jpg/320x480bb.jpg) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/a8/f1/33/a8f1332b-1fa9-416e-8268-0c70a7a3add4/9417cfeb-36c8-419d-a1d2-88d9f85eb8bb_iPhone_6.5_-_13.jpg/320x480bb.jpg)

### Bring an image, URL or file into a board

Select a sample from Files, place a link beside it and cancel a second import. Simulate an inaccessible document or unsupported type.

Open the same image once from Files and once through the sharing extension. Keep the source picker out of the way while checking the resulting cards. Inspect placement, aspect ratio, title and source separately. A cancelled import must not add an empty card. An unavailable file needs a route back to the board.

The local copy remains available after a relaunch. A refused item gives a recoverable explanation without erasing the first one.

[HUG-412](https://linear.app/taicu/issue/HUG-412) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/a7/a6/f5/a7a6f55f-049f-5519-9204-53f5ea817130/4fa1dce5-58fc-45da-98ce-ac0eeda0ec1b_iPhone_6.5_-_12.jpg/320x480bb.jpg) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/a8/f1/33/a8f1332b-1fa9-416e-8268-0c70a7a3add4/9417cfeb-36c8-419d-a1d2-88d9f85eb8bb_iPhone_6.5_-_13.jpg/320x480bb.jpg)

### Handle an audio thought and its transcript

Create a short audio note, stop it and reopen the saved item. Exercise denied recording permission and edit a supplied text transcript.

Compare a short recording, an edited transcript and a note containing only the same text. The playhead belongs to the audio item. Editing its transcript must preserve duration and playback position. Exercise denial without creating a blank recording or losing the typed thought.

Microphone capture is explicit and stops on interruption. The user can keep the original recording, a text note or both.

[HUG-413](https://linear.app/taicu/issue/HUG-413) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/a8/f1/33/a8f1332b-1fa9-416e-8268-0c70a7a3add4/9417cfeb-36c8-419d-a1d2-88d9f85eb8bb_iPhone_6.5_-_13.jpg/320x480bb.jpg)

## Spatial workspace

### Move and resize cards under zoom

Place several overlapping text and image cards. Zoom in, drag the lower card, resize it, pan and zoom out again.

Use a short text card as a fixed landmark. Double the apparent scale, move a neighboring card a measured distance and zoom out. Inspect their distance in board coordinates. A resize should keep the opposite corner anchored. Pan from empty space to confirm that navigation does not drag the last selection.

The grabbed point stays anchored to the finger. Card coordinates are stable in board space. Undo restores the old size and stacking order.

[HUG-414](https://linear.app/taicu/issue/HUG-414) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/f4/7a/7e/f47a7e3b-ab24-90de-0847-db4bba627581/495b7469-ced4-4b99-b5da-7e075b52644e_iPhone_6.5_-_11.jpg/320x480bb.jpg)

### Navigate nested boards and return to the same location

Create a child board, place a note inside and descend another level. Return by breadcrumb and drag the child card on its parent.

Choose two different zoom levels on the parent and child. Descend into a grandchild, change the current selection and return one level at a time. The destination’s previous view matters. Moving a child board’s card changes the parent layout but should leave the child’s contents alone.

Each board retains its viewport and items. A board cannot be dropped inside its own descendant. Back returns to the expected parent.

[HUG-415](https://linear.app/taicu/issue/HUG-415) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/f4/7a/7e/f47a7e3b-ab24-90de-0847-db4bba627581/495b7469-ced4-4b99-b5da-7e075b52644e_iPhone_6.5_-_11.jpg/320x480bb.jpg)

### Sketch directly around related material

Draw an arrow between two notes, switch back to navigation, zoom the board and undo the last stroke.

Start an ink stroke in whitespace and cross a card edge. Open another tool, pan, zoom and inspect the endpoints. Undo the stroke after the viewport change. Check that both cards remain in place and that cancelling a new stroke does not remove the previous one.

Ink follows board coordinates and never becomes an accidental pan. Erasing a mark leaves adjacent cards intact.

[HUG-416](https://linear.app/taicu/issue/HUG-416) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/f4/7a/7e/f47a7e3b-ab24-90de-0847-db4bba627581/495b7469-ced4-4b99-b5da-7e075b52644e_iPhone_6.5_-_11.jpg/320x480bb.jpg)

## Retrieval and export

### Find a card and follow a cross-board reference

Search for text inside a nested note, open the result and link it into another board. Edit the original and then delete the link.

Look for one distinctive word in a note inside a child board. A useful result names its containing board, opens with enough neighborhood visible and distinguishes a link from the original card. After editing the source, inspect the linked view. Remove only that reference and return through search.

A matching card opens in context. A reference targets the original item, and removing the reference does not delete its source.

[HUG-417](https://linear.app/taicu/issue/HUG-417) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/f4/7a/7e/f47a7e3b-ab24-90de-0847-db4bba627581/495b7469-ced4-4b99-b5da-7e075b52644e_iPhone_6.5_-_11.jpg/320x480bb.jpg)

### Duplicate, export and recover a workspace

Duplicate an example board, export a snapshot and reenter the original after restart. Try loading an invalid local copy.

Duplicate a board with a nested child and a borrowed link. Change the duplicate and inspect its source. Compare the board boundary, ink, images and text in the exported snapshot. Recover from a broken import with the previous workspace and its viewport still usable.

The duplicate can be edited independently. Export boundaries include the intended material. An invalid file cannot replace the active workspace.

[HUG-418](https://linear.app/taicu/issue/HUG-418) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/a7/a6/f5/a7a6f55f-049f-5519-9204-53f5ea817130/4fa1dce5-58fc-45da-98ce-ac0eeda0ec1b_iPhone_6.5_-_12.jpg/320x480bb.jpg) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/a8/f1/33/a8f1332b-1fa9-416e-8268-0c70a7a3add4/9417cfeb-36c8-419d-a1d2-88d9f85eb8bb_iPhone_6.5_-_13.jpg/320x480bb.jpg)

## What to verify in a build

Use the inbox, nested board, ink, export and privacy recordings to inspect visible behavior. Save the card positions before and after moving them. Review a share-extension handoff with both the host and extension installed, and distinguish a provided transcript from any live speech recognition. Original stage captures remain unpaired until an equivalent reference is available.

## Publisher material

- [Image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/f4/7a/7e/f47a7e3b-ab24-90de-0847-db4bba627581/495b7469-ced4-4b99-b5da-7e075b52644e_iPhone_6.5_-_11.jpg/320x480bb.jpg) · Collect a thought without opening a board · Move and resize cards under zoom · Navigate nested boards and return to the same location · Sketch directly around related material · Find a card and follow a cross-board reference
- [Image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/a7/a6/f5/a7a6f55f-049f-5519-9204-53f5ea817130/4fa1dce5-58fc-45da-98ce-ac0eeda0ec1b_iPhone_6.5_-_12.jpg/320x480bb.jpg) · Bring an image, URL or file into a board · Duplicate, export and recover a workspace
- [Image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/a8/f1/33/a8f1332b-1fa9-416e-8268-0c70a7a3add4/9417cfeb-36c8-419d-a1d2-88d9f85eb8bb_iPhone_6.5_-_13.jpg/320x480bb.jpg) · Collect a thought without opening a board · Bring an image, URL or file into a board · Handle an audio thought and its transcript · Duplicate, export and recover a workspace
