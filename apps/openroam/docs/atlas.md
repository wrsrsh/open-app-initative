# OpenRoam

Take notes on a daily page, connect blocks and rediscover them through backlinks.

This project studies Roam Research · Roam Mobile from Roam Research, Inc.

[Hug project](https://linear.app/taicu/project/openroam-dbc099cdefe5) · [Review recordings on HUG-331](https://linear.app/taicu/issue/HUG-331) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openroam)

## How the experience works

A daily page is a starting point. Blocks give the page structure, and a reference lets a second page show the same thought in a new context. To understand whether a navigation step has worked, keep track of the active graph, the page or focused parent, and the precise block being edited.

Capture observations before deciding what they belong to. Link a phrase to a page, follow its mentions and jump back to the exact paragraph without duplicating the source.

Nested bullet lines, muted indentation guides, blue links and compact page titles make the hierarchy legible. Focus a bullet to work in a smaller outline.

## Method and sources

Give blocks durable identifiers. Index references from actual content. Check indent, split, merge, collapse, date navigation, page renaming and links after relaunch using a separate example graph.

A complete Mobbin catalog has not been verified. Use the linked publisher documentation and App Store images for context. Only score an explicitly matched screen or unobstructed region.

The [publisher listing](https://apps.apple.com/us/app/roam-mobile/id1609277273) identifies Roam Research Inc. and version 1.1.22. The three full-screen publisher views show Quick Capture, an empty Daily Note and the graph list. Compare each with its corresponding initial view. The example date and graph name may differ.

[Roam Research](https://roamresearch.com/) · [Help and demonstrations](https://roamresearch.com/#/app/help/page/2h9V-FtAO)

The listing images support individual visual comparisons only. Their display order does not establish a navigation sequence. The walkthroughs preserve timing and behavior separately.

## Capture and daily notes

### Choose a graph and preserve its data boundary

Switch between two example graphs with the same page title, then return through the recent graphs list. Search for a page present in only one graph.

Give two graphs the same page name and different first lines. Search in each before opening its daily notes. Compare the graph selector, recents, page counts and results. Returning to the first graph should reveal the earlier edits even when the two outlines use identical headings.

Results, quick capture and backlinks are scoped to the selected graph. A graph change never moves a block across the boundary.

[HUG-322](https://linear.app/taicu/issue/HUG-322) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/5e/6c/5b/5e6c5baf-dee2-938e-5752-66eef136cdf7/62d38fc1-aede-47ac-94b2-818ead8e1d22_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.26.png/392x696bb.png)

### Send a thought to a daily note

Open Quick Capture, write a short line and a child, choose a destination date and send once. Open the recent entry and relaunch.

Capture a parent and indented child while a different page is open. Check the selected date immediately before sending. Once the editor clears, open the destination and count the newly appended blocks. A second press during the first save should leave one copy, and an interrupted capture should have an explicit outcome.

One new block tree appears on the intended day. A canceled draft does not appear in recent entries, and rapid taps cannot duplicate the capture.

[HUG-323](https://linear.app/taicu/issue/HUG-323) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/b5/d0/95/b5d09503-c9f3-21bf-54b6-9a544c7761ee/e4a3a265-2808-4142-bf33-7194b148912c_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.34.png/392x696bb.png)

### Traverse the date stream

Create notes for two nonconsecutive days, step backward and forward and open today from another page. Cross a month boundary.

Make the intervening day empty. Distinguish stepping to the adjacent date from jumping to the most recent nonempty page. Compare the label, the body and the page reached through Today. Repeat at a month boundary with the local calendar set to a different time zone.

A date has a stable page identity across launches. An empty day stays editable without creating duplicate pages.

[HUG-324](https://linear.app/taicu/issue/HUG-324) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/5a/8b/bd/5a8bbd9a-8fd5-027e-430e-366be17065ee/2aaa33e5-c735-4120-906f-49269a86bc28_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.30.png/392x696bb.png)

## Outline editing

### Split, indent and fold blocks

Split a sentence at the caret, indent two lines and collapse their parent. Move the parent and then merge two adjacent lines.

Place the caret in the middle of an accented word and split. The suffix should appear in the new row and siblings should keep their order. Indent the next row and close the parent. When it moves, its children must travel with it. Reopen the parent and check the caret at a merge boundary.

Moving a parent moves all descendants. Folding never removes children. Invalid indentation is reversible and cannot produce an outline cycle.

[HUG-325](https://linear.app/taicu/issue/HUG-325) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/5a/8b/bd/5a8bbd9a-8fd5-027e-430e-366be17065ee/2aaa33e5-c735-4120-906f-49269a86bc28_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.30.png/392x696bb.png)

### Zoom into a block and return along the breadcrumb

Descend two levels from a daily note, open one block as the editor root and follow the parent breadcrumb back twice.

Begin at a page with two branches sharing a label. Give only one a grandchild. Zoom through its bullet and follow the path shown above the text. Editing the child while zoomed must be visible in the expanded page after returning. The other branch is a control for accidental title-based navigation.

The root title and children match the focused block. Back navigation returns to the originating scroll position and preserves selection.

[HUG-326](https://linear.app/taicu/issue/HUG-326) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/5a/8b/bd/5a8bbd9a-8fd5-027e-430e-366be17065ee/2aaa33e5-c735-4120-906f-49269a86bc28_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.30.png/392x696bb.png)

### Toggle tasks and reopen the unfinished list

Add an open task inside a project, mark it complete from another view, then reopen it. Search for the same task after relaunch.

A task in the daily outline and its entry in the open-tasks list should lead to the same block. Toggle the state from the list, revisit the parent and change it again. Keep the task’s children intact and verify the reopened state after stopping and relaunching the app.

Task state is shared by every representation. The incomplete list updates once per change and distinguishes canceled work from finished work.

[HUG-327](https://linear.app/taicu/issue/HUG-327) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/b5/d0/95/b5d09503-c9f3-21bf-54b6-9a544c7761ee/e4a3a265-2808-4142-bf33-7194b148912c_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.34.png/392x696bb.png) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/5a/8b/bd/5a8bbd9a-8fd5-027e-430e-366be17065ee/2aaa33e5-c735-4120-906f-49269a86bc28_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.30.png/392x696bb.png)

## Linked thought

### Create wiki links and resolve backlinks

Type a bracketed page name, use completion to link it from a second page, follow the link and inspect references before and after a rename.

Use an unfinished pair of brackets to open suggestions. Select a destination and place two links to it in one paragraph. Inspect the referencing block from the destination before and after a rename. A text occurrence without brackets should remain distinguishable from an explicit link.

Backlinks point to specific source blocks. Links survive page updates and disappear when the source text is removed.

[HUG-328](https://linear.app/taicu/issue/HUG-328) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/5a/8b/bd/5a8bbd9a-8fd5-027e-430e-366be17065ee/2aaa33e5-c735-4120-906f-49269a86bc28_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.30.png/392x696bb.png) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/5e/6c/5b/5e6c5baf-dee2-938e-5752-66eef136cdf7/62d38fc1-aede-47ac-94b2-818ead8e1d22_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.26.png/392x696bb.png)

### Follow a stable block reference and handle deletion

Copy a block reference into another page, edit the original and then remove it. Reopen the referencing page from search.

Copy one block into a second context by reference. Change its text twice, fold the original parent and reopen the other page. A reference can remain useful when its source is hidden from view. After deletion, a missing destination should be distinct from an empty block, and a new block with the same text should keep its own identity.

The reference shows the updated passage. An unavailable source renders a recoverable indicator and cannot resolve to another block.

[HUG-329](https://linear.app/taicu/issue/HUG-329) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/5a/8b/bd/5a8bbd9a-8fd5-027e-430e-366be17065ee/2aaa33e5-c735-4120-906f-49269a86bc28_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.30.png/392x696bb.png)

### Export a graph and reopen a safe copy

Export example data, import it into an empty test graph and compare page titles, block order, links and dates. Try an invalid file.

Start with two dates, an indented task, a page link and a stable block reference. Compare these relationships after a round trip. Follow the reference and make a change in the copy to check that the original graph has not been modified. Reject malformed data before it can replace the open graph.

A valid round trip preserves identity and hierarchy. Invalid input leaves existing content untouched and displays an actionable error.

[HUG-330](https://linear.app/taicu/issue/HUG-330) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/5e/6c/5b/5e6c5baf-dee2-938e-5752-66eef136cdf7/62d38fc1-aede-47ac-94b2-818ead8e1d22_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.26.png/392x696bb.png)

## What to verify in a build

Use the graph, navigation and transfer checks for identity and ordering. Use the UI recording to inspect the path from capture to date to focused block, keyboard behavior and the return from a linked page. A pair of screenshots with the same words cannot distinguish a live reference from duplicated text.

## Publisher material

- [Image 1](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/b5/d0/95/b5d09503-c9f3-21bf-54b6-9a544c7761ee/e4a3a265-2808-4142-bf33-7194b148912c_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.34.png/392x696bb.png) · Send a thought to a daily note · Toggle tasks and reopen the unfinished list
- [Image 2](https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/5a/8b/bd/5a8bbd9a-8fd5-027e-430e-366be17065ee/2aaa33e5-c735-4120-906f-49269a86bc28_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.30.png/392x696bb.png) · Traverse the date stream · Split, indent and fold blocks · Zoom into a block and return along the breadcrumb · Toggle tasks and reopen the unfinished list · Create wiki links and resolve backlinks · Follow a stable block reference and handle deletion
- [Image 3](https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/5e/6c/5b/5e6c5baf-dee2-938e-5752-66eef136cdf7/62d38fc1-aede-47ac-94b2-818ead8e1d22_Simulator_Screen_Shot_-_iPhone_8_Plus_-_2022-03-30_at_16.25.26.png/392x696bb.png) · Choose a graph and preserve its data boundary · Create wiki links and resolve backlinks · Export a graph and reopen a safe copy
