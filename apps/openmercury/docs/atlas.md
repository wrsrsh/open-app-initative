# OpenMercury

Explore a simulated business account, inspect activity and manage demonstration cards and transfers.

This project studies Mercury from Mercury Technologies, Inc.

[Hug project](https://linear.app/taicu/project/openmercury-205427ce09ea) · [Review recordings on HUG-428](https://linear.app/taicu/issue/HUG-428) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openmercury)

## How the experience works

A business balance is the beginning of a chain of evidence. The active organization determines which accounts, spending totals, cards and requests are visible. Selecting one entry leads to its signed amount and supporting details. OpenMercury uses an isolated example ledger. It cannot open an account, issue a real card or transfer funds outside the demo.

Give an operator an understandable balance, a traceable transaction and a clear review step. A canceled draft must leave the ledger untouched.

Soft neutral sections frame precise currency figures, small account icons and indigo actions. A list opens to a receipt with status, participants and dates.

## Method and sources

Use fictional accounts and an offline double-entry ledger with integer cents. Disable real money movement and credential collection. Check validation, cancellation, duplicate submission, local card state and balance reconciliation.

The public Mobbin entries are a partial reference set. Link each observed screen to its page, retain flow order and report missing states separately. App Store artwork supplies context only.

The [publisher listing](https://apps.apple.com/us/app/mercury-bank-differently/id1491984028) identifies Mercury Technologies, Inc. and version 6.19.5. The linked store illustrations show the product in context. They do not establish a pixel comparison.

[Mobile features](https://mercury.com/blog/android) · [Card policies](https://support.mercury.com/hc/en-us/articles/31052888124692-Managing-card-spend-policies)

The following index covers 5 public Mobbin frames from 5 pages. A number belongs to this guide. The step in a linked flow identifies the original frame within that page.

## Workspace and overview

### Inspect the welcome pages and enter a safe example

Swipe between the introductory cards, inspect pricing context and open the demonstration workspace. Cancel an account action and return.

Move across both introductory panels. The explanation and illustration change above two stable actions. Inspect how the safe example is entered and whether returning to the welcome page drops the previous draft. No personal banking credentials belong in a test.

The sample account is clearly labeled. The demonstration does not open a bank account, request real credentials or transmit identifying data.

[HUG-420](https://linear.app/taicu/issue/HUG-420) · [Mobbin screen](https://mobbin.com/explore/screens/468197c1-4631-4ee1-9f6f-778890c97c03) · [Mobbin screen](https://mobbin.com/explore/screens/d1d33992-91f5-4905-b177-fdc218ddff2a) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/ae/a1/a3/aea1a3d5-93e2-eb92-54bb-f352071dfe8a/2035.png/320x480bb.jpg)

### Switch organizations and reconcile visible balances

Open the organization selector, switch between business and personal examples and inspect the accounts drawer. Return to the first workspace.

Start in the business view, note the selected organization and compare the account rows to the displayed balance. Open the switcher and choose the personal example. Compare the time window, chart scale, account list and the destination of a detail link. Repeat after leaving another tab selected.

Balances, pending work, suffixes and transaction lists belong to the selected organization. Reopening the app restores the last local choice.

[HUG-421](https://linear.app/taicu/issue/HUG-421) · [Mobbin screen](https://mobbin.com/explore/screens/7a717e40-6b9a-4dbc-a81c-b7da99d784cb) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/ae/a1/a3/aea1a3d5-93e2-eb92-54bb-f352071dfe8a/2035.png/320x480bb.jpg) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/9f/29/18/9f2918db-45c8-b0ae-f7ce-b2f7cd7147b8/2026.png/320x480bb.jpg)

### Follow a transaction from the chart to its receipt

Scrub a balance chart by date, filter the transaction list by merchant and open one matching expense. Add a local memo and attach a sample receipt.

Choose a chart period with both money in and money out. Locate a particular outgoing entry by description and amount. Follow it into its detail view and attach an example receipt. Verify its memo as typed, reopen the row and check that changing a search filter does not mutate the underlying transaction.

The running total uses posted cents exactly. Pending activity remains distinguishable. Removing a receipt never removes the transaction.

[HUG-422](https://linear.app/taicu/issue/HUG-422) · [Mobbin screen](https://mobbin.com/explore/screens/7a717e40-6b9a-4dbc-a81c-b7da99d784cb) · [Publisher image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/41/ea/90/41ea9083-891d-9b96-e6a9-57006ef5e7dc/2028.png/320x480bb.jpg) · [Publisher image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/61/aa/bf/61aabf19-88cf-c72c-d2fd-f7b93323a16e/2030.png/320x480bb.jpg)

## Payments and cards

### Review and cancel a local transfer

Choose two fictional accounts, try equal source and destination, enter a fractional amount and inspect the review sheet. Cancel before submitting.

Begin with the same account at both ends, then try a zero amount and an amount beyond the available example balance. Correct each field, reach the review page and cancel. Compare account totals and activity timestamps with the starting state. Review is the last step where edits can be made without posting.

Invalid entries have a specific explanation. Available funds exclude pending holds. A canceled review has no balance or transaction effect.

[HUG-423](https://linear.app/taicu/issue/HUG-423) · [Mobbin screen](https://mobbin.com/explore/screens/7a717e40-6b9a-4dbc-a81c-b7da99d784cb) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/ce/c0/f2/cec0f23a-97cb-412d-6d8f-9c84703ecf7c/2027.png/320x480bb.jpg)

### Post a balanced demonstration transaction once

Confirm an internal transfer once, attempt a rapid repeated confirmation and compare the two accounts after a cold launch.

Transfer a small amount in the private example. Match the outgoing row with its incoming counterpart to the cent. Check a quick repeated tap and a full relaunch before starting a second transaction. The combined balance should remain unchanged when both accounts belong to the same local organization.

A valid draft creates equal debit and credit entries tied to a stable identifier. The total across accounts stays constant. There is no bank connection.

[HUG-424](https://linear.app/taicu/issue/HUG-424) · [Mobbin screen](https://mobbin.com/explore/screens/7a717e40-6b9a-4dbc-a81c-b7da99d784cb) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/ce/c0/f2/cec0f23a-97cb-412d-6d8f-9c84703ecf7c/2027.png/320x480bb.jpg)

### Freeze a virtual card and inspect its local limit

Open a debit card, review its spending period, freeze it, dismiss a second confirmation and unfreeze. Adjust a sample limit and reopen the card.

Inspect a virtual debit card and its spend panel, then open Freeze. Cancel once and confirm once. Observe the card after returning to the account list, then reopen it to reverse the action. A change to one example card should never alter a card in a different organization.

The masked card status updates on every screen. Limits reject invalid values. No actual credential, wallet provisioning or provider call is involved.

[HUG-425](https://linear.app/taicu/issue/HUG-425) · [Mobbin screen](https://mobbin.com/explore/screens/8d14ce83-860c-435b-a166-afe38424e28b) · [Publisher image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/c8/93/3b/c8933bd8-a57d-dda0-f6e4-c65ca52725e2/2029.png/320x480bb.jpg)

## Review and preferences

### Triage a payment request and configure notifications

Inspect a pending request, add a note and resolve a sample approval. Set a local notification preference and return to the activity list.

Choose a request, inspect its amount and origin and make a decision from the detail view. Compare the resulting status with the pending list. Return to notification preferences, toggle one category and verify the other categories retain their original values after relaunch.

The request leaves the pending count once. No real payment or notification occurs. Switching workspaces cannot expose the previous request.

[HUG-426](https://linear.app/taicu/issue/HUG-426) · [Mobbin screen](https://mobbin.com/explore/screens/7a717e40-6b9a-4dbc-a81c-b7da99d784cb) · [Publisher image 7](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/78/e7/e2/78e7e256-486b-22af-7e29-9b811b029223/2031.png/320x480bb.jpg)

### Change appearance and compare personal savings summaries

Select light, dark and device appearance. Inspect a fictional savings allocation and portfolio display, then reopen the app.

Compare a business spending summary and a personal savings allocation for the same month. Open Appearance and try each scheme. Reopen the example in dark mode to inspect the outline of the virtual card, the axis labels, the selected tab and the accessibility of the change-account control.

Appearance survives a relaunch. The display derives percentages from the example ledger, labels simulated values and provides no transaction or investment service.

[HUG-427](https://linear.app/taicu/issue/HUG-427) · [Mobbin screen](https://mobbin.com/explore/screens/8b41f545-299d-4d2d-8d4f-572ae0977a0b) · [Publisher image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/50/bf/74/50bf74dd-952b-e034-fe51-5c0f181e1aa7/2032.png/320x480bb.jpg) · [Publisher image 9](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/28/ee/4a/28ee4a53-8eef-b803-07f5-0f39cc6335ce/2026-09-21_play-store-update_PBpng.png/320x480bb.jpg) · [Publisher image 10](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/eb/54/6c/eb546c61-0a54-0802-4481-537118543140/2034.png/320x480bb.jpg)

## What to verify in a build

Read the ledger checks and recorded reviews together. Screen similarity cannot certify a financial calculation. Verify balances, integer cent movements, memo persistence and cancel behavior independently. The illustrations and local data are examples, and all card operations stay inside this project.

## Publisher material

- [Image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/ae/a1/a3/aea1a3d5-93e2-eb92-54bb-f352071dfe8a/2035.png/320x480bb.jpg) · Inspect the welcome pages and enter a safe example · Switch organizations and reconcile visible balances
- [Image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/9f/29/18/9f2918db-45c8-b0ae-f7ce-b2f7cd7147b8/2026.png/320x480bb.jpg) · Switch organizations and reconcile visible balances
- [Image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/ce/c0/f2/cec0f23a-97cb-412d-6d8f-9c84703ecf7c/2027.png/320x480bb.jpg) · Review and cancel a local transfer · Post a balanced demonstration transaction once
- [Image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/c8/93/3b/c8933bd8-a57d-dda0-f6e4-c65ca52725e2/2029.png/320x480bb.jpg) · Freeze a virtual card and inspect its local limit
- [Image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/41/ea/90/41ea9083-891d-9b96-e6a9-57006ef5e7dc/2028.png/320x480bb.jpg) · Follow a transaction from the chart to its receipt
- [Image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/61/aa/bf/61aabf19-88cf-c72c-d2fd-f7b93323a16e/2030.png/320x480bb.jpg) · Follow a transaction from the chart to its receipt
- [Image 7](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/78/e7/e2/78e7e256-486b-22af-7e29-9b811b029223/2031.png/320x480bb.jpg) · Triage a payment request and configure notifications
- [Image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/50/bf/74/50bf74dd-952b-e034-fe51-5c0f181e1aa7/2032.png/320x480bb.jpg) · Change appearance and compare personal savings summaries
- [Image 9](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/28/ee/4a/28ee4a53-8eef-b803-07f5-0f39cc6335ce/2026-09-21_play-store-update_PBpng.png/320x480bb.jpg) · Change appearance and compare personal savings summaries
- [Image 10](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/eb/54/6c/eb546c61-0a54-0802-4481-537118543140/2034.png/320x480bb.jpg) · Change appearance and compare personal savings summaries

## Screen notes

### Page 1 · Mercury iOS Screen

**[001 · Individual capture](https://mobbin.com/explore/screens/468197c1-4631-4ee1-9f6f-778890c97c03)** The business welcome screen pairs a monthly price statement with a phone photograph. The primary action and sign-in link stay near the bottom with a narrow gap between them.

### Page 2 · Mercury iOS Screen

**[002 · Individual capture](https://mobbin.com/explore/screens/d1d33992-91f5-4905-b177-fdc218ddff2a)** A second page replaces the phone with a stack of cards. A headline and short paragraph occupy the same upper area. The lower actions remain in place.

### Page 3 · Mercury iOS Screen

**[003 · Individual capture](https://mobbin.com/explore/screens/7a717e40-6b9a-4dbc-a81c-b7da99d784cb)** An organization name and disclosure button sit above a currency total. The pale chart, period selector and incoming and outgoing amounts lead into the first account and card rows.

### Page 4 · Mercury iOS Screen

**[004 · Individual capture](https://mobbin.com/explore/screens/8d14ce83-860c-435b-a166-afe38424e28b)** A card detail sheet has close and favorite controls, a pale card face, three compact shortcuts and rows giving the card type and source account. A spending panel lists posted and pending amounts.

### Page 5 · Mercury iOS Screen

**[005 · Individual capture](https://mobbin.com/explore/screens/8b41f545-299d-4d2d-8d4f-572ae0977a0b)** The appearance page uses miniature light, dark and automatic previews. Small circular selection marks repeat beneath the app icon options.
