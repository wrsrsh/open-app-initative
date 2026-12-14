# OpenIAWriter

Write plain-text Markdown with a library, focus tools, live document preview and export.

This project studies iA Writer from Information Architects AG.

[Hug project](https://linear.app/taicu/project/openiawriter-b36010b44122) · [Review recordings on HUG-321](https://linear.app/taicu/issue/HUG-321) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openiawriter)

## How the experience works

The first important transition happens when the library gives way to a sheet of text. The file’s name and location establish where the next sentence will be saved. The controls nearest the keyboard act on that sentence. Preview, document structure and export each offer a different reading of the same source.

Keep words at the center. The library retrieves a file, the editor preserves its source and the preview shows how it reads when typeset. A short fragment must stay a useful file outside the app.

Restrained monochrome typography, a bright insertion point, short toolbars and a broad writing column. Focused text stays crisp while surrounding lines recede.

## Method and sources

Use real text files and reversible edits. Check headings, links, punctuation, sentence boundaries, autosave, on-device files, sharing and a clean return to the cursor.

A complete Mobbin catalog has not been verified. Use the linked publisher documentation and App Store images for context. Only score an explicitly matched screen or unobstructed region.

The [publisher listing](https://apps.apple.com/us/app/ia-writer-focused-writing/id775737172) identifies Information Architects AG and version 8.2.5. The linked store illustrations show the product in context. They do not establish a pixel comparison.

[Quick tour](https://ia.net/writer/how-to/quick-tour) · [Syntax highlighting](https://ia.net/writer/support/editor/syntax-highlight?platform=iphone) · [Export](https://ia.net/writer/support/preview/export-share-print?platform=iphone)

The available public pages did not establish a matching Mobbin sequence. Start with the publisher links below. Keep original walkthroughs as behavioral evidence until the same state can be identified in a reference.

## Library and files

### Create, name and reopen a Markdown document

Create a text file from an empty folder. Write a first line, rename the file and switch documents while the keyboard is still open.

Start inside a folder that already contains a document. Create a sibling, type a heading and a second paragraph and leave the caret between two words. Reopen it from the library and from search. Look at the title, visible text and the current folder after closing the keyboard. A change of title must not leave two copies behind.

The library and editor agree on the name and contents. A rapid relaunch restores the last committed text and does not create two documents.

[HUG-312](https://linear.app/taicu/issue/HUG-312) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/e5/a1/3b/e5a13b1b-fce8-6158-fe6b-5a2e78debe88/iPhone__U00286.9-inch_U0029_01.png/320x480bb.jpg) · [Publisher image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/d9/aa/97/d9aa9752-2561-a60b-d2fd-658245b7e015/iPhone__U00286.9-inch_U0029_05.png/320x480bb.jpg)

### Organize documents without breaking navigation

Build nested folders, move a note, favorite it and look it up by both title and body text. Remove the favorite, then cancel deletion.

Use two similarly named documents in different folders. Pin just one and move it to a third folder. A result in Favorites should still address the moved file. Once it has been unpinned, clear search and return to its real parent. Check that cancelling the destructive action leaves both siblings intact.

The result opens the same file. Moving documents preserves their contents. Name conflicts and empty searches have an explicit recovery path.

[HUG-313](https://linear.app/taicu/issue/HUG-313) · [Publisher image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/d9/aa/97/d9aa9752-2561-a60b-d2fd-658245b7e015/iPhone__U00286.9-inch_U0029_05.png/320x480bb.jpg)

### Round trip text between Files and the editor

Import a UTF-8 sample containing accents, emoji and Markdown punctuation. Share the edited document, reopen the result and cancel a second import.

Use a small UTF-8 draft with a decomposed accent, a curly quote, a list and a final blank line. The system chooser temporarily owns the foreground. Confirm a successful return by comparing the text that comes back from the exported file. On cancellation, compare the original document name and selection before making a new edit.

Content remains intact across import and export. A conflict cannot overwrite an unrelated file without an explicit action.

[HUG-314](https://linear.app/taicu/issue/HUG-314) · [Publisher image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/d9/aa/97/d9aa9752-2561-a60b-d2fd-658245b7e015/iPhone__U00286.9-inch_U0029_05.png/320x480bb.jpg) · [Publisher image 10](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f9/0a/98/f90a98ae-999a-d4c5-5191-78bae3b2abc1/iPhone__U00286.9-inch_U0029_10.png/320x480bb.jpg)

## Writing surface

### Format a selection and undo typing

Select a phrase and apply emphasis, a heading, a task list and a link using the accessory controls. Continue typing with a hardware keyboard and undo the last operation.

Place punctuation just outside the range. Emphasis should enclose the selected letters, while a heading works on its line and a task marker belongs at the start. Try an empty selection as well. Inspect the insertion point between delimiters, the first undo step, and how much of the paragraph remains visible above the accessory row.

Each action changes only the intended source range. Undo restores text and the cursor. Empty selections put the caret between delimiters.

[HUG-315](https://linear.app/taicu/issue/HUG-315) · [Publisher image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/8d/86/5b/8d865bb5-6b6d-a52a-1949-a8e29db4b539/iPhone__U00286.9-inch_U0029_04.png/320x480bb.jpg) · [Publisher image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/6c/1a/2c/6c1a2cb8-b787-dc2c-fa24-23237f326431/iPhone__U00286.9-inch_U0029_06.png/320x480bb.jpg)

### Follow the active sentence and paragraph

Switch sentence and paragraph focus on a page with quotes, punctuation and a long wrapped paragraph. Move the caret across an empty line and rotate the display.

Wrap one long sentence over three display lines. Switching focus modes should follow the meaning of the text across those lines. Move through a quotation, an empty paragraph and the last character in the file. The insertion point should stay in view even as the keyboard height changes.

The active passage stays readable while surrounding text fades. The selection stays in view, and turning focus off leaves the original text untouched.

[HUG-316](https://linear.app/taicu/issue/HUG-316) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/e5/a1/3b/e5a13b1b-fce8-6158-fe6b-5a2e78debe88/iPhone__U00286.9-inch_U0029_01.png/320x480bb.jpg) · [Publisher image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/8d/86/5b/8d865bb5-6b6d-a52a-1949-a8e29db4b539/iPhone__U00286.9-inch_U0029_04.png/320x480bb.jpg) · [Publisher image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/d8/17/fc/d817fc7d-2267-75b3-f052-d2c08a90b270/iPhone__U00286.9-inch_U0029_08.png/320x480bb.jpg)

### Inspect style and syntax highlights

Turn on two syntax categories, repeat a word deliberately, and toggle style warnings. Use a language without available analysis and return to the original document.

Check one deliberate repetition in prose and the same text inside a code span. Observe how the tinted marks coexist with a user selection. Disable each analysis in turn and compare the stored characters with the original source. A change of appearance is a useful second pass because a visible warning on paper can become faint on dark gray.

Annotations never become part of saved Markdown. The app describes the analysis available on the device and avoids unsupported authorship claims.

[HUG-317](https://linear.app/taicu/issue/HUG-317) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/5f/54/23/5f542353-32ba-a833-4fe1-67f49a054930/iPhone__U00286.9-inch_U0029_02.png/320x480bb.jpg) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/75/3d/d1/753dd11e-a0f3-6d82-6541-331e449c9cbf/iPhone__U00286.9-inch_U0029_03.png/320x480bb.jpg) · [Publisher image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/8d/86/5b/8d865bb5-6b6d-a52a-1949-a8e29db4b539/iPhone__U00286.9-inch_U0029_04.png/320x480bb.jpg)

## Preview and export

### Read and follow a document link

Enter a wiki link, choose an existing document, then follow a missing link. Rename the destination and return to the original paragraph.

Open an existing target from a paragraph with two links, then go back to the same position and follow the other one. Verify the destination before creating anything. After renaming a document, inspect the stored markup to distinguish a changed title from a link that still points to an absent name.

Open links resolve predictably. A missing target can be created or canceled, and back navigation preserves the current draft.

[HUG-318](https://linear.app/taicu/issue/HUG-318) · [Publisher image 7](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/d3/ca/53/d3ca5388-8d8d-9297-6b69-6d5fb5c9a576/iPhone__U00286.9-inch_U0029_07.png/320x480bb.jpg)

### Render a combined document and recover from a cycle

Include a second local text document in a draft. Change its heading, add a missing file and create a mutual include while preview is visible.

Use a short main document, a nested include and an ordinary line after it. Open preview, edit the child, and repeat the preview. A failure at one include should leave the following line readable. A direct self-reference and a two-file loop require separate checks because they take different routes through the resolver.

Preview updates with the source. The resolver reports a missing or cyclic include without hanging or overwriting the draft.

[HUG-319](https://linear.app/taicu/issue/HUG-319) · [Publisher image 9](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1c/4c/4d/1c4c4de3-5c29-1f42-85bf-5beab1325f99/iPhone__U00286.9-inch_U0029_09.png/320x480bb.jpg)

### Share typeset output and inspect statistics

Preview a long document with headings, lists and quoted text. Change typography, review word and reading counts and export a formatted copy.

Start with enough text to fill several printed pages. Compare the order of headings, list indentation, paragraph spacing, link text and hard page breaks. The share sheet can be dismissed safely. A second export should open independently, with its own readable text and intact accents.

The output is readable with sensible page breaks and preserved links. Counts follow the visible text, and returning to edit restores the insertion point.

[HUG-320](https://linear.app/taicu/issue/HUG-320) · [Publisher image 10](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f9/0a/98/f90a98ae-999a-d4c5-5191-78bae3b2abc1/iPhone__U00286.9-inch_U0029_10.png/320x480bb.jpg)

## What to verify in a build

Run the library, file transfer, focus, task, include and appearance tests with temporary documents. The most useful recording keeps the keyboard transition, a visible caret and the return from preview together. Inspect the exported bytes separately. A screenshot cannot prove that an invisible character survived. Keep focus controls out of comparisons if the video still shows the previous mode.

## Publisher material

- [Image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/e5/a1/3b/e5a13b1b-fce8-6158-fe6b-5a2e78debe88/iPhone__U00286.9-inch_U0029_01.png/320x480bb.jpg) · Create, name and reopen a Markdown document · Follow the active sentence and paragraph
- [Image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/5f/54/23/5f542353-32ba-a833-4fe1-67f49a054930/iPhone__U00286.9-inch_U0029_02.png/320x480bb.jpg) · Inspect style and syntax highlights
- [Image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/75/3d/d1/753dd11e-a0f3-6d82-6541-331e449c9cbf/iPhone__U00286.9-inch_U0029_03.png/320x480bb.jpg) · Inspect style and syntax highlights
- [Image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/8d/86/5b/8d865bb5-6b6d-a52a-1949-a8e29db4b539/iPhone__U00286.9-inch_U0029_04.png/320x480bb.jpg) · Format a selection and undo typing · Follow the active sentence and paragraph · Inspect style and syntax highlights
- [Image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/d9/aa/97/d9aa9752-2561-a60b-d2fd-658245b7e015/iPhone__U00286.9-inch_U0029_05.png/320x480bb.jpg) · Create, name and reopen a Markdown document · Organize documents without breaking navigation · Round trip text between Files and the editor
- [Image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/6c/1a/2c/6c1a2cb8-b787-dc2c-fa24-23237f326431/iPhone__U00286.9-inch_U0029_06.png/320x480bb.jpg) · Format a selection and undo typing
- [Image 7](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/d3/ca/53/d3ca5388-8d8d-9297-6b69-6d5fb5c9a576/iPhone__U00286.9-inch_U0029_07.png/320x480bb.jpg) · Read and follow a document link
- [Image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/d8/17/fc/d817fc7d-2267-75b3-f052-d2c08a90b270/iPhone__U00286.9-inch_U0029_08.png/320x480bb.jpg) · Follow the active sentence and paragraph
- [Image 9](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1c/4c/4d/1c4c4de3-5c29-1f42-85bf-5beab1325f99/iPhone__U00286.9-inch_U0029_09.png/320x480bb.jpg) · Render a combined document and recover from a cycle
- [Image 10](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f9/0a/98/f90a98ae-999a-d4c5-5191-78bae3b2abc1/iPhone__U00286.9-inch_U0029_10.png/320x480bb.jpg) · Round trip text between Files and the editor · Share typeset output and inspect statistics
