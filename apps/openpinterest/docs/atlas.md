# OpenPinterest

Explore a visual feed and save ideas to searchable boards and sections.

This project studies Pinterest from Pinterest, Inc.

[Hug project](https://linear.app/taicu/project/openpinterest-0fe7fb79d4b7) · [Review recordings on HUG-410](https://linear.app/taicu/issue/HUG-410) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openpinterest)

## How the experience works

The distinctive interaction is a repeatable trip from a visual grid to a detail, into nearby ideas and back to the exact position in the grid. Saving is useful only if the destination is clear and the idea can be found again. The project uses a local profile and a sample collection. It has no password collection or cross-app tracking.

Start from an image and build a collection over several visits. A save has a specific destination, a visible result and an undo path.

A dense two-column grid preserves varied image ratios. Rounded imagery, dark type and one high-contrast red action keep attention on the photograph or artwork.

## Method and sources

Use an original or licensed image catalog. Search by text or subject, follow related images and verify creating boards, moving pins, removing a save, sharing and preserving feed position.

The public Mobbin entries are a partial reference set. Link each observed screen to its page, retain flow order and report missing states separately. App Store artwork supplies context only.

The [publisher listing](https://apps.apple.com/us/app/pinterest/id429047995) identifies Pinterest, Inc. and version 14.47. The linked store illustrations show the product in context. They do not establish a pixel comparison.

[Saving pins](https://help.pinterest.com/en/article/save-pins-on-pinterest) · [Boards](https://help.pinterest.com/en/article/boards) · [Moving pins](https://help.pinterest.com/en/article/move-pins-to-another-board)

The following index covers 23 public Mobbin frames from 6 pages. A number belongs to this guide. The step in a linked flow identifies the original frame within that page.

The comparison set pairs 18 public previews. Steps 005–007 show password entry, 010 shows a notification prompt and 017 shows a tracking prompt. Local profile, reminder and activity controls have distinct behavior and stay outside those comparisons. The organizer attachments below exercise the local boards and have no public preview pair.

## Discovery

### Build the welcome and sample sign-up route

Explore the image mosaic, inspect the sign-up steps and continue with a fictional profile. Exercise invalid input, keyboard dismissal and back navigation.

The reference begins with a mosaic. The first action leads through three short forms. The example keeps the rhythm of the steps and asks for a local profile name in place of a password. Compare the progress rule, field focus, keyboard and back route separately. A substituted form has its own behavior and should remain unscored against a password form.

The current step and Next state match the input. The sample session requests no real password or sign-in code. An interrupted setup leaves a recoverable draft.

[HUG-402](https://linear.app/taicu/issue/HUG-402) · [Mobbin flow, steps 1, 2, 3, 4, 5, 6, 7, 8, 9](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/29/2d/51/292d512e-65a2-71c6-ebc0-95306c5b0e01/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_1.png/320x480bb.jpg)

### Choose topics and enter the first personalized feed

Skip optional profile information, select a region, choose five topics and remove one. Restore the fifth choice, continue through personalization and decline optional tracking.

Start with no selections and observe the count needed to advance. Choose enough topics, remove the last choice and check the disabled state. Add it back and proceed. Observe the placeholder layout, the first revealed card and the transition into the feed. A local explanation is separate from a native tracking permission.

The count and selected states agree. Skipped settings do not block entry to the feed. The first set of images reflects the actual choices.

[HUG-403](https://linear.app/taicu/issue/HUG-403) · [Mobbin flow, steps 10, 11, 12, 13, 14, 15, 16, 17, 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1e/e8/4b/1ee84b52-9c1c-b8f5-3cac-3758633720a1/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_2.png/320x480bb.jpg)

### Browse a variable-height image grid

Scroll across several rows, open a tall image, return with a gesture and switch between home categories. Rotate or enlarge text on a small display.

Find a tall image with a short neighbor. Scroll until just one upper corner remains visible, open the image and return. Compare the crop, widths and relative position of the adjacent column. Repeat with a missing image and enlarged text. Reserving the original media bounds helps keep the rest of the grid still.

The grid preserves aspect ratios and scroll position. Decoded images do not jump between columns. A failed image retains a helpful accessible placeholder.

[HUG-404](https://linear.app/taicu/issue/HUG-404) · [Mobbin flow, steps 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80) · [Mobbin screen](https://mobbin.com/explore/screens/c0cb3ce0-e3e2-4ad9-ae5d-4f11fea129e3) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1e/e8/4b/1ee84b52-9c1c-b8f5-3cac-3758633720a1/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_2.png/320x480bb.jpg)

## Pin exploration

### Follow a detail view and related images

Open a pin with creator details, expand its description, visit a related image and return twice. Close from the full-screen viewer and inspect the feed.

Open a card, reveal its full description and visit its creator. Continue into a related idea before going back twice. Identify the item with its caption and creator, since related photos can have nearly identical colors. Inspect which object remains selected in the grid when the detail is dismissed.

The detail remains tied to its original source, and Back restores each previous selection. Save state is consistent between feed and detail.

[HUG-405](https://linear.app/taicu/issue/HUG-405) · [Mobbin screen](https://mobbin.com/explore/screens/345bf3a1-a6c7-4dd5-91a1-09b1a6aa36ce) · [Mobbin screen](https://mobbin.com/explore/screens/26e43cf2-1909-430e-a47d-004b4cac71ad) · [Publisher image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/92/9d/a7/929da7c2-8ac6-ebf9-a396-3643f66a668a/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_5.png/320x480bb.jpg) · [Publisher image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f6/3d/49/f63d4918-f3da-9c0e-ef73-b74692e44769/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_6.png/320x480bb.jpg)

### Search visually and refine a text query

Search by object or color, edit the query, try a filter with no matches and clear it. Follow a related search from a pin.

Select a color region on a photo and inspect the suggested images. Refine with a keyword, add a color filter that returns nothing and clear the filter. The recovered search should retain the keyword. Check that the clear control is individually reachable even when its container also has an accessibility label.

Results reflect all active filters, search history can be removed and clearing the query restores discovery. Any offline visual matching is described accurately.

[HUG-406](https://linear.app/taicu/issue/HUG-406) · [Mobbin screen](https://mobbin.com/explore/screens/345bf3a1-a6c7-4dd5-91a1-09b1a6aa36ce) · [Mobbin screen](https://mobbin.com/explore/screens/c0cb3ce0-e3e2-4ad9-ae5d-4f11fea129e3) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/b7/ff/97/b7ff979f-e5b3-27ca-44db-d22643178178/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_3.png/320x480bb.jpg) · [Publisher image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/82/eb/38/82eb38bf-f8f4-46ff-ac30-a5f258c10cba/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_4.png/320x480bb.jpg)

## Boards and creation

### Create a board, choose a section and undo a save

Use Save on a pin, create a named board and add a section. Save again, then move one pin to another board and undo the move.

Save one item to a new board. Add a section, move the item into it and then move the item to a different board. Follow the short undo action and check the contents of both boards. A saved item and its position within the board are different pieces of state.

The target board displays one membership and the right cover. Counts, saved controls and undo stay consistent after restart.

Use **Organize** on a board to move or copy several pins together. Select all applies only to the open section when a section is active. Moving within one board keeps each pin’s saved date and position. Moving to another board removes every selected pin from the source. Copy leaves the originals in place. A pin already on the destination board keeps its section and never creates a duplicate.

The sample **Color studies** board has four pins. **Weekend plans** has five, including one shared pin. Review the two count changes, the new thumbnails and the one existing pin. Adding pins from a secret board to a board without that flag requires a fresh acknowledgment. This choice applies to the current review only. Both boards stay on this device. Cancel leaves the previous undo available.

The app writes both boards and a single undo snapshot together. Undo is available in the brief confirmation or in **Saved → Profile options** after relaunch until the next board edit replaces it. If saving fails, the previous library and undo stay intact.

| Focused UI test | Planned attachments | Expected result |
| --- | --- | --- |
| `testOrganizeMoveAndUndoAfterLaunch` | 083–089 | Review a four-pin move twice, confirm the destination contains eight pins, then restore four and five across launches. |
| `testOrganizeCopyAndCancel` | 090–092 | Cancel first. Copy three new pins, retain four originals and disable a repeat copy. |
| `testOrganizeSectionAndScopedSelection` | 093–095 | Move two pins into Study, reopen the section and select only those two pins. |

[HUG-407](https://linear.app/taicu/issue/HUG-407) · [Mobbin screen](https://mobbin.com/explore/screens/345bf3a1-a6c7-4dd5-91a1-09b1a6aa36ce) · [Mobbin screen](https://mobbin.com/explore/screens/8f0827ee-f4d1-440e-9d73-4e5c5c0719fd) · [Mobbin screen](https://mobbin.com/explore/screens/26e43cf2-1909-430e-a47d-004b4cac71ad) · [Publisher image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f6/3d/49/f63d4918-f3da-9c0e-ef73-b74692e44769/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_6.png/320x480bb.jpg)

### Arrange a local collage and cancel a draft

Select two images, adjust their order and placement, add a text label, preview and save the draft locally. Discard an unrelated draft.

Start a collage after the creation menu has dismissed. Add and move two visual pieces, change stacking order and undo. Close the editor, choose to keep the draft and inspect it after a restart. A second draft can be discarded without disturbing the first. Confirm that cancellation does not publish anything.

The saved arrangement preserves its transforms, and canceled edits leave the first draft intact. No item is published externally.

[HUG-408](https://linear.app/taicu/issue/HUG-408) · [Mobbin screen](https://mobbin.com/explore/screens/93e1f031-11be-429d-b0c3-10db99f87c7c) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/b7/ff/97/b7ff979f-e5b3-27ca-44db-d22643178178/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_3.png/320x480bb.jpg)

### Review profile content and board privacy

Open Created and Saved, edit a board title, change its visibility and confirm the local deletion of an example board.

Compare the Created and Saved tabs. Rename a board, change its local privacy flag and inspect the list on the next launch. Cancel one deletion, then delete the board and check a surviving board containing the same item. Verify that its media still opens and that a separate profile has not changed.

Profile counts update with the library. Removing a board leaves pins saved elsewhere intact. Visibility is a local state unless a live service is explicitly configured.

[HUG-409](https://linear.app/taicu/issue/HUG-409) · [Mobbin screen](https://mobbin.com/explore/screens/8f0827ee-f4d1-440e-9d73-4e5c5c0719fd) · [Publisher image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f6/3d/49/f63d4918-f3da-9c0e-ef73-b74692e44769/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_6.png/320x480bb.jpg)

## What to verify in a build

Keep the keyboard and system dialogs in the walkthrough. Use the matched preview subset for visual measurements and separate demonstrations for local profile setup, consent explanations, collage tools and recovery. Check taps through the real menu, the two column positions after Back and the item count on both sides of an undo.

## Publisher material

- [Image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/29/2d/51/292d512e-65a2-71c6-ebc0-95306c5b0e01/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_1.png/320x480bb.jpg) · Build the welcome and sample sign-up route
- [Image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1e/e8/4b/1ee84b52-9c1c-b8f5-3cac-3758633720a1/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_2.png/320x480bb.jpg) · Choose topics and enter the first personalized feed · Browse a variable-height image grid
- [Image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/b7/ff/97/b7ff979f-e5b3-27ca-44db-d22643178178/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_3.png/320x480bb.jpg) · Search visually and refine a text query · Arrange a local collage and cancel a draft
- [Image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/82/eb/38/82eb38bf-f8f4-46ff-ac30-a5f258c10cba/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_4.png/320x480bb.jpg) · Search visually and refine a text query
- [Image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/92/9d/a7/929da7c2-8ac6-ebf9-a396-3643f66a668a/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_5.png/320x480bb.jpg) · Follow a detail view and related images
- [Image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f6/3d/49/f63d4918-f3da-9c0e-ef73-b74692e44769/260630_H2-App-Store-Update_EN_iOSApp_Image-Designed_1320x2868_iPhone-6.9_Holiday_6.png/320x480bb.jpg) · Follow a detail view and related images · Create a board, choose a section and undo a save · Review profile content and board privacy

## Screen notes

### Flow 1 · Pinterest iOS Onboarding Flow

**[001 · Step 1 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** A loose mosaic of photos fades toward a central logo and welcome title. A large colored sign-up action appears above sign-in and a small terms line.

**[002 · Step 2 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The first form has a back chevron and a centered sign-up label. An empty email field is active. A progress rule and next button sit directly above the keyboard.

**[003 · Step 3 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The field contains an address and has a clear affordance. The next action has focus while the keyboard remains open.

**[004 · Step 4 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** A loading indicator appears just above the action. The populated first form is still visible during validation.

**[005 · Step 5 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The second step asks for a password and exposes a visibility option. The step marker has advanced while the lower keyboard area is clear.

**[006 · Step 6 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The password field has focus and the alphabetic keyboard has returned. The visibility setting sits below the field.

**[007 · Step 7 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The entered value is concealed in this public capture. The visibility choice is marked and the next control is highlighted.

**[008 · Step 8 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** A name with an edit affordance appears above the age question. The active numeric field and number pad occupy the final sign-up step.

**[009 · Step 9 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The age field contains an example value and has a clear control. Focus is on the full-width lower button.

**[010 · Step 10 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** A native notification prompt dims a short set of optional profile choices. Its two system decisions interrupt the form.

**[011 · Step 11 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The prompt is gone. One profile choice is highlighted while its siblings remain neutral. A small arrow indicates continuation.

**[012 · Step 12 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The country screen lists a single current selection with a disclosure chevron. An action remains at the bottom of an otherwise open white field.

**[013 · Step 13 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** A dense three-column topic grid asks the visitor to choose interests. The upper right action is disabled. Some interest tiles are being selected.

**[014 · Step 14 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** Enough tiles now have dark overlays and small checkmarks to continue. The top-right button has turned red.

**[015 · Step 15 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** A lavender panel holds a blue explanation and pale masonry placeholders. A dark progress line is starting to grow along the top.

**[016 · Step 16 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The explanation advances. A central photograph appears above the placeholders and the upper line is close to complete.

**[017 · Step 17 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The two-column feed is visible beneath a native tracking prompt. The upper tab row and lower navigation stay visible behind the system sheet.

**[018 · Step 18 of 18](https://mobbin.com/explore/flows/2925f408-9a22-43bc-a279-617e7cd35d80)** The sheet has gone and the main feed is fully visible. The first two photos have different heights. A smaller image begins immediately beneath the shorter one.

### Page 2 · Pinterest iOS Screen

**[019 · Individual capture](https://mobbin.com/explore/screens/345bf3a1-a6c7-4dd5-91a1-09b1a6aa36ce)** A room photograph occupies almost the entire display. Colored marks sit on parts of the scene and a red Save button stays at the top right.

### Page 3 · Pinterest iOS Screen

**[020 · Individual capture](https://mobbin.com/explore/screens/93e1f031-11be-429d-b0c3-10db99f87c7c)** A pale dotted canvas contains an illustrated collage lesson. Undo, redo and navigation controls sit above it. A small tool palette runs along the bottom.

### Page 4 · Pinterest iOS Detailed Image View

**[021 · Individual capture](https://mobbin.com/explore/screens/c0cb3ce0-e3e2-4ad9-ae5d-4f11fea129e3)** A full-screen dark video view keeps the browse and watch tabs visible. A follow action and red save control float above the lower navigation.

### Page 5 · Pinterest iOS Screen

**[022 · Individual capture](https://mobbin.com/explore/screens/8f0827ee-f4d1-440e-9d73-4e5c5c0719fd)** A circular profile picture leads into the name, short biography and edit action. Two content tabs separate created material from saved items.

### Page 6 · Pinterest iOS Screen

**[023 · Individual capture](https://mobbin.com/explore/screens/26e43cf2-1909-430e-a47d-004b4cac71ad)** A product sheet extends over a room photograph. The title, price, description and source sit above two large actions to visit or save.
