# OpenLinear preview comparisons

The [reference atlas](atlas.md) orders the 22 onboarding frames and three individual screens. Numbers below refer to that order. The comparison tool reads [preview-pairs.json](preview-pairs.json). [issue-captures.json](issue-captures.json) also tracks tests for actions without a matching public image.

## Recorded comparisons

The latest inspected recording is `linear-03`. Its 97 images include 13 paired states. This run predates the expanded local practice flow. These comparisons describe the recorded interactions and do not certify a later build.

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

## Unpaired in this recording

| Preview | Reason |
| --- | --- |
| 001 | No reliable capture of the transient launch image. The stable welcome is 002. |
| 003–007 | The recorded chooser led to a short demo-code exercise without separate address selection or a completed code state. |
| 010–011 | The date-region menu and result were recorded. They change date formatting. The former flow lacked the contextual explanation shown in the reference. |
| 015 | The recorded page discussed links without demonstrating a pull request. |
| 016 | The recorded form offered names without a dedicated teammate picker. |
| 017–018 | The recorded switches controlled local notifications in a different order. |

## How to check a newer run

Use `testLocalSetup` for the ordered onboarding sequence. Inspect the actual chooser, empty and selected sample address, empty and selected practice code, region selection, optional pull request, local team and update preferences. Verify each state before adding a pair. Keep the incorrect-code and cancel paths separate. Use `testBackThroughSetupPreservesWorkspaceAndRegion` for the recovery paths, teammate selection, sample issue movement and relaunch.

The sample addresses use the reserved `example.invalid` domain. The practice controls accept only predefined choices. No account is authenticated and no email is sent. Region changes only date formatting. A sample pull request can change a starter issue locally. Teammates are fictional and local subscriptions control Inbox entries. No remote integrations, invitations, marketing subscriptions or browser sessions occur.
