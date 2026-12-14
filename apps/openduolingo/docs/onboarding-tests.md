# Onboarding capture checks

Each flow belongs to one recorded XCTest method. Keep each run’s evidence together.

| Test | Public steps | Behavior to check |
| --- | --- | --- |
| `test01Classic` | 001–024 | French, a five-minute goal, notification decision and a fresh start |
| `test02Quick` | 025–041 | Vietnamese, Casual selected at 038, notification decision and both starting options at 041 |
| `test03Guided` | 042–061 | A first French selection, multiple reasons, a ten-minute goal, reminder opt-out, free study and placement |

The choice helper records the unanswered question with Continue disabled, then the selected choice with Continue enabled. A still taken after a tap cannot establish a finger-down state. The Quick picker already has an unanswered view at 027. Captures 028 and 029 show Vietnamese immediately after selection and once settled. The authored list is shorter than the public example, so these can look alike. The separate `test03LanguageChoiceAcrossBack` checks that Spanish survives Back and can then be changed to French.

## First-use notification sheets

For capture of both first-use sheets, run Classic and Quick separately on clean test devices where this app has no prior notification decision. The study profile reset clears local learning data only. The test requests notification access with scheduling disabled, records the system prompt if observed, chooses Don’t Allow and verifies the app’s follow-up alert.

A repeat run can still check that the learner proceeds with reminders off. If the system prompt is absent, the test logs the missing first-use capture and leaves its reference unpaired. The app’s one-button warning is a different state. A passing test alone does not establish complete coverage.

Verify the corresponding evidence in the same recording before reporting a complete sequence.

- Classic needs `021-prompt`, `022-permission`, then `023-start`.
- Quick needs `039-reminder`, `040-permission`, then `041-start-options`.
- Each permission frame must show the system request for OpenDuolingo with both decision buttons. Guided uses the in-app opt-out and does not request this sheet.

Report independently captured first-use flows with their own run identifiers. Keep missing states visible in any run that lacked them.
