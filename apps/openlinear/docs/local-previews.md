# OpenLinear preview comparisons

The [reference atlas](atlas.md) orders the 22 onboarding frames and three individual screens. Numbers below refer to that order. The comparison tool reads [preview-pairs.json](preview-pairs.json). [issue-captures.json](issue-captures.json) also tracks tests for actions without a matching public image.

## Recorded comparisons in `linear-06`

All 18 device tests passed. The recording has 123 captures and 13 declared preview comparisons. The set of 25 previews consists of one ordered 22-step onboarding sequence and three separate screens. Ten steps of that sequence matched in order. All three separate screens matched too. The comparison reports zero complete ordered flows because completing the sequence requires all 22 references. Every declared pair had a capture.

The `testLocalSetup` recording includes the numbered states 002 through 022 in order. Some of those states demonstrate a different local operation from the hosted reference. They remain outside the score.

| Preview | Evidence in this run | Scope |
| --- | --- | --- |
| 001 | No stable launch capture | The first stable state is the welcome in 002. |
| 003–007 | Chooser, empty and selected example address, empty and selected sample code | The browser-based sign-in references involve real account services. This practice route uses two predefined fictional choices. Captures 104–105 show the mismatch and cancel path separately. |
| 010–011 | Region menu, updated date format and on-device storage explanation | The reference chooses a hosting region. This menu changes date formatting only. |
| 015 | Optional tools page and sample pull request exercise in 106–108 | The example changes the status of a starter issue locally. There is no repository authorization. |
| 016 | Local team page, picker and selected teammate in 109–110 | The example adds a fictional assignee without sending an invitation. |
| 017–018 | Both switches off, then the first on, plus the all-off preview in 111 | These switches filter local Inbox activity. The reference covers subscriptions and a social link. |

Captures 098–101 follow a starter issue to Inbox. This run also includes separate interruption checks before and after accepting the workspace. Those five additional captures do not correspond to a public preview.

## Earlier comparisons in `linear-03`

This recording contains 97 images and 13 paired states. It predates the expanded local practice flow. The following two tables describe the earlier build.

| Preview | Recorded capture | Scope and differences |
| --- | --- | --- |
| 002 | `linear-002-welcome` | Native welcome, start button and dotted field. Uses the local app name and mark. |
| 008 | `linear-008-workspace` | Empty workspace form. An issue prefix replaces the hosted address. |
| 009 | `linear-009-workspace-filled` | Workspace name and derived issue prefix. The workspace stays on this device. |
| 012 | `linear-012-new-workspace-welcome` | Introduction to the new workspace. The sheet uses native close and information buttons. |
| 013 | `linear-013-appearance` | Choice between light and dark styles. |
| 014 | `linear-014-command-tour` | Command gesture and keyboard lesson. |
| 019 | `linear-019-ready` | Completion summary with local team and Inbox settings. |
| 020 | `linear-020-active-tip` | Starter tasks with the active-issues explanation open. |
| 021 | `linear-021-active` | Starter tasks after dismissing the explanation. The next action opens Inbox. |
| 022 | `linear-022-empty-inbox` | Empty Inbox in a new workspace. |
| 023 | `linear-023-project-updates` | Project Updates tab with local posts and comments. |
| 024 | `linear-024-customize` | Destination customization and ordering. |
| 025 | `linear-025-issue-menu` | Issue detail actions. The list of supported operations differs. |

## Unpaired in `linear-03`

| Preview | Reason |
| --- | --- |
| 001 | No reliable capture of the transient launch image. The stable welcome is 002. |
| 003–007 | The recorded chooser led to a short demo-code exercise without separate address selection or a completed code state. |
| 010–011 | The date-region menu and result were recorded. They change date formatting. The former flow lacked the contextual explanation shown in the reference. |
| 015 | The recorded page discussed links without demonstrating a pull request. |
| 016 | The recorded form offered names without a dedicated teammate picker. |
| 017–018 | The recorded switches controlled local notifications in a different order. |

## Checking the practice paths

