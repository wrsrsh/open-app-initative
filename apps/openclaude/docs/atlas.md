# OpenClaude

Draft a message, organize conversations and read rich responses in a native chat client.

This project studies Claude by Anthropic from Anthropic PBC.

[Hug project](https://linear.app/taicu/project/openclaude-af0fdb3b9fef) · [Review recordings on HUG-376](https://linear.app/taicu/issue/HUG-376) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openclaude)

## How the experience works

A conversation has three persistent landmarks. The title and mode tell the user where a reply will go, the transcript holds the context and the composer keeps the next draft. An attachment, a share action or an interruption temporarily changes which part of the interface has focus. The local study uses deterministic replies and a private sample profile. It does not collect a service password or submit prompts to a provider.

Let a person ask a question in one step, then keep the source, answer and follow-up in one thread. Make drafts, stopping and retry states recoverable.

Warm ivory paper and restrained rust accents frame a generous serif greeting, rounded composer, sidebar history, code blocks and a quiet attachment strip.

## Method and sources

Separate local conversation storage from the model provider. Use clearly labeled test responses for deterministic tests. Check unfinished input, failures, search, attachment removal, interrupted output and deletion.

The public Mobbin entries are a partial reference set. Link each observed screen to its page, retain flow order and report missing states separately. App Store artwork supplies context only.

The [publisher listing](https://apps.apple.com/us/app/claude-by-anthropic/id6473753684) identifies Anthropic PBC and version 1.261209.19. The linked store illustrations show the product in context. They do not establish a pixel comparison.

[Product overview](https://support.claude.com/en/articles/18694317-get-started-with-the-new-look-in-claude) · [Downloads](https://claude.com/download)

The following index covers 5 public Mobbin frames from 5 pages. A number belongs to this guide. The step in a linked flow identifies the original frame within that page.

## First conversation

### Open a private demonstration workspace

Start at the welcome art, inspect the available sign-in options, dismiss the keyboard and continue through the local sample path.

Open the profile form, type a fictional name and dismiss the keyboard. Return from the example workspace to a fresh thread. Compare the empty state with a restored conversation so that an existing title or attachment cannot leak into the next draft. Use the two independent public welcome captures to check spacing and the position of the continue control.

The workspace is clearly identified. No sign-in secret is stored and no external model runs without deliberate setup.

[HUG-368](https://linear.app/taicu/issue/HUG-368) · [Mobbin screen](https://mobbin.com/explore/screens/a5867a0e-b5be-4dbe-a264-b1171573e66d) · [Mobbin screen](https://mobbin.com/explore/screens/db22ab00-b734-4c01-b0fa-d84a60306e8c) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f7/89/01/f78901f3-b6ee-2520-1a13-ab6e7174ffa8/Useful_answers.png/392x696bb.png)

### Write a prompt and change the model selection

Open a new thread, select an available provider or a labeled example, compose multiline text and switch away before sending.

Write one line, insert a line break and switch between the available local modes. Inspect the title of the picker, the selected row and the state of the composer after it closes. Close and reopen the conversation before sending. The text, insertion point and active mode are separate things to verify.

The composer preserves the draft and selection. Empty sends are disabled and the chosen model or local mode stays visible.

[HUG-369](https://linear.app/taicu/issue/HUG-369) · [Mobbin screen](https://mobbin.com/explore/screens/160dd19d-0632-49a6-8cff-a00cf361e426) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f7/89/01/f78901f3-b6ee-2520-1a13-ab6e7174ffa8/Useful_answers.png/392x696bb.png)

### Attach, inspect and remove a sample document

Choose a small text file, preview its contents and cancel a second import. Remove one item before sending and try an oversized file.

Choose a sample document, open its preview and return to the composer. Add another, remove one and inspect the resulting prompt. Attempt a file that exceeds the example limit. The previous draft and any accepted material should remain usable after dismissing the error.

Only selected input becomes part of the conversation. Invalid or inaccessible files have a clear recovery action. No hidden attachment is sent.

[HUG-370](https://linear.app/taicu/issue/HUG-370) · [Mobbin screen](https://mobbin.com/explore/screens/160dd19d-0632-49a6-8cff-a00cf361e426) · [Mobbin screen](https://mobbin.com/explore/screens/5b803dd6-750b-4e13-b1e6-b9fc8b4b767d) · [Publisher image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/e4/ad/b6/e4adb622-b16a-684d-ba0e-7a6c1e2462e8/Ideas_-__Files.png/392x696bb.png)

## Thread controls

### Stream, stop and retry a response

Ask for a structured answer, stop after several lines, then retry. Simulate an interrupted request and navigate to another thread before it completes.

Begin a long answer and press Stop in the middle of a paragraph. Keep the partial text visible. Retry the same user request and compare the outgoing rows to rule out double submission. Switch to another conversation while the response progresses and return to the original before the last chunk.

The partial answer remains distinguishable from a completed response. A retry targets the right conversation and late output cannot appear in a different thread.

[HUG-371](https://linear.app/taicu/issue/HUG-371) · [Mobbin screen](https://mobbin.com/explore/screens/5b803dd6-750b-4e13-b1e6-b9fc8b4b767d) · [Publisher image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/df/8f/6f/df8f6f5f-e0c2-7386-05c5-a537aa5f3d7f/Write.png/392x696bb.png)

### Read Markdown and inspect a reusable result

Open an answer with headings, lists, code and links. Copy a block, display a longer artifact, revise it and export the result.

Copy a rendered reply and inspect the transient confirmation above it. In a separate attempt, open a formatted result as an artifact, make a small change, then save a version and reopen it. Keep Markdown spelling, rendered lists, code and generated study cards distinct in the recording.

The original text is recoverable, copied code preserves whitespace and horizontal scrolling stays inside the code view. Unsafe content never executes as a local script.

[HUG-372](https://linear.app/taicu/issue/HUG-372) · [Mobbin screen](https://mobbin.com/explore/screens/5b803dd6-750b-4e13-b1e6-b9fc8b4b767d) · [Publisher image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/0d/d4/29/0dd42900-1921-0a99-001e-d4f6122850a2/Build_App.png/392x696bb.png) · [Publisher image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/e4/ad/b6/e4adb622-b16a-684d-ba0e-7a6c1e2462e8/Ideas_-__Files.png/392x696bb.png)

### Handle voice input and explicit external actions

Start and stop a voice draft, deny access and continue typing. Inspect a proposed external action and dismiss it.

Start a voice draft with permission unavailable. Return to typing and finish the same thought. A share preview should identify the exact content chosen for export. Cancel it and look for an unchanged draft. Treat local calculations and text transformations as separate from actions that would require an external service.

No audio is retained without approval. Dismissing a proposal causes no external change. Unconfigured integrations explain what is missing.

[HUG-373](https://linear.app/taicu/issue/HUG-373) · [Mobbin screen](https://mobbin.com/explore/screens/160dd19d-0632-49a6-8cff-a00cf361e426) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/71/dd/16/71dd1672-4474-0296-d748-a99cd462525e/Voice_Mode.png/392x696bb.png) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/2b/12/67/2b1267e4-2f28-6e1e-5557-a8a2836ef523/Tools.png/392x696bb.png) · [Publisher image 7](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/5f/18/58/5f1858e7-99cc-59eb-c7fe-92ff4e5414e0/Code_Review.png/392x696bb.png)

## History and privacy

### Find, star and group conversations

Search a phrase in titles and message text, open the result, star it, move it to a project and filter the history to starred conversations.

Use two conversations with a common word. Rename one, move it into a project, star it and filter history. Remove the filter, search again and compare the result count and the thread opened. The lower New chat button should remain available under keyboard and search transitions.

The search result returns to the exact thread. Renaming changes every list entry. Clearing the filter restores recent order.

[HUG-374](https://linear.app/taicu/issue/HUG-374) · [Mobbin screen](https://mobbin.com/explore/screens/7b603fb2-8d36-4c05-bad5-9185eadebfaf) · [Publisher image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/07/fc/8d/07fc8d42-3bf2-7587-d32c-2b311201bd54/Dispatch.png/392x696bb.png)

### Delete a chat and verify local isolation

Cancel deletion once, archive another thread and delete the first. Restart with the same sample profile and inspect search, drafts and saved artifacts.

Begin by cancelling deletion, then archive and restore a separate conversation. Confirm one permanent deletion only in the isolated example workspace. Enter a temporary thread, leave it and reopen the app. Compare history before and after to check that temporary content did not become a saved conversation.

The deleted content cannot be reopened by search or a stale link. Unrelated conversations and their attachments remain intact.

[HUG-375](https://linear.app/taicu/issue/HUG-375) · [Mobbin screen](https://mobbin.com/explore/screens/7b603fb2-8d36-4c05-bad5-9185eadebfaf) · [Publisher image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/df/8f/6f/df8f6f5f-e0c2-7386-05c5-a537aa5f3d7f/Write.png/392x696bb.png)

## What to verify in a build

Review the draft, attachment, streaming, artifact, voice, study and privacy recordings. Require the text insertion point and an acknowledged edit before judging the editor state. A confirmation without a visible cancellation route is a failed privacy check even when the screen can be saved. No model quality comparison follows from these UI tests.

## Publisher material

- [Image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/f7/89/01/f78901f3-b6ee-2520-1a13-ab6e7174ffa8/Useful_answers.png/392x696bb.png) · Open a private demonstration workspace · Write a prompt and change the model selection
- [Image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/71/dd/16/71dd1672-4474-0296-d748-a99cd462525e/Voice_Mode.png/392x696bb.png) · Handle voice input and explicit external actions
- [Image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/2b/12/67/2b1267e4-2f28-6e1e-5557-a8a2836ef523/Tools.png/392x696bb.png) · Handle voice input and explicit external actions
- [Image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/0d/d4/29/0dd42900-1921-0a99-001e-d4f6122850a2/Build_App.png/392x696bb.png) · Read Markdown and inspect a reusable result
- [Image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/e4/ad/b6/e4adb622-b16a-684d-ba0e-7a6c1e2462e8/Ideas_-__Files.png/392x696bb.png) · Attach, inspect and remove a sample document · Read Markdown and inspect a reusable result
- [Image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/07/fc/8d/07fc8d42-3bf2-7587-d32c-2b311201bd54/Dispatch.png/392x696bb.png) · Find, star and group conversations
- [Image 7](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/5f/18/58/5f1858e7-99cc-59eb-c7fe-92ff4e5414e0/Code_Review.png/392x696bb.png) · Handle voice input and explicit external actions
- [Image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/df/8f/6f/df8f6f5f-e0c2-7386-05c5-a537aa5f3d7f/Write.png/392x696bb.png) · Stream, stop and retry a response · Delete a chat and verify local isolation
- [Image 9](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/d6/e8/3e/d6e83e0b-c652-8f8f-a71f-cba79c094d0b/End_Card.png/392x696bb.png) · Visual reference for the product as a whole

## Screen notes

### Page 1 · Claude iOS Screen

**[001 · Individual capture](https://mobbin.com/explore/screens/a5867a0e-b5be-4dbe-a264-b1171573e66d)** A small top wordmark leads to a simple line illustration and a problem-solving prompt. A filled email field and circular submit button sit immediately above the legal links and keyboard.

### Page 2 · Claude iOS Screen

**[002 · Individual capture](https://mobbin.com/explore/screens/160dd19d-0632-49a6-8cff-a00cf361e426)** The header places history at left, a model control in the middle and a temporary conversation shortcut at right. The empty chat has one central greeting. A broad bottom composer holds add, microphone and audio actions.

### Page 3 · Claude iOS Screen

**[003 · Individual capture](https://mobbin.com/explore/screens/5b803dd6-750b-4e13-b1e6-b9fc8b4b767d)** A narrow copy confirmation overlays the top of a long formatted response. Bullet paragraphs, action icons and a small accuracy note share the final screen with the composer.

### Page 4 · Claude iOS Screen

**[004 · Individual capture](https://mobbin.com/explore/screens/db22ab00-b734-4c01-b0fa-d84a60306e8c)** A second welcome capture repeats the email and keyboard state. Treat it as a separate visit and compare the spacing around the illustration and the text field.

### Page 5 · Claude iOS Screen

**[005 · Individual capture](https://mobbin.com/explore/screens/7b603fb2-8d36-4c05-bad5-9185eadebfaf)** An open filter menu at the top of history separates every chat from starred conversations. Chat titles and relative times form one list above a bottom search field and new-chat button.