Use `testLocalSetup` for the ordered onboarding sequence. Inspect the actual chooser, empty and selected sample address, empty and selected practice code, region selection, optional pull request, local team and update preferences. Verify each state before adding a pair. Keep the incorrect-code and cancel paths separate. Use `testBackThroughSetupPreservesWorkspaceAndRegion` for the recovery paths, teammate selection, sample issue movement and relaunch.

The sample addresses use the reserved `example.invalid` domain. The practice controls accept only predefined choices. No account is authenticated and no email is sent. Region changes only date formatting. A sample pull request can change a starter issue locally. Teammates are fictional and local subscriptions control Inbox entries. No remote integrations, invitations, marketing subscriptions or browser sessions occur.

## Recorded recovery checks in `linear-06`

In this build, **Open workspace** commits the accepted workspace. Closing the review before acceptance discards the preview. Each starter edit is written to the same workspace used by Inbox. The isolated device tests exercised all three paths below.

- `testCancelFinalSetupBeforeOpening` closes the last review, relaunches and checks for an empty setup form.
- `testCloseAcceptedWorkspaceFromTip` closes the starter tip, relaunches and opens an original starter issue by its code.
- `testStarterEditsSurviveRelaunchBeforeInbox` creates a starter issue, assigns it to an example teammate, changes priority and status, then ends the app with the starter list still open. It checks the recovered issue and properties after launch.

`Tests/SetupPracticeChecks.swift` also checks the saved team, appearance, date format choice, Inbox settings, stable issue numbers, retry after a failed write and preservation of unreadable data. These checks use a temporary directory.

## Reopening unfinished setup

Use the bookmark after entering a valid workspace name and issue prefix. An empty prefix uses the suggested value. **Save for later** on the final review does the same thing. The welcome screen now offers **Resume setup** and **Discard saved setup**. Closing the sheet without saving leaves the last explicit draft intact. Discarding it requires confirmation.

The draft lives beside the local workspace in its own library. It stores the current step, workspace name, optional custom issue prefix, display name, date format, appearance, sample teammates, lesson progress and both Inbox switches. Sample addresses, code choices and open sheets are excluded. An accepted workspace takes precedence even when cleanup of its draft was interrupted.

## Returning to the starter issues

After opening a local workspace, choose **Workspace menu → Settings → Workspace guide**. The four starter rows open their actual issues. The checklist counts unarchived issues marked Done. A renamed or transferred issue keeps its place through its saved ID. An archived row opens Archive. Northstar has no starter guide.

The sample pull request can be started here after skipping the optional lesson. Each confirmation updates the linked issue and its activity on this device. Opening moves it to In Review, merging moves it to Done, and reverting returns it to Todo. Cancel leaves the issue unchanged. If the status no longer agrees with the lesson, the guide explains how to continue and leaves the edit intact. It never opens a repository or requests access.

Earlier local files without guide IDs qualify only when the complete original four-issue seed and a known project activity sequence are still identifiable. An older workspace with ambiguous or customized starter data remains usable without the guide. Reading an old file does not rewrite it.

## Device checks for the new paths

These checks were added after the recording above. Their capture names describe intended local actions and are excluded from public preview scoring.

- `testPauseSetupAndResumeAtReview` saves the review, relaunches, checks the retained workspace and teammate, saves again at Inbox preferences, resumes and opens one workspace.
- `testDiscardSavedSetupAndStartFresh` closes after an unsaved prefix edit, cancels discarding the saved draft, then discards it and verifies a fresh form after relaunch.
- `testContinueSkippedPullRequestFromSettings` cancels a change, advances a skipped local lesson, reopens it twice and verifies the actual issue before and after reverting.
- `testStarterGuideKeepsIndependentChanges` moves the starter issue to Backlog, relaunches and checks that the guide preserves its status.

`Tests/SetupDraftChecks.swift` and `Tests/StarterGuideChecks.swift` exercise draft isolation, recovery of older files, stale actions, archived issues and persisted workflow changes using temporary folders.
