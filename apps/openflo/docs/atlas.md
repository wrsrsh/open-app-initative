# OpenFlo

## Flo on iPhone, November 2026

This guide describes the reference interface. Its [flow index](#flow-index) connects 70 source sequences to 358 numbered screens. The [screen guide](#screen-guide) follows the archive order so a reviewer can inspect the immediate context of any still. The [issue list](issues.json) translates those observations into work to test. A documented control or an acceptance criterion carries no claim about implementation, clinical accuracy or completed verification.

| Field | Evidence |
| --- | --- |
| Reference | [Flo Cycle & Period Tracker](https://apps.apple.com/us/app/flo-cycle-period-tracker/id1038369065) by Flo Health UK Limited |
| Visual release | [November 2026 screen archive](https://mobbin.com/apps/flo-ios-026021f8-2f86-402e-b111-59e4bec52110/95cac923-b441-430a-a684-387b119a5815/screens) and [ordered flows](https://mobbin.com/apps/flo-ios-026021f8-2f86-402e-b111-59e4bec52110/95cac923-b441-430a-a684-387b119a5815/flows) |
| Public listing | Apple ID 1038369065 · bundle `org.iggymedia.periodtracker` · [listing snapshot](../references/listing.json) for version 10.12.0, released 2 December 2026 |
| Working project | OpenFlo · [project brief](../../../docs/projects.json) · private iPhone journal with fictional test records |
| Evidence volume | 358 unique screens · 413 ordered frame placements · 70 flows · 44 timed motion samples across three states |

The December listing establishes the creator, bundle and a published version. It postdates the November archive. The installed build and configuration represented by each screenshot cannot be established from the listing alone.

The [static inventory](rea.json) covers the public web entry page and ten linked assets. See the [artifact manifest](../references/binary.json) for their source addresses and hashes. The web files cannot establish native implementation details. No verified iOS or Android executable was available for this study.

### Design philosophy and interaction model

The reference starts with a conversation. One question generally occupies a screen, and a large answer, a prominent illustration or a short set of choices fills the middle. The progress line and pink action near the lower edge reduce the need to look for the next step. Skip, Back, an unchecked consent and a refusal are all materially different states. A complete test preserves those differences when the person returns to a prior step.

After setup, **a selected date connects the journal**. Today, the week strip, month view, date editor, daily entries and charts offer different ways to inspect that date. A logged event is an explicit record. A displayed forecast is derived and can change when the input history changes. A draft is a third state until the user accepts it. The calendar should explain each status through labels, accessible values and shapes in addition to color. The visual guide records displayed predictions as interface states and makes no claim about their validity for any individual.

An illustrated battery character bridges the setup, check-in cards and update animations. A peach or pink gradient and oversized central date language establish the dashboard. White cards articulate secondary modules. Teal, violet, coral and saturated blue differentiate calendar markings, sleep, journal prompts and lessons. Dark mode needs a complete pass through the cards, controls, charts and selected rows, including disabled and secondary labels.

The app’s **different audiences** matter. The private log, an assistant conversation, a community draft, a partner invitation and a lock-screen summary each have a different audience. No transition in the local design should silently copy private journal information into a public post, partner view or device surface. Use synthetic records and isolated fixtures for every test. Exclude names, account identifiers, profile photos, dates tied to an individual, free-text conversations, invitation codes and payment details from shared evidence.

### Method and confidence

1. Use the [Flo product tour](https://flo.health/product-tour/tracking-cycle) for the scope of tracking. Compare the [official usage guide](https://help.flo.health/hc/en-us/articles/360014347632-How-do-I-use-the-app) with the calendar, entry customization, assistant and goal screens. The [Anonymous Mode overview](https://flo.health/anonymous-mode) supplies product context for identity choices. Privacy guarantees require their own implementation evidence.
2. Read the [numbered screen manifest](../references/screens.json), [flow manifest](../references/flows.json) and [frame correspondences](../references/flow-frames.json) together. The flow index below preserves the supplied first-appearance corrections. Reused start and end screens remain in every relevant sequence. A frame match is evidence about the source archive only. It is independent of any similarity score against a recreated build.
3. Inspect the screen contact sheets in numerical order. Check small labels with OCR and individual frames. OCR can miss selected radio buttons, badges, icons and faint text. The original images remain authoritative. The viewport is approximately 1179 × 2556 pixels before the archive’s attribution strip. Of the 358 full images, 241 are 1179 × 2676 and 117 are 1180 × 2676.
4. The reference matcher labels 410 frame placements as thumbnail matches and three as visual matches. The visual matches are [043](#s043), [124](#s124) and [126](#s126). Fifty-four placements have a nearest-candidate margin below 1.5. Look especially closely at repeated wheels, color-only selections, nearly identical list returns and edited comments. Treat small margins as a cue for manual review. They are neither probabilities nor a pass threshold.
5. Confidence is highest in visible controls, colors, hierarchy and the sequence of supplied frames. A tap target, animation trigger or state mutation can sometimes only be inferred from adjacent captures. The screenshots cannot establish a forecast algorithm, server moderation, account deletion, encryption, actual data exchange, subscription renewal or delivery of a notification. A working system needs independent checks for each relevant outcome.

### Motion evidence

[The timing manifest](../references/motion.json) samples three moving states. The source clips measure 720 × 1560 pixels. Their local comparison thumbnails measure 368 × 792 pixels. Compare movement and timing at a common scale. The durations below include pauses and cannot establish a minimum press duration, response timeout or animation requirement.

| State | Duration and samples | Observable landmarks to compare |
| --- | --- | --- |
| [043 · commitment](https://mobbin.com/screens/11f70b63-2921-489d-b57a-db4ad22356da) | 14.53 s · 18 frames | A small central seal pulses [at the start](../references/mobbin/motion/043/000.png). A coral disc expands [around 5.10 s](../references/mobbin/motion/043/006.png) and fills the screen [around 6.80 s](../references/mobbin/motion/043/008.png). A green character enters [around 8.50 s](../references/mobbin/motion/043/010.png) and rises into a pale scene [around 12.74 s](../references/mobbin/motion/043/015.png). |
| [124 · check-in cards](https://mobbin.com/screens/cf54c99e-5d7e-4fb8-8bcb-318704045188) | 4.78 s · 10 frames | The [blue card](../references/mobbin/motion/124/000.png) briefly [tilts](../references/mobbin/motion/124/003.png) and [returns to center](../references/mobbin/motion/124/005.png). A [pink prompt](../references/mobbin/motion/124/008.png) is visible by 4.17 s. The two answer buttons keep a stable position. |
| [126 · check-in completion](https://mobbin.com/screens/a1592b93-23d5-4a5f-baf2-3066dea8775d) | 7.90 s · 16 frames | [Mountain layers](../references/mobbin/motion/126/000.png) reveal a flag and [the character on the peak](../references/mobbin/motion/126/004.png) around 2.08 s. The [confirmation and close action](../references/mobbin/motion/126/008.png) appear by 4.17 s. The [last sample](../references/mobbin/motion/126/015.png) still offers a way out. |

### How to test the flows

- Carry a synthetic fixture identifier, selected local calendar date, locale, time zone, device size, appearance and app revision alongside each run. The fixture should identify a scenario without encoding a personal event.
- Pair the first stable frame of a route, the intervention and the returned state. Save motion separately when a still omits a drag, transition, keyboard change, playback control or asynchronous permission handoff. Keep the original reference files intact.
- Verify edits through at least two surfaces and after reopening. Include an empty history, a short history, a month boundary, a correction, cancellation and a deleted entry. Exercise large text, VoiceOver and Reduce Motion. A visual match cannot verify accessible semantics or persistence.
- Keep purchase, partner, community, identity and deletion branches in an isolated test environment. Capture a provider boundary or local example only when its status is explicit. Never trigger a live purchase, publish a post, contact a partner, transfer health records or submit a real deletion request during visual verification.
- Rank paired frames separately from navigation completeness. Report missing routes, permission states and unpaired captures alongside the scores. Distinguish a missing candidate from a candidate with a low score. No comparison result is inferred from this study.

From `apps/openflo`, run `.venv/bin/python tools/atlas_verify.py` to check the ordered links, motion timestamps, descriptions and issue coverage against the supplied manifests. Add `--require-images` on a machine with the archived media to check the local PNG headers, dimensions and OCR records. These are documentation checks. Runtime behavior and visual similarity each need separate evidence.

## Flow index

Each source link opens the named Mobbin flow. The sequence links point to individual descriptions, with repeated screens kept in their original positions.

| Flow | Source | Ordered screens |
| --- | --- | --- |
| <a id="f1"></a>1 | [Onboarding](https://mobbin.com/flows/3e01b864-f475-4a6f-bc48-6574d6c170a0) | [001](#s001) → [002](#s002) → [003](#s003) → [004](#s004) → [005](#s005) → [006](#s006) → [007](#s007) → [008](#s008) → [009](#s009) → [010](#s010) → [011](#s011) → [012](#s012) → [013](#s013) → [014](#s014) → [015](#s015) → [016](#s016) → [017](#s017) → [018](#s018) → [019](#s019) |
| <a id="f2"></a>2 | [Completing account setup](https://mobbin.com/flows/0223522f-775d-4f5e-92d5-67473763e19e) | [019](#s019) → [020](#s020) → [021](#s021) → [022](#s022) → [023](#s023) → [024](#s024) → [025](#s025) → [026](#s026) → [027](#s027) → [028](#s028) → [029](#s029) → [030](#s030) → [031](#s031) → [032](#s032) → [033](#s033) → [034](#s034) → [035](#s035) → [036](#s036) → [037](#s037) → [038](#s038) → [039](#s039) → [040](#s040) → [041](#s041) → [042](#s042) → [043](#s043) → [044](#s044) |
| <a id="f3"></a>3 | [Inviting a partner](https://mobbin.com/flows/2a9667b2-0fcc-4b09-b6a6-4016f65225b0) | [035](#s035) → [045](#s045) → [046](#s046) |
| <a id="f4"></a>4 | [Subscribing to Flo premium](https://mobbin.com/flows/fca0777d-751e-4255-b891-b69a8cd8f4fa) | [044](#s044) → [047](#s047) → [048](#s048) → [049](#s049) → [050](#s050) → [051](#s051) → [052](#s052) → [053](#s053) → [054](#s054) → [055](#s055) → [056](#s056) → [057](#s057) → [058](#s058) |
| <a id="f5"></a>5 | [Creating an account](https://mobbin.com/flows/0a18c787-8027-4838-84eb-fd7e2301b2ed) | [058](#s058) → [059](#s059) → [060](#s060) → [061](#s061) → [062](#s062) → [063](#s063) |
| <a id="f6"></a>6 | [Today](https://mobbin.com/flows/7cb82647-5822-4c81-bbc6-9fae6a7b5ce3) | [063](#s063) → [064](#s064) → [065](#s065) → [066](#s066) → [067](#s067) → [068](#s068) → [069](#s069) → [070](#s070) → [071](#s071) → [072](#s072) |
| <a id="f7"></a>7 | [Cycle information](https://mobbin.com/flows/e1e98cc5-339a-4af1-9b40-debc5e44a7c8) | [063](#s063) → [073](#s073) → [074](#s074) |
| <a id="f8"></a>8 | [Logging a period](https://mobbin.com/flows/4fd3dc50-a056-4b32-bb5c-3f156759a645) | [063](#s063) → [075](#s075) → [076](#s076) → [077](#s077) → [078](#s078) |
| <a id="f9"></a>9 | [Well-being battery](https://mobbin.com/flows/c10093ee-8ea5-4ce6-aea7-7d718e74a1ab) | [065](#s065) → [079](#s079) → [080](#s080) |
| <a id="f10"></a>10 | [Chatting with Flori](https://mobbin.com/flows/32b69c85-5b18-44a5-be86-61fe0ded5d40) | [079](#s079) → [081](#s081) → [082](#s082) → [083](#s083) → [084](#s084) |
| <a id="f11"></a>11 | [Logging symptoms](https://mobbin.com/flows/22df520b-6764-4b62-833c-186ab412ac03) | [085](#s085) → [086](#s086) → [087](#s087) → [088](#s088) → [089](#s089) → [090](#s090) → [091](#s091) → [092](#s092) → [093](#s093) → [094](#s094) → [095](#s095) → [096](#s096) → [097](#s097) → [098](#s098) → [099](#s099) → [100](#s100) → [101](#s101) |
| <a id="f12"></a>12 | [Logging an ovulation test](https://mobbin.com/flows/ef1486a2-2c49-4e74-ae39-b03ca87aabcc) | [102](#s102) → [103](#s103) → [104](#s104) → [105](#s105) → [106](#s106) → [107](#s107) → [108](#s108) |
| <a id="f13"></a>13 | [Setting a reminder (pills)](https://mobbin.com/flows/1cc0ba40-e029-47a6-afae-5df7bdcdc67a) | [109](#s109) → [110](#s110) → [111](#s111) → [112](#s112) → [113](#s113) → [114](#s114) |
| <a id="f14"></a>14 | [Setting a reminder (water intake)](https://mobbin.com/flows/ef396d2a-b556-4a6f-8bc2-7498aac68e49) | [115](#s115) → [116](#s116) → [117](#s117) → [118](#s118) → [119](#s119) → [120](#s120) → [121](#s121) |
| <a id="f15"></a>15 | [Weight chart](https://mobbin.com/flows/659f2fa9-6944-4326-a2c8-f72d803802f7) | [115](#s115) → [122](#s122) |
| <a id="f16"></a>16 | [Basal temperature chart](https://mobbin.com/flows/5a669a0f-668b-4cd3-a31c-2c8923c9c30c) | [115](#s115) → [123](#s123) |
| <a id="f17"></a>17 | [Checking in](https://mobbin.com/flows/8e99cb02-3376-4ad5-8070-432b4a559f5c) | [065](#s065) → [124](#s124) → [125](#s125) → [126](#s126) |
| <a id="f18"></a>18 | [Daily insights](https://mobbin.com/flows/f1e99054-50ae-4d90-80ac-79192c6b3cf5) | [065](#s065) → [127](#s127) → [128](#s128) |
| <a id="f19"></a>19 | [Saving a story](https://mobbin.com/flows/bc550935-e114-45ec-adb5-01022632453b) | [127](#s127) → [129](#s129) → [128](#s128) |
| <a id="f20"></a>20 | [Cycle history](https://mobbin.com/flows/a97eccdf-d641-424a-abff-516c37234863) | [069](#s069) → [130](#s130) |
| <a id="f21"></a>21 | [Sleep report](https://mobbin.com/flows/a3452d9f-ce23-4e2d-9b2d-3c44d27d220f) | [070](#s070) → [131](#s131) → [132](#s132) |
| <a id="f22"></a>22 | [Editing period dates](https://mobbin.com/flows/079a350d-bf59-4f8a-b7eb-b47bc8cd99a7) | [133](#s133) → [134](#s134) → [135](#s135) → [136](#s136) → [137](#s137) → [138](#s138) → [139](#s139) → [140](#s140) |
| <a id="f23"></a>23 | [Switching to yearly view](https://mobbin.com/flows/cc2bbddd-e3a6-4921-a5ce-c14a3b67f4b2) | [134](#s134) → [141](#s141) |
| <a id="f24"></a>24 | [Editing categories](https://mobbin.com/flows/1d9ff17d-2ebd-41e2-80ec-440cab9785d2) | [142](#s142) → [143](#s143) → [144](#s144) → [145](#s145) → [146](#s146) → [147](#s147) → [148](#s148) → [149](#s149) → [150](#s150) → [151](#s151) |
| <a id="f25"></a>25 | [Insights](https://mobbin.com/flows/556073da-3c0e-49f6-8936-115edd89b678) | [065](#s065) → [152](#s152) → [153](#s153) → [154](#s154) |
| <a id="f26"></a>26 | [Topic detail](https://mobbin.com/flows/23a1a7b5-ccb6-4fd7-9d66-fd387d57d7cf) | [155](#s155) → [156](#s156) → [157](#s157) → [158](#s158) → [159](#s159) → [160](#s160) → [161](#s161) |
| <a id="f27"></a>27 | [Watching a video course](https://mobbin.com/flows/9ab0cc59-1505-43e6-a186-efbc33a64efc) | [155](#s155) → [162](#s162) → [163](#s163) → [164](#s164) → [165](#s165) → [166](#s166) → [167](#s167) → [168](#s168) |
| <a id="f28"></a>28 | [Article detail](https://mobbin.com/flows/82b69b96-b3c8-4d27-b591-37dca6bbeae5) | [154](#s154) → [169](#s169) → [170](#s170) |
| <a id="f29"></a>29 | [Bookmarks](https://mobbin.com/flows/abae14aa-c811-4f04-bbe0-3197bd24b186) | [155](#s155) → [171](#s171) |
| <a id="f30"></a>30 | [Notifications](https://mobbin.com/flows/19a1c705-aaaf-4141-a6fe-7f6c9d32de3b) | [155](#s155) → [172](#s172) → [173](#s173) → [174](#s174) |
| <a id="f31"></a>31 | [Secret chats](https://mobbin.com/flows/6c60fc35-1bc7-4b96-b603-e845068da8b5) | [133](#s133) → [175](#s175) → [176](#s176) → [177](#s177) → [178](#s178) → [179](#s179) |
| <a id="f32"></a>32 | [Creating a post](https://mobbin.com/flows/c53c8d70-4366-42b0-86f8-f17b2f60ef65) | [180](#s180) → [181](#s181) → [182](#s182) → [183](#s183) → [184](#s184) → [185](#s185) → [186](#s186) |
| <a id="f33"></a>33 | [Adding a poll](https://mobbin.com/flows/74e5b1b6-f64d-4d8a-a4d3-1c413e73b125) | [181](#s181) → [187](#s187) → [183](#s183) |
| <a id="f34"></a>34 | [Following a topic](https://mobbin.com/flows/d5111e7b-6140-4494-a9ec-a6d25075a2ee) | [179](#s179) → [188](#s188) → [189](#s189) |
| <a id="f35"></a>35 | [Commenting on a post](https://mobbin.com/flows/fe7d7764-c847-487b-b550-d4bbf0b9f955) | [189](#s189) → [190](#s190) → [191](#s191) → [192](#s192) → [193](#s193) → [194](#s194) |
| <a id="f36"></a>36 | [Managing interests](https://mobbin.com/flows/9e1d68fc-c823-4f91-bd4f-dcc7c11191dd) | [175](#s175) → [195](#s195) → [196](#s196) → [197](#s197) → [198](#s198) → [199](#s199) → [200](#s200) → [201](#s201) → [202](#s202) |
| <a id="f37"></a>37 | [Hiding a topic](https://mobbin.com/flows/5773bcf2-aa1e-4852-b94d-35bf5d0e9b50) | [203](#s203) → [204](#s204) |
| <a id="f38"></a>38 | [Reporting a comment](https://mobbin.com/flows/cd549f05-89e6-4a17-ad4b-27e6c8b68053) | [175](#s175) → [205](#s205) → [206](#s206) → [207](#s207) → [208](#s208) |
| <a id="f39"></a>39 | [Searching a chat](https://mobbin.com/flows/e8bf3355-b202-431c-ada2-5ce3d5a2ce65) | [175](#s175) → [209](#s209) → [210](#s210) → [211](#s211) → [212](#s212) → [213](#s213) → [214](#s214) |
| <a id="f40"></a>40 | [Saving a chat](https://mobbin.com/flows/9345f36b-dfaf-4972-9dce-3e20362027fa) | [211](#s211) → [215](#s215) → [216](#s216) |
| <a id="f41"></a>41 | [Liking a comment](https://mobbin.com/flows/dcb2e278-ee70-465c-b19a-4a93872d5769) | [216](#s216) → [217](#s217) |
| <a id="f42"></a>42 | [Messages](https://mobbin.com/flows/d944ce1b-8b62-42e5-abde-4a9613eaa934) | [133](#s133) → [218](#s218) → [219](#s219) |
| <a id="f43"></a>43 | [Chatting with Flo Health Assistant](https://mobbin.com/flows/747a2069-a6d4-4c0a-b044-38e71b6a5c6a) | [220](#s220) → [221](#s221) → [222](#s222) → [223](#s223) → [224](#s224) → [225](#s225) → [226](#s226) → [227](#s227) → [228](#s228) → [229](#s229) → [230](#s230) → [231](#s231) → [232](#s232) |
| <a id="f44"></a>44 | [Flo Health Assistant information](https://mobbin.com/flows/2fd4ac09-0eee-4a24-82d4-3c74900aeb73) | [218](#s218) → [233](#s233) → [234](#s234) → [235](#s235) → [236](#s236) |
| <a id="f45"></a>45 | [Partner](https://mobbin.com/flows/1254fe86-1a6b-45bd-b405-a165cefde6d1) | [065](#s065) → [237](#s237) → [238](#s238) → [239](#s239) → [240](#s240) → [241](#s241) → [242](#s242) → [243](#s243) → [244](#s244) |
| <a id="f46"></a>46 | [Linking a partner](https://mobbin.com/flows/0eec4d57-5aee-4176-a5a3-b59b61ddbc5a) | [245](#s245) → [246](#s246) → [247](#s247) → [248](#s248) → [249](#s249) → [250](#s250) → [251](#s251) → [252](#s252) → [253](#s253) |
| <a id="f47"></a>47 | [Stop sharing with a partner](https://mobbin.com/flows/7c2fceff-624a-4c3f-a7af-0cf710ec76b8) | [249](#s249) → [254](#s254) → [255](#s255) → [256](#s256) → [257](#s257) → [258](#s258) |
| <a id="f48"></a>48 | [Settings](https://mobbin.com/flows/237e1721-df6d-4158-a785-9d7e5bfff81b) | [063](#s063) → [259](#s259) → [260](#s260) → [261](#s261) |
| <a id="f49"></a>49 | [Updating profile picture](https://mobbin.com/flows/4b4a29ac-b150-4558-a0f4-30ddc8f76daf) | [262](#s262) → [263](#s263) → [264](#s264) → [265](#s265) → [266](#s266) → [267](#s267) → [268](#s268) → [269](#s269) |
| <a id="f50"></a>50 | [Lifestyle settings](https://mobbin.com/flows/fc244787-62d0-497a-84a1-2134b8871b20) | [269](#s269) → [270](#s270) |
| <a id="f51"></a>51 | [Logging out](https://mobbin.com/flows/b3c69fe1-6e00-4ab7-bbcc-9f243d3b800e) | [269](#s269) → [271](#s271) → [272](#s272) |
| <a id="f52"></a>52 | [Switching to get pregnant mode](https://mobbin.com/flows/e90a7f74-85a2-4183-a838-79751bfad75f) | [262](#s262) → [273](#s273) → [274](#s274) → [275](#s275) → [276](#s276) → [277](#s277) |
| <a id="f53"></a>53 | [Switching to track pregnancy mode](https://mobbin.com/flows/f5d3a180-7a49-4e6d-9357-6b91bdb0bbdd) | [278](#s278) → [279](#s279) → [280](#s280) → [281](#s281) → [282](#s282) → [283](#s283) → [284](#s284) → [285](#s285) → [286](#s286) → [287](#s287) → [288](#s288) → [289](#s289) → [290](#s290) → [291](#s291) → [292](#s292) → [293](#s293) → [294](#s294) |
| <a id="f54"></a>54 | [Report](https://mobbin.com/flows/b19ab6a7-ebd5-40e5-be64-5d1ce1b9483a) | [262](#s262) → [295](#s295) → [296](#s296) |
| <a id="f55"></a>55 | [Editing Secret Chats profile](https://mobbin.com/flows/3ba416ab-a7c4-462f-ad6b-500ea2fef9ba) | [260](#s260) → [297](#s297) → [298](#s298) → [299](#s299) → [300](#s300) → [301](#s301) → [302](#s302) → [303](#s303) → [304](#s304) → [305](#s305) → [306](#s306) → [307](#s307) → [308](#s308) |
| <a id="f56"></a>56 | [Graphs & reports](https://mobbin.com/flows/3833c9af-e57e-4275-9f0d-1870048b425a) | [309](#s309) → [310](#s310) → [311](#s311) → [312](#s312) → [313](#s313) → [314](#s314) |
| <a id="f57"></a>57 | [Cycle and ovulation](https://mobbin.com/flows/149c65a5-1729-4826-ba50-883a68147d1b) | [309](#s309) → [315](#s315) → [316](#s316) |
| <a id="f58"></a>58 | [Switching to dark mode](https://mobbin.com/flows/c888ca2f-2249-4bf3-81bd-9ceba411f6c8) | [309](#s309) → [317](#s317) → [318](#s318) → [319](#s319) → [320](#s320) → [321](#s321) → [322](#s322) → [323](#s323) → [324](#s324) → [325](#s325) |
| <a id="f59"></a>59 | [Connecting to Health app](https://mobbin.com/flows/e87e4444-792f-4d37-88c8-07583cce5b5a) | [317](#s317) → [326](#s326) → [327](#s327) |
| <a id="f60"></a>60 | [Change language](https://mobbin.com/flows/537c64ea-bd65-4661-95be-10ee353469af) | [317](#s317) → [328](#s328) → [329](#s329) |
| <a id="f61"></a>61 | [Deleting an account](https://mobbin.com/flows/cf18d334-2bab-4dcb-83ea-758b5031c073) | [264](#s264) → [330](#s330) → [331](#s331) → [332](#s332) → [333](#s333) |
| <a id="f62"></a>62 | [Access code](https://mobbin.com/flows/47ce3d45-2e1b-4463-a671-5e16e5a70adf) | [309](#s309) → [334](#s334) → [335](#s335) → [336](#s336) → [337](#s337) |
| <a id="f63"></a>63 | [Reminders](https://mobbin.com/flows/4042d78e-1495-44ad-a52c-db0dfe1a2fa4) | [309](#s309) → [338](#s338) → [339](#s339) |
| <a id="f64"></a>64 | [Help](https://mobbin.com/flows/843b045d-de52-4c66-8727-bb2e315b0e0d) | [309](#s309) → [340](#s340) → [341](#s341) → [342](#s342) → [343](#s343) |
| <a id="f65"></a>65 | [About Flo](https://mobbin.com/flows/e42a2ca5-c11a-4457-8f32-bcddea32a010) | [309](#s309) → [344](#s344) → [345](#s345) → [346](#s346) |
| <a id="f66"></a>66 | [Privacy & security](https://mobbin.com/flows/7b90ff68-c1a8-4506-9861-52cc65ac60dc) | [344](#s344) → [347](#s347) → [348](#s348) → [349](#s349) |
| <a id="f67"></a>67 | [Logging in](https://mobbin.com/flows/99c6f163-e6da-41d4-8d3b-4009cfe5cf3a) | [014](#s014) → [350](#s350) → [351](#s351) → [352](#s352) → [353](#s353) → [354](#s354) → [065](#s065) |
| <a id="f68"></a>68 | [Live Activities](https://mobbin.com/flows/5b14475c-f16e-4572-a5a5-e748f3415888) | [355](#s355) |
| <a id="f69"></a>69 | [Dynamic Island](https://mobbin.com/flows/7f2015ef-cf27-41ac-aa20-7f0a5a13c8ae) | [356](#s356) → [357](#s357) |
| <a id="f70"></a>70 | [Widgets](https://mobbin.com/flows/95ff02e5-b2be-406d-a814-975fc2ee8952) | [358](#s358) |

## Screen guide

Each numbered link opens its source screen. PNG links address the local reference archive when it is available. Flow links return to the corresponding ordered route. The descriptions identify controls and transitions without transcribing personal fields or assessing anyone’s health.

### First launch, privacy and goals

<a id="s001"></a>**[001](https://mobbin.com/screens/5f6c02be-124a-462c-bc41-9c129636f468)** · [PNG](../references/mobbin/screens/001.png) · [Flow 1](#f1)

A muted rose launch screen centers a large white feather above the wordmark. The upper status icons and lower home indicator are the only other elements. There is no visible decision to make.

<a id="s002"></a>**[002](https://mobbin.com/screens/8b28dd9a-b3dc-4ac0-837e-f0a640de6884)** · [PNG](../references/mobbin/screens/002.png) · [Flow 1](#f1)

The logo shrinks into the top bar and the background turns pale. Scattered flowers frame a two-line greeting in heavy black type. The open center creates a quiet transition into setup.

<a id="s003"></a>**[003](https://mobbin.com/screens/a9d886f2-949e-4418-9bbb-58831cbec628)** · [PNG](../references/mobbin/screens/003.png) · [Flow 1](#f1)

The floral frame remains while the central copy becomes a large promotional ranking and a small source note. The ranking is a claim in the reference screen. It supplies no acceptance threshold for a local build.

<a id="s004"></a>**[004](https://mobbin.com/screens/39c13cc9-7471-497f-aa8c-390ee28d3e51)** · [PNG](../references/mobbin/screens/004.png) · [Flow 1](#f1)

A coral shield and gears introduce the consent page. The first two agreement rows use empty circles and pink links. The lower Next action is pale while separate text offers a way to accept everything.

<a id="s005"></a>**[005](https://mobbin.com/screens/84bf35b2-2465-4037-b359-30203277bda8)** · [PNG](../references/mobbin/screens/005.png) · [Flow 1](#f1)

Scrolling reveals a longer activity-tracking choice beneath the health-data and terms rows. The illustration recedes past the upper edge. The master action and disabled progression remain visible at the bottom.

<a id="s006"></a>**[006](https://mobbin.com/screens/9524933d-5f9c-415f-9c2b-fb95b4ee5693)** · [PNG](../references/mobbin/screens/006.png) · [Flow 1](#f1)

All three circles are pink with white checks and Next is saturated. This capture establishes the all-selected appearance. It leaves the behavior of each partial combination open for independent testing.

<a id="s007"></a>**[007](https://mobbin.com/screens/10706c90-0133-4bcf-a764-01f7f579e5ca)** · [PNG](../references/mobbin/screens/007.png) · [Flow 1](#f1)

A small greeting precedes a question about the preferred name. A wide gray text field is empty, Continue is subdued and Skip remains at the upper right for a person who prefers to omit the field.

<a id="s008"></a>**[008](https://mobbin.com/screens/422a6e39-c85f-4cc5-b6b2-e78a14a2ed21)** · [PNG](../references/mobbin/screens/008.png) · [Flow 1](#f1)

The field now contains a centered value in bold type and the lower Continue pill turns pink. The surrounding whitespace and upper Skip affordance stay in place.

<a id="s009"></a>**[009](https://mobbin.com/screens/de01718a-56a4-4b8f-8800-eba4e72a671c)** · [PNG](../references/mobbin/screens/009.png) · [Flow 1](#f1)

A small pink feather and centered greeting acknowledge the preceding entry. The input controls have disappeared. Revisiting this route with a skipped name should avoid displaying stale text from another session.

<a id="s010"></a>**[010](https://mobbin.com/screens/75520e71-c4c8-46f1-91fd-8b39f3fa6fe7)** · [PNG](../references/mobbin/screens/010.png) · [Flow 1](#f1)

Two full-width gray rows ask whether the app is being used personally or with an existing partner code. This early fork distinguishes a private journal setup from a connection workflow.

<a id="s011"></a>**[011](https://mobbin.com/screens/e3a60441-f280-4387-aedd-685abf509467)** · [PNG](../references/mobbin/screens/011.png) · [Flow 1](#f1)

The year-of-birth prompt uses a single wheel. A neutral Select row occupies the middle band between faded years. The screen has no enabled lower action in this initial capture.

<a id="s012"></a>**[012](https://mobbin.com/screens/2f9f95d1-4d86-433b-9234-c405508abdb6)** · [PNG](../references/mobbin/screens/012.png) · [Flow 1](#f1)

Scrolling the wheel centers a year in bold. A wider pink Next button appears near the bottom while nearby years fade above and below the active band.

<a id="s013"></a>**[013](https://mobbin.com/screens/3560383e-f9c5-4aab-8ec1-d9639f7b46e9)** · [PNG](../references/mobbin/screens/013.png) · [Flow 1](#f1)

A quotation occupies the upper white panel above a clinician portrait on pink. Highlighted words and a professionally identified speaker provide social proof. Next resumes setup without asking for another personal value.

<a id="s014"></a>**[014](https://mobbin.com/screens/f78d02ab-4ae7-471e-ab3a-f31a46a0d9d2)** · [PNG](../references/mobbin/screens/014.png) · [Flow 1](#f1) · [Flow 67](#f67)

The goal selector offers eight illustrated cards in two columns. A short line permits multiple choices. A small Log In link in the corner offers a separate return path for an existing account.

<a id="s015"></a>**[015](https://mobbin.com/screens/ac738e9a-4e79-45c8-bc56-7d227efc4242)** · [PNG](../references/mobbin/screens/015.png) · [Flow 1](#f1)

Two goal cards now have thin coral outlines. The others retain their neutral backgrounds. A pink Next action appears below the grid so selection and advancement remain separate decisions.

<a id="s016"></a>**[016](https://mobbin.com/screens/44405cd8-e7cb-4640-9778-969032ac7ac6)** · [PNG](../references/mobbin/screens/016.png) · [Flow 1](#f1)

A smiling green battery appears in a pastel cloud scene beneath a speech bubble. The character introduces the well-being feature. A single Next button sits in a white footer.

<a id="s017"></a>**[017](https://mobbin.com/screens/4026a46c-9193-4d74-9d0f-c58f76a06729)** · [PNG](../references/mobbin/screens/017.png) · [Flow 1](#f1)

The battery stays centered while its message changes and a teal seal overlaps the bubble. The stable footer lets the reader progress without needing to track the moving illustration.

<a id="s018"></a>**[018](https://mobbin.com/screens/f4afbc87-8e97-41d4-86ce-1ba27bc3ce4a)** · [PNG](../references/mobbin/screens/018.png) · [Flow 1](#f1)

Stars around the character mark the final introduction. The footer changes to a readiness action and the bubble invites the person to start the next part of setup.

### Personalization and initial calendar

<a id="s019"></a>**[019](https://mobbin.com/screens/43e360e7-4ce3-48ab-90b4-8cc8514a4466)** · [PNG](../references/mobbin/screens/019.png) · [Flow 1](#f1) · [Flow 2](#f2)

A thin progress line and Skip appear over the cloud header. The small battery now introduces a multi-select list of reasons for using the app. Each gray row has an unfilled trailing circle.

<a id="s020"></a>**[020](https://mobbin.com/screens/56bdc12d-619b-46f0-9921-2f22dd0a00ec)** · [PNG](../references/mobbin/screens/020.png) · [Flow 2](#f2)

Selecting a reason turns its row coral, fills its check and expands supporting text underneath the label. The other rows move down. Next remains within easy reach near the lower edge.

<a id="s021"></a>**[021](https://mobbin.com/screens/0ac8d5f6-13c5-4aa9-a87a-42341b4647ee)** · [PNG](../references/mobbin/screens/021.png) · [Flow 2](#f2)

The reasons list gives way to a full illustration. Floating cards representing cycle, sleep, symptoms and activity surround the battery and explain the kinds of inputs the feature will use.

<a id="s022"></a>**[022](https://mobbin.com/screens/3da6d37f-91d9-4f33-bf37-3d5cf197c66b)** · [PNG](../references/mobbin/screens/022.png) · [Flow 2](#f2)

A new prompt asks about the person’s relationship with their period. Five broad answer rows each end with an expressive symbol. The progress line and upper-right Skip remain available.

<a id="s023"></a>**[023](https://mobbin.com/screens/15691420-87a0-44be-a5a6-32b21fc74998)** · [PNG](../references/mobbin/screens/023.png) · [Flow 2](#f2)

One answer expands into a coral panel with contextual acknowledgment. The other answers stay visible below it and a Next button appears over the lower part of the list.

<a id="s024"></a>**[024](https://mobbin.com/screens/a0614937-9e0f-49ab-8e86-f5b600d00ead)** · [PNG](../references/mobbin/screens/024.png) · [Flow 2](#f2)

A collage of calendar, heart, journal and clock imagery illustrates the breadth of tracking. A prominent activity statistic appears in the heading with a smaller explanatory block and a single continuation button.

<a id="s025"></a>**[025](https://mobbin.com/screens/07674025-151b-4f00-8cb1-1fbf410bfcc1)** · [PNG](../references/mobbin/screens/025.png) · [Flow 2](#f2)

A pastel promotional screen arranges review excerpts around a large ratings claim and laurel motif. This state explains the reference’s persuasion sequence without supplying a personal recommendation.

<a id="s026"></a>**[026](https://mobbin.com/screens/c3b3868a-ddfb-472e-9c6b-39464fc248b8)** · [PNG](../references/mobbin/screens/026.png) · [Flow 2](#f2)

A winding path rises toward the battery through locked milestones. A white bubble identifies cycle information as the next topic. The lower action leads into data entry.

<a id="s027"></a>**[027](https://mobbin.com/screens/1e7f9a55-0251-421a-93fd-a1b139dae906)** · [PNG](../references/mobbin/screens/027.png) · [Flow 2](#f2)

A calendar illustration and Apple Health badge introduce period history. The primary option opens manual logging and a separate button offers an import route. The screen alone cannot establish that Health access has been granted.

<a id="s028"></a>**[028](https://mobbin.com/screens/9e073a5a-a4a0-412a-944f-802b6c4c97db)** · [PNG](../references/mobbin/screens/028.png) · [Flow 2](#f2)

The first calendar prompt asks for the start of the most recent period. Past dates have empty circles, the current day is distinguished and later dates are faint. Skip and an uncertainty option allow missing history.

<a id="s029"></a>**[029](https://mobbin.com/screens/b2be87ee-9bd6-4592-9a02-4fc8b92a4e1b)** · [PNG](../references/mobbin/screens/029.png) · [Flow 2](#f2)

Scrolling upward into earlier dates reveals a Back to Today control. The question and lower uncertainty option stay available while a second month enters the viewport.

<a id="s030"></a>**[030](https://mobbin.com/screens/cbc6bffa-a33f-4bb5-8bfd-52a9c49df368)** · [PNG](../references/mobbin/screens/030.png) · [Flow 2](#f2)

A selected start date generates a proposed five-day range with coral checks. The heading now explains that the range can be adjusted. Confirm appears at the bottom as an explicit commit action.

<a id="s031"></a>**[031](https://mobbin.com/screens/b635af80-39f7-43e4-a36e-9080ceaf97db)** · [PNG](../references/mobbin/screens/031.png) · [Flow 2](#f2)

A colored curve, phase labels and a dotted position marker introduce a likely cycle phase. The caption frames the result as an estimate. It is a presentation state and supplies no independently verified medical finding.

<a id="s032"></a>**[032](https://mobbin.com/screens/9159416e-5b48-4719-a7d1-05881fae936c)** · [PNG](../references/mobbin/screens/032.png) · [Flow 2](#f2)

A pale loading screen centers the battery, orbiting accents and an analysis message. A small promotional figure and attribution sit beneath it. Recorded waiting time cannot establish the duration or nature of any calculation.

<a id="s033"></a>**[033](https://mobbin.com/screens/1e6809c1-22a2-4e1e-9394-ae7f11fc9a78)** · [PNG](../references/mobbin/screens/033.png) · [Flow 2](#f2)

The symptom prompt shows six circular choices in two rows, including an explicit none option. Each illustration has a caption. Skip remains available before any symptom is selected.

<a id="s034"></a>**[034](https://mobbin.com/screens/87d6a4de-506c-4924-8aa2-a6914d324246)** · [PNG](../references/mobbin/screens/034.png) · [Flow 2](#f2)

One circular option acquires a pink outline and a check. A wide Apply action appears under the choices, allowing review before the entries leave the selection screen.

### Partner introduction and guided setup

<a id="s035"></a>**[035](https://mobbin.com/screens/7a5c2549-2d42-44fe-9893-de1c70dfedd6)** · [PNG](../references/mobbin/screens/035.png) · [Flow 2](#f2) · [Flow 3](#f3)

An illustrated couple introduces partner sharing. A color-accented headline, three short benefit statements, an invitation button and a secondary refusal describe the choice. The prompt alone represents no authorization to share.

<a id="s036"></a>**[036](https://mobbin.com/screens/4c8918f5-6773-44a6-9d62-5528b296d08a)** · [PNG](../references/mobbin/screens/036.png) · [Flow 2](#f2)

A pale pink height-entry page shows the currently selected measurement above a multi-column wheel. The upper progress indicator and lower Next remain visible around the central value.

<a id="s037"></a>**[037](https://mobbin.com/screens/e4fa887a-5383-4476-bec2-40941fd87294)** · [PNG](../references/mobbin/screens/037.png) · [Flow 2](#f2)

The wheel changes one component of the measurement while the unit stays the same. The large preview updates to match the active row. No other part of the setup needs to be repeated.

<a id="s038"></a>**[038](https://mobbin.com/screens/58434946-0daf-4518-9e3e-0c7cc5d85e1b)** · [PNG](../references/mobbin/screens/038.png) · [Flow 2](#f2)

A dark violet path introduces sleep questions with the battery in nightwear. An illustrated book and lock occupy later points along the path. Next is still a high-contrast pink pill.

<a id="s039"></a>**[039](https://mobbin.com/screens/712d0bb6-bad1-42b0-b550-a370492060e3)** · [PNG](../references/mobbin/screens/039.png) · [Flow 2](#f2)

A white panel rises over the violet header and presents four duration ranges. The small sleeping character remains above it. Each answer uses a full-width gray row large enough for a multiline label.

<a id="s040"></a>**[040](https://mobbin.com/screens/5bf8c42f-273c-4c59-97eb-6a3f8f2f90bb)** · [PNG](../references/mobbin/screens/040.png) · [Flow 2](#f2)

A ring-shaped sleep summary and illustrated character occupy the upper violet area. A white lower card provides encouraging feedback and Next. The displayed score is part of the reference’s feedback design.

<a id="s041"></a>**[041](https://mobbin.com/screens/cd943362-0766-4d1d-9310-3eeb09981c29)** · [PNG](../references/mobbin/screens/041.png) · [Flow 2](#f2)

A trophy with a ribbon anchors another promotional claim. Below it a circular progress indicator advances while the app says it is personalizing the experience. The percentage is a transient loading state.

<a id="s042"></a>**[042](https://mobbin.com/screens/868ae8df-de9c-43fd-adc4-2342899ff3af)** · [PNG](../references/mobbin/screens/042.png) · [Flow 2](#f2)

Two overlapping panels compare experiences with and without the product. Gray and green status symbols accompany the illustrated batteries. A single lower button moves past the comparison.

<a id="s043"></a>**[043](https://mobbin.com/screens/11f70b63-2921-489d-b57a-db4ad22356da)** · [PNG](../references/mobbin/screens/043.png) · [Flow 2](#f2)

A short pledge appears above a glowing seal on a cream background. The prompt asks for a sustained press. In the timed sequence the coral circle expands across the viewport before the character appears. An accessible alternative should reach the same endpoint.

### Plans, checkout and return

<a id="s044"></a>**[044](https://mobbin.com/screens/517f6841-6396-424f-b9f0-d285e5d3736a)** · [PNG](../references/mobbin/screens/044.png) · [Flow 2](#f2) · [Flow 4](#f4)

A plan chooser replaces setup. A rating and testimonial sit above selectable pricing rows, including a trial entry. The active plan carries an outline. Restore, expanded plan options and limited access occupy less prominent positions.

<a id="s045"></a>**[045](https://mobbin.com/screens/0519de54-17e1-42be-81c1-3c2eed6065af)** · [PNG](../references/mobbin/screens/045.png) · [Flow 3](#f3)

The alternate invitation branch presents a pairing code in a wide gray field. Send and Skip have distinct emphasis, and a privacy note asks the reader to choose a trusted recipient. The code itself is omitted here.

<a id="s046"></a>**[046](https://mobbin.com/screens/f9b48b6a-702b-439c-9b59-331cca33fc8f)** · [PNG](../references/mobbin/screens/046.png) · [Flow 3](#f3)

A welcome graphic previews the Partner tab. Three checklist steps distinguish creation of an invitation from its use by another person. Only the first is marked complete. A lower action returns to the private experience.

<a id="s047"></a>**[047](https://mobbin.com/screens/7400674a-9772-48bc-a56c-471ce1fabc2e)** · [PNG](../references/mobbin/screens/047.png) · [Flow 4](#f4)

Viewing all plans opens a white sheet above a dimmed offer page. Trial and non-trial groups are separate. A yearly option in the lower group is selected, and Continue and Go Back sit beneath the remaining choices.

<a id="s048"></a>**[048](https://mobbin.com/screens/fbc11554-9438-45f6-84b3-994350c4606b)** · [PNG](../references/mobbin/screens/048.png) · [Flow 4](#f4)

Selecting the trial moves the outline and check to the first group. The primary action updates its wording to describe the selected trial. The other plans remain visible for direct comparison.

<a id="s049"></a>**[049](https://mobbin.com/screens/3b8680dc-4d26-49d7-a609-b9c7cd306e01)** · [PNG](../references/mobbin/screens/049.png) · [Flow 4](#f4)

The lower sheet contracts to a spinner and a back action over the original dimmed plans. A pending request replaces the ordinary purchase controls. This frame alone cannot establish a transaction.

<a id="s050"></a>**[050](https://mobbin.com/screens/d9e6b578-e138-4980-99ed-19e58ecd74f9)** · [PNG](../references/mobbin/screens/050.png) · [Flow 4](#f4)

A white feather appears on a saturated magenta celebration with bunting and confetti. The headline acknowledges Premium and a black action exits the success page. A provider receipt would be needed to verify actual entitlement.

<a id="s051"></a>**[051](https://mobbin.com/screens/2a423b12-43d2-41e6-bd00-71ae90d78ad3)** · [PNG](../references/mobbin/screens/051.png) · [Flow 4](#f4)

A separate promotional screen offers a wrapped gift centered on white. The close icon is at the upper left and the gradient Open action spans almost the entire lower edge.

<a id="s052"></a>**[052](https://mobbin.com/screens/3ec4a23a-08e5-4d22-a019-45ae61dd261c)** · [PNG](../references/mobbin/screens/052.png) · [Flow 4](#f4)

Opening the gift reveals a discount card, crossed-out original amount, replacement yearly amount and smaller renewal language. Continue remains separate from the close icon. Prices belong to the captured storefront.

<a id="s053"></a>**[053](https://mobbin.com/screens/a74eb2ef-f615-4c98-8132-587478c8155c)** · [PNG](../references/mobbin/screens/053.png) · [Flow 4](#f4)

A celebratory illustration and centered welcome message acknowledge setup. A gradient call to action offers a tour of personalized features. Existing account information is deliberately absent from this description.

<a id="s054"></a>**[054](https://mobbin.com/screens/f8e83493-276f-4135-8344-80db62854b62)** · [PNG](../references/mobbin/screens/054.png) · [Flow 4](#f4)

The first tour page layers three small dashboard examples above a premium marker and short explanation. A row of page indicators signals additional cards. Get Started anchors the lower edge.

<a id="s055"></a>**[055](https://mobbin.com/screens/e91cde1b-542d-4989-8921-596ccb2a07c7)** · [PNG](../references/mobbin/screens/055.png) · [Flow 4](#f4)

A separate reminder screen shows a phone, an enabled switch and a vertical timeline covering the trial and its end. The button offers to set a reminder. The visible switch alone does not verify scheduling.

<a id="s056"></a>**[056](https://mobbin.com/screens/534781e0-f4da-4cc9-85b9-7ba6960cf5a8)** · [PNG](../references/mobbin/screens/056.png) · [Flow 4](#f4)

A darker illustrated promotional card introduces an optional course with a distinct price and duration. A top-left close and lower continuation action keep this offer separable from the earlier subscription flow.

<a id="s057"></a>**[057](https://mobbin.com/screens/1d0581a5-a1ee-440b-948c-9e77726badcf)** · [PNG](../references/mobbin/screens/057.png) · [Flow 4](#f4)

A second illustration and a large social-proof statement introduce the topic. The same close position is retained while the lower action changes to solid coral. The statistic is promotional content within this capture.

### Account setup and provider boundaries

<a id="s058"></a>**[058](https://mobbin.com/screens/2167e93b-8391-43a2-b984-71b2997986bb)** · [PNG](../references/mobbin/screens/058.png) · [Flow 4](#f4) · [Flow 5](#f5)

A registration gateway presents three choices for identity providers and email. A black first button and two pale alternatives sit below a promotional claim. Closing remains possible without entering account details.

<a id="s059"></a>**[059](https://mobbin.com/screens/e9004522-54c4-4a84-9796-e2a1ccaab548)** · [PNG](../references/mobbin/screens/059.png) · [Flow 5](#f5)

Choosing email opens a hosted registration sheet. The provider domain and close icon sit above the form. Two alternative identity buttons, an empty email field and a pale Continue action appear in the first state.

<a id="s060"></a>**[060](https://mobbin.com/screens/2ac73183-e36d-4491-9654-321fc9618913)** · [PNG](../references/mobbin/screens/060.png) · [Flow 5](#f5)

The email field is populated and Continue becomes coral. The form stays on the registration step. For a test capture, replace the value with a synthetic address and mask it before sharing.

<a id="s061"></a>**[061](https://mobbin.com/screens/094c901d-68b3-4a4b-ac95-6b565f29b180)** · [PNG](../references/mobbin/screens/061.png) · [Flow 5](#f5)

The account field is now summarized with an Edit link. A second field accepts a protected value, accompanied by a visibility control and a list of requirements. Continue remains muted while the field is empty.

<a id="s062"></a>**[062](https://mobbin.com/screens/443dfbd3-8087-45d0-942d-02e85310b320)** · [PNG](../references/mobbin/screens/062.png) · [Flow 5](#f5)

Masked entry changes the requirement indicators to green and activates Continue. These visible validation states are sufficient for interface review. Credentials and identifying values must stay outside the evidence set.

### Today and the cycle explanation

<a id="s063"></a>**[063](https://mobbin.com/screens/6d897c11-63eb-4aca-8603-4362d8cf1c7c)** · [PNG](../references/mobbin/screens/063.png) · [Flow 5](#f5) · [Flow 6](#f6) · [Flow 7](#f7) · [Flow 8](#f8) · [Flow 48](#f48)

Today opens with a profile icon, centered date and calendar shortcut above a week strip. A large countdown dominates a soft peach landscape. Circular log actions lead into daily cards and a five-destination tab bar.

<a id="s064"></a>**[064](https://mobbin.com/screens/a0ed2a1d-65ed-4af6-b74e-6434bee6ffde)** · [PNG](../references/mobbin/screens/064.png) · [Flow 6](#f6)

An assistant invitation rises over a dimmed Today. It references an earlier entry, offers a timed prompt and a coral start action, and provides a small dismissal control. The underlying selected day remains visible.

<a id="s065"></a>**[065](https://mobbin.com/screens/367f9bfa-349a-4954-9160-1b571befe221)** · [PNG](../references/mobbin/screens/065.png) · [Flow 6](#f6) · [Flow 9](#f9) · [Flow 17](#f17) · [Flow 18](#f18) · [Flow 25](#f25) · [Flow 45](#f45) · [Flow 67](#f67)

An alternate Today state displays an active period day and the battery character. A highlighted date and dotted future dates form the week strip. Edit, symptom, intimacy and check-in actions precede the stories rail.

<a id="s066"></a>**[066](https://mobbin.com/screens/407c7c12-b406-41fa-bc78-1d2998769af1)** · [PNG](../references/mobbin/screens/066.png) · [Flow 6](#f6)

Scrolling down retains the compact date header. A large topical card combines a photo, short list and single action. The next row contains smaller media cards with watch and read durations.

<a id="s067"></a>**[067](https://mobbin.com/screens/5874a863-fd88-4908-b35d-ef8aca12f9cf)** · [PNG](../references/mobbin/screens/067.png) · [Flow 6](#f6)

A symptom-checker module uses a white card, caution symbol, short introduction and contrasting inset action. A disclaimer beneath the card separates the informational experience from individual assessment.

<a id="s068"></a>**[068](https://mobbin.com/screens/57671349-6edf-40b1-afa8-be24f0578be7)** · [PNG](../references/mobbin/screens/068.png) · [Flow 6](#f6)

My Cycles compresses several historical metrics into labeled rows with right-aligned status symbols. A smaller assistant panel offers a detailed report and the first cycle-history rows appear beneath it.

<a id="s069"></a>**[069](https://mobbin.com/screens/f6d63077-ff15-4404-aa38-a076250b65e5)** · [PNG](../references/mobbin/screens/069.png) · [Flow 6](#f6) · [Flow 20](#f20)

Cycle History presents date spans and strings of colored dots, with a See All route at the upper right. A violet sleep card follows, contrasting its circular score with the linear history rows above.

<a id="s070"></a>**[070](https://mobbin.com/screens/5c350438-df12-4d7d-8308-ab5eafbd84c5)** · [PNG](../references/mobbin/screens/070.png) · [Flow 6](#f6) · [Flow 21](#f21)

The sleep card occupies most of the viewport. A large ring, short interpretation and Show Me button lead to detail. A lighter trend module starts beneath the card.

<a id="s071"></a>**[071](https://mobbin.com/screens/ce72a902-eec7-405c-949e-7235468e4483)** · [PNG](../references/mobbin/screens/071.png) · [Flow 6](#f6)

A cycle-trend explanation sits above a sparse dated plot. Period lengths use a vertical scale, and a small information control offers context. The next section introduces patterns in logged symptoms.

<a id="s072"></a>**[072](https://mobbin.com/screens/2fa83623-a30a-4e47-9214-e134482c41ed)** · [PNG](../references/mobbin/screens/072.png) · [Flow 6](#f6)

A symptom-pattern card combines an icon, contextual text, several aligned rows of calendar dots and a secondary commentary action. A small count beneath the card marks its position in a collection.

<a id="s073"></a>**[073](https://mobbin.com/screens/4b026b65-b03b-419b-88ee-898371cf1641)** · [PNG](../references/mobbin/screens/073.png) · [Flow 7](#f7)

Opening cycle information replaces Today with a white page, close button and colored circular position marker. A centered stage heading leads into explanatory text, a caution and a list of possible follow-up topics.

<a id="s074"></a>**[074](https://mobbin.com/screens/0606cfb7-a6cb-4c6a-98fe-23a50f872054)** · [PNG](../references/mobbin/screens/074.png) · [Flow 7](#f7)

Scrolling moves the stage heading into a compact blue header while the caution stays in the document. Additional links offer conversations or a return to logging, each with its own colored icon.

### Recording a period and opening the battery

<a id="s075"></a>**[075](https://mobbin.com/screens/8cc6078f-35fe-4765-b4b9-4d4c9de9c57e)** · [PNG](../references/mobbin/screens/075.png) · [Flow 8](#f8)

The period editor displays consecutive months, selected historical dates, a filled current-day mark and dotted future candidates. Cancel and Save sit at opposite ends of a fixed bottom bar.

<a id="s076"></a>**[076](https://mobbin.com/screens/a00dbb22-66b8-4b53-aaaa-6c8e4b3a054e)** · [PNG](../references/mobbin/screens/076.png) · [Flow 8](#f8)

Returning from Save places a large white processing circle over Today. The selected date strip remains above it and the row of shortcuts stays aligned below, preserving the context of the update.

<a id="s077"></a>**[077](https://mobbin.com/screens/65edae2a-53de-4a3b-b844-401ab00356eb)** · [PNG](../references/mobbin/screens/077.png) · [Flow 8](#f8)

The same circle turns coral and displays a checkmark with a completion message. This state acknowledges the update. Verifying that the underlying dates changed requires reopening the editor.

<a id="s078"></a>**[078](https://mobbin.com/screens/a77fa3a7-a7d2-420b-a57d-c30a4c684962)** · [PNG](../references/mobbin/screens/078.png) · [Flow 8](#f8)

The temporary circle is gone. The dashboard now shows the first period day and an Edit Period shortcut in the former logging position. A deeper pink landscape reinforces the changed daily state.

<a id="s079"></a>**[079](https://mobbin.com/screens/b7cf47fb-2a0c-4ef0-9872-06eb1f311b3c)** · [PNG](../references/mobbin/screens/079.png) · [Flow 9](#f9) · [Flow 10](#f10)

The Battery tab opens in a full-screen panel. A small segmented control switches between Chat and Battery. An illustrated gauge, short trend line and current-day explanation precede symptom and sleep rows.

<a id="s080"></a>**[080](https://mobbin.com/screens/6fcc6dad-4e5e-479d-a92c-9448355d8e73)** · [PNG](../references/mobbin/screens/080.png) · [Flow 9](#f9)

Farther down, the top illustration has scrolled away. Separate white rows expose the day’s entries, sleep summary and activity summary, followed by a link explaining the battery. Each row carries its own disclosure affordance.

<a id="s081"></a>**[081](https://mobbin.com/screens/d9c97148-9e1e-4f64-a9d2-0dacae37a7bd)** · [PNG](../references/mobbin/screens/081.png) · [Flow 10](#f10)

Switching from Battery to Chat retains the cloud scene, now with a smaller character above a dated introduction. The assistant names the categories it can discuss. A caution and privacy link remain at the foot of the conversation.

<a id="s082"></a>**[082](https://mobbin.com/screens/aba810c2-c7c4-4589-9396-1a4487560383)** · [PNG](../references/mobbin/screens/082.png) · [Flow 10](#f10)

The introduction scrolls to a set of three suggested responses. Each white pill has a short colored label. There is enough space around the choices for them to read as separate paths through the conversation.

<a id="s083"></a>**[083](https://mobbin.com/screens/39b549f0-a0a1-4ed2-9a21-13c1295e8832)** · [PNG](../references/mobbin/screens/083.png) · [Flow 10](#f10)

Selecting a prompt moves it into a right-aligned coral bubble. A muted progress line appears underneath while the response is prepared. The top segmented control and close button remain available.

<a id="s084"></a>**[084](https://mobbin.com/screens/89667f83-cb93-4b56-b6e3-088c8403bea6)** · [PNG](../references/mobbin/screens/084.png) · [Flow 10](#f10)

The reply occupies several left-aligned paragraphs with feedback controls underneath. A further suggestion appears near the bottom. Reproducing the layout requires synthetic text and a clearly identified example conversation.

### Daily logging and selected categories

<a id="s085"></a>**[085](https://mobbin.com/screens/50ee5b0d-1cc3-4df3-9f54-f771317c61e4)** · [PNG](../references/mobbin/screens/085.png) · [Flow 11](#f11)

A different Today example uses a teal landscape, a larger countdown and a single white Log Period pill. The daily rail begins with a plus tile. The alternate visible schedule belongs to this fixture, independent of the earlier captured date.

<a id="s086"></a>**[086](https://mobbin.com/screens/a267d431-6579-40d2-bd12-46fb5bfed3a6)** · [PNG](../references/mobbin/screens/086.png) · [Flow 11](#f11)

The entry sheet nearly fills the screen. Previous and next arrows flank the active day, a search bar precedes quick choices and an Edit link sits beside Categories. Colored chips wrap within white groups.

<a id="s087"></a>**[087](https://mobbin.com/screens/ef9d56e1-288d-4119-b280-47a5bccf28b8)** · [PNG](../references/mobbin/screens/087.png) · [Flow 11](#f11)

Selecting a quick choice adds a colored outline and small check to its icon. A matching chip farther down the sheet changes too, and Apply becomes a bright, wide control near the lower edge.

<a id="s088"></a>**[088](https://mobbin.com/screens/90920655-4b09-453a-aeb8-f2bd5128f6a1)** · [PNG](../references/mobbin/screens/088.png) · [Flow 11](#f11)

Further down, rows of pink symptom chips give way to a purple discharge group. A selected chip has a clear border and checkmark. The search bar and Apply action stay available while the list scrolls.

<a id="s089"></a>**[089](https://mobbin.com/screens/1c04d2e4-aafc-432b-bd1d-a2f1e89fce22)** · [PNG](../references/mobbin/screens/089.png) · [Flow 11](#f11)

Green activity chips precede blue medication groups. One medication choice has a selection outline. Separate rows offer reminder setup and adding another item, preserving the distinction between a daily entry and a schedule.

<a id="s090"></a>**[090](https://mobbin.com/screens/88782af7-01e9-4791-865e-b83cdfec1891)** · [PNG](../references/mobbin/screens/090.png) · [Flow 11](#f11)

A counter card pairs a current water total and goal with minus and plus controls. The next card shows an empty weight entry with a pencil and chart link. Apply floats above the following category.

<a id="s091"></a>**[091](https://mobbin.com/screens/8d7176e6-a7d7-4b96-bbd6-8daf1c7ffdad)** · [PNG](../references/mobbin/screens/091.png) · [Flow 11](#f11)

A bottom sheet dims the daily editor and presents a weight wheel. Whole and fractional values share the highlighted band with a unit column. Close and Done give the picker its own draft lifecycle.

<a id="s092"></a>**[092](https://mobbin.com/screens/dfaac0d6-2351-4458-86cc-05590c463790)** · [PNG](../references/mobbin/screens/092.png) · [Flow 11](#f11)

The picker dismisses to a populated weight card. A bold value, unit, trash and pencil confirm that the entry is editable. Basal temperature remains empty below it and the parent Apply action is still available.

<a id="s093"></a>**[093](https://mobbin.com/screens/a3b4647a-7620-47fb-b22f-6bdff85002fd)** · [PNG](../references/mobbin/screens/093.png) · [Flow 11](#f11)

A second bottom picker accepts basal temperature with greater fractional precision and a distinct unit column. Its title and completion action remain separate from the weight editor, even though both use the same wheel treatment.

<a id="s094"></a>**[094](https://mobbin.com/screens/d43c1dc1-ac7a-4591-b97a-72e1255b94b5)** · [PNG](../references/mobbin/screens/094.png) · [Flow 11](#f11)

Returning to the main sheet exposes a temperature value in the displayed unit. The chart link, edit and delete icons remain within its own card and the other measurements stay visible.

<a id="s095"></a>**[095](https://mobbin.com/screens/42082adb-fc27-46e5-b21d-a525e875e493)** · [PNG](../references/mobbin/screens/095.png) · [Flow 11](#f11)

The lower list now exposes Notes with muted placeholder text. Its pencil, delete position and white container follow the layout of the numeric entries even though it opens a free-text editor.

<a id="s096"></a>**[096](https://mobbin.com/screens/4fe041c3-33c5-47b7-9958-9f521084bc98)** · [PNG](../references/mobbin/screens/096.png) · [Flow 11](#f11)

The full note editor gives the text area most of the screen. Close and Clear flank the upper region, and a wide pink Done button sits immediately above the keyboard.

<a id="s097"></a>**[097](https://mobbin.com/screens/61bfd1df-26fe-4213-be3b-75e6e60141b5)** · [PNG](../references/mobbin/screens/097.png) · [Flow 11](#f11)

Entering a short note replaces the placeholder and activates Clear. The cursor remains visible and the keyboard stays up. No note content needs to be copied into a comparison report.

<a id="s098"></a>**[098](https://mobbin.com/screens/129329ed-d141-4a94-b894-152a38b6e726)** · [PNG](../references/mobbin/screens/098.png) · [Flow 11](#f11)

The note returns as a small preview inside the Notes card. Weight and temperature remain intact above it. The persistent Apply action indicates that the day-level editing session still has its own confirmation.

<a id="s099"></a>**[099](https://mobbin.com/screens/2e876dc1-dee4-4462-bc62-c749b20320bc)** · [PNG](../references/mobbin/screens/099.png) · [Flow 11](#f11)

Applying the day returns to the teal Today view. A spinner and short update label temporarily replace the central countdown, while the selected date and daily story tiles remain in place.

<a id="s100"></a>**[100](https://mobbin.com/screens/2618893d-3f05-4289-b609-5e9e1cca276e)** · [PNG](../references/mobbin/screens/100.png) · [Flow 11](#f11)

A large black check replaces the spinner and the caption acknowledges an updated display. Newly relevant story cards appear below the hero. They provide a visual cue to refresh while leaving the journal entry distinct.

<a id="s101"></a>**[101](https://mobbin.com/screens/a9b24b05-811b-4a77-9cef-91beb6a51b84)** · [PNG](../references/mobbin/screens/101.png) · [Flow 11](#f11)

Once feedback clears, the countdown returns with an explanatory line and a Learn More route. The foreground strip and refreshed stories are visible together. A repeat visit to the day is needed to confirm persisted entries.

### Test entries, reminders and charts

<a id="s102"></a>**[102](https://mobbin.com/screens/b6e67a3d-1c23-4c96-ae79-ec874a399638)** · [PNG](../references/mobbin/screens/102.png) · [Flow 12](#f12)

The test category has a small Tutorial link, a log action and additional teal choices. An orange miscellaneous group and green activity section below help locate the category within the longer daily editor.

<a id="s103"></a>**[103](https://mobbin.com/screens/67caec4c-8a77-42be-80ea-ad734b1a71da)** · [PNG](../references/mobbin/screens/103.png) · [Flow 12](#f12)

Opening the test logger produces a bottom sheet with two illustrated test formats. Neither has a selection badge and Next is pale. Cancel exits to the underlying daily list.

<a id="s104"></a>**[104](https://mobbin.com/screens/6a9e01cc-d040-4d0e-91db-b6fe6922a290)** · [PNG](../references/mobbin/screens/104.png) · [Flow 12](#f12)

Selecting the strip illustration attaches a teal check and fades the alternative. Next becomes coral, making the transition contingent on a choice while leaving the unselected option recognizable.

<a id="s105"></a>**[105](https://mobbin.com/screens/5d50c02b-c131-4364-8579-5e116ee28334)** · [PNG](../references/mobbin/screens/105.png) · [Flow 12](#f12)

A diagram labels two lines and presents a horizontal color scale. The result area is blank, Done is inactive and a tutorial link is available beneath the scale. This is a UI observation, without instructions for interpreting a physical test.

<a id="s106"></a>**[106](https://mobbin.com/screens/f83a7bb9-0885-4ff6-a049-b3fad8e40718)** · [PNG](../references/mobbin/screens/106.png) · [Flow 12](#f12)

After a color adjustment the result panel displays a qualified label and information icon. Done becomes available. The control state and saved record can be tested using synthetic values without endorsing the label’s accuracy.

<a id="s107"></a>**[107](https://mobbin.com/screens/c96a31a6-319f-45b1-b4f7-7f70b82e16ca)** · [PNG](../references/mobbin/screens/107.png) · [Flow 12](#f12)

A compact history sheet lists one test with a thumbnail, timestamp, cycle-day context and delete control. An additional test action is anchored below the list. The day visible behind the sheet differs from the preceding example.

<a id="s108"></a>**[108](https://mobbin.com/screens/7d02e48e-1848-4046-bdf7-0c52bf9c230b)** · [PNG](../references/mobbin/screens/108.png) · [Flow 12](#f12)

Returning to the daily sheet adds a count row within the test category. The shortcuts to start another record or open the tutorial remain available above it.

<a id="s109"></a>**[109](https://mobbin.com/screens/7d45bc16-6ee6-42ac-86c4-ba1b4d6eb9e0)** · [PNG](../references/mobbin/screens/109.png) · [Flow 13](#f13)

The editor is positioned at two medication groups. A chosen chip has a check, while separate setup rows can open reminders. A water counter begins beneath them. A selected log item alone does not establish a recurring reminder.

<a id="s110"></a>**[110](https://mobbin.com/screens/eb351305-1984-4477-91ff-b133cb864e0a)** · [PNG](../references/mobbin/screens/110.png) · [Flow 13](#f13)

The reminder editor opens with the keyboard focused on its name. It includes a daily count, a time row, editable notification text and an optional end-date switch. Done is separate from the keyboard return key.

<a id="s111"></a>**[111](https://mobbin.com/screens/9881f0f5-c9eb-47f1-bfaf-87733e34ec2c)** · [PNG](../references/mobbin/screens/111.png) · [Flow 13](#f13)

With a name present and the keyboard dismissed, the form reveals an icon chooser below the scheduling fields. The first blue circular symbol is selected. Short instructions about finding the item in the calendar follow.

<a id="s112"></a>**[112](https://mobbin.com/screens/d3619aa2-569b-44cb-af68-f4563b9aeea7)** · [PNG](../references/mobbin/screens/112.png) · [Flow 13](#f13)

Scrolling down keeps the reminder title and Done action visible. The icon row, a two-step visual explanation and a miniature phone preview now occupy most of the page.

<a id="s113"></a>**[113](https://mobbin.com/screens/712389eb-f3bf-41f6-973d-e952d3ac1e0e)** · [PNG](../references/mobbin/screens/113.png) · [Flow 13](#f13)

A different icon carries the selected check. The explanatory miniature mirrors the change, showing that the calendar representation can be configured separately from the timing and wording.

<a id="s114"></a>**[114](https://mobbin.com/screens/ebcc42f3-efa4-4020-8015-dcadeef823af)** · [PNG](../references/mobbin/screens/114.png) · [Flow 13](#f13)

Back in the log, the newly named reminder appears as a blue chip with a time under the additional-medication group. Add remains beside it, and the previous selection in the other group is unchanged.

<a id="s115"></a>**[115](https://mobbin.com/screens/018e804c-9e1c-494e-857f-0cf8620f7c0a)** · [PNG](../references/mobbin/screens/115.png) · [Flow 14](#f14) · [Flow 15](#f15) · [Flow 16](#f16)

The water, weight and temperature cards provide distinct routes from the same date. Water opens preferences. The two measurements each open a chart without requiring another edit.

<a id="s116"></a>**[116](https://mobbin.com/screens/240cc017-092f-4e16-9bdd-db841d74f909)** · [PNG](../references/mobbin/screens/116.png) · [Flow 14](#f14)

Water Intake Settings displays separate target and container-volume rows with teal values. A reminder row reports that the schedule is off. The close button and Save control delimit the outer edit session.

<a id="s117"></a>**[117](https://mobbin.com/screens/0df4f93d-1060-42ae-9f4c-ff4ada9d00a8)** · [PNG](../references/mobbin/screens/117.png) · [Flow 14](#f14)

Opening the reminder exposes a single disabled switch state on an otherwise empty page. A back arrow returns to the water preferences without requiring the person to configure a time.

<a id="s118"></a>**[118](https://mobbin.com/screens/e4037734-de89-4516-8d77-1cfb9cb43ed2)** · [PNG](../references/mobbin/screens/118.png) · [Flow 14](#f14)

Turning the switch on reveals start and end times, an interval and a text preview. Teal values mark editable quantities. A short note describes the window in which reminders would be shown.

<a id="s119"></a>**[119](https://mobbin.com/screens/7b2871a3-4e7c-43aa-b531-49db597e9f9a)** · [PNG](../references/mobbin/screens/119.png) · [Flow 14](#f14)

Tapping the end-time row inserts a wheel between the selected row and the interval. The selected hour, minute and meridiem remain aligned, and the start time stays visible for comparison.

<a id="s120"></a>**[120](https://mobbin.com/screens/33c1c786-7706-468c-ba61-fd31bce58fc9)** · [PNG](../references/mobbin/screens/120.png) · [Flow 14](#f14)

Dismissing the wheel returns to the compact schedule with an updated end time. The enabled switch, interval and message preview retain their previous positions and selections.

<a id="s121"></a>**[121](https://mobbin.com/screens/86d58197-2fc0-476c-9875-65d9b3f2963b)** · [PNG](../references/mobbin/screens/121.png) · [Flow 14](#f14)

The outer Water Intake Settings page reports the reminder as On and displays the selected time window below it. Save remains at upper right, so the summary and final confirmation can be tested independently.

<a id="s122"></a>**[122](https://mobbin.com/screens/600c8d4d-21a1-45d9-a987-e886b0e028e5)** · [PNG](../references/mobbin/screens/122.png) · [Flow 15](#f15)

The weight chart opens across a range spanning two months. A short blue series sits near the right edge and a horizontal target line crosses the grid. The sparse span leaves earlier dates visibly unfilled.

<a id="s123"></a>**[123](https://mobbin.com/screens/0fd74099-e552-42ef-a439-b5bf63a1cb3d)** · [PNG](../references/mobbin/screens/123.png) · [Flow 16](#f16)

The temperature chart has its own title and cycle navigator. A short blue line connects recorded points, while small colored markings run along the horizontal axis. The graph alone provides no interpretation of those values.

### Check-in, daily stories and history

<a id="s124"></a>**[124](https://mobbin.com/screens/cf54c99e-5d7e-4fb8-8bcb-318704045188)** · [PNG](../references/mobbin/screens/124.png) · [Flow 17](#f17)

A full-screen blue check-in card floats over a pink card. The battery illustrates a short question and two white answer pills sit beneath it. The motion samples show a brief tilt and return before the next prompt.

<a id="s125"></a>**[125](https://mobbin.com/screens/14f22fff-1425-42a8-820b-855651c83a0c)** · [PNG](../references/mobbin/screens/125.png) · [Flow 17](#f17)

The pink card has moved to the front. The illustration and prompt change to a symptom topic while the lower No and Yes actions remain in place. The small close icon still offers an early exit.

<a id="s126"></a>**[126](https://mobbin.com/screens/a1592b93-23d5-4a5f-baf2-3066dea8775d)** · [PNG](../references/mobbin/screens/126.png) · [Flow 17](#f17)

The completion scene shows a character, flag and mountaintop under a violet sky. White confirmation text and a full-width Close button settle near the bottom. The timed evidence identifies when the final control becomes visible.

<a id="s127"></a>**[127](https://mobbin.com/screens/11b2a2a1-1d1b-460c-b46e-8023c1f17ad7)** · [PNG](../references/mobbin/screens/127.png) · [Flow 18](#f18) · [Flow 19](#f19)

Daily Insights opens a portrait story with a pink title card, reviewer attribution, topic tag and segmented progress along the top. A three-dot menu and close icon sit above the content. A lower hint invites upward navigation.

<a id="s128"></a>**[128](https://mobbin.com/screens/5546de01-8e3b-4e9b-849e-18c14c0c7f51)** · [PNG](../references/mobbin/screens/128.png) · [Flow 18](#f18) · [Flow 19](#f19)

A later story card replaces the large title with a brief statement and an illustration. The top progress segments advance. The lower upward-navigation hint remains visible and the story retains its original color family.

<a id="s129"></a>**[129](https://mobbin.com/screens/3997dde7-f518-4564-9543-4c5294a016b1)** · [PNG](../references/mobbin/screens/129.png) · [Flow 19](#f19)

Opening the story menu dims the current illustration and brings up a short white management sheet. A single bookmark action sits beneath its title. Dismissing the menu returns to the story sequence.

<a id="s130"></a>**[130](https://mobbin.com/screens/f3f5291a-dfbd-41f7-a257-89aa6488c9e9)** · [PNG](../references/mobbin/screens/130.png) · [Flow 20](#f20)

Cycle History offers a scope switch between all records and the last three cycles. A small legend explains three colors. A year heading groups rows by span, duration and a sequence of daily dots.

<a id="s131"></a>**[131](https://mobbin.com/screens/3ef54ae8-e4bf-49a1-b733-dd3037f75383)** · [PNG](../references/mobbin/screens/131.png) · [Flow 21](#f21)

A violet daily sleep report uses a large circular score above two duration summaries and a device-source line. A lower information button is distinct from the upper close control and segmented story progress.

<a id="s132"></a>**[132](https://mobbin.com/screens/7ce38801-2ebe-4f8e-91ec-c0961f450050)** · [PNG](../references/mobbin/screens/132.png) · [Flow 21](#f21)

The next report page replaces the score with an illustrated educational card. Its short heading and text occupy the middle of the scene. Navigation and progress remain in the same positions.

### Calendar editing and category management

<a id="s133"></a>**[133](https://mobbin.com/screens/9f9b97e0-93b2-4e94-be83-23c759b9c8a7)** · [PNG](../references/mobbin/screens/133.png) · [Flow 22](#f22) · [Flow 31](#f31) · [Flow 42](#f42)

Another Today reference uses a teal gradient, period countdown, centered Log Period pill and a calendar icon at upper right. This screen is a shared starting point for calendar, community and message routes.

<a id="s134"></a>**[134](https://mobbin.com/screens/9892668b-4961-4e87-b4c9-d94baeb4aee2)** · [PNG](../references/mobbin/screens/134.png) · [Flow 22](#f22) · [Flow 23](#f23)

The month calendar presents a Month or Year switch above a color-coded grid. A selected day opens a lower panel with the cycle-day summary, activity chips, a teal add control and daily insight cards.

<a id="s135"></a>**[135](https://mobbin.com/screens/b8085d58-d1a1-403f-8804-84ff7c044315)** · [PNG](../references/mobbin/screens/135.png) · [Flow 22](#f22)

Edit Period Dates converts the grid into a checklist of daily circles. A continuous run of selected days is pink with white ticks. Cancel and Save remain fixed at the bottom as nearby months scroll past.

<a id="s136"></a>**[136](https://mobbin.com/screens/4872ed24-6865-462e-9b9f-df4363496162)** · [PNG](../references/mobbin/screens/136.png) · [Flow 22](#f22)

Moving into an earlier month reveals a short checked range and a separate checked date after a gap. The next month’s selected days remain visible, allowing the person to compare consecutive records before changing one.

<a id="s137"></a>**[137](https://mobbin.com/screens/f3e2bc5d-1d29-45d1-b6a1-498e44196618)** · [PNG](../references/mobbin/screens/137.png) · [Flow 22](#f22)

The isolated check has been removed while the earlier contiguous range is intact. A Today shortcut is visible in the upper right. The revised selection is still a draft until Save is used.

<a id="s138"></a>**[138](https://mobbin.com/screens/c6a25c29-3cdd-4a0d-8e24-ea9d1be0c6fa)** · [PNG](../references/mobbin/screens/138.png) · [Flow 22](#f22)

Save returns to month mode and displays a teal progress banner over the calendar. The previous isolated mark is still visible at this early moment, so an immediate screenshot could misrepresent the final state.

<a id="s139"></a>**[139](https://mobbin.com/screens/73b8db6f-1226-49d5-9a95-92379a0a4e41)** · [PNG](../references/mobbin/screens/139.png) · [Flow 22](#f22)

The progress line is almost complete. The isolated day has changed from a filled period mark to an ordinary teal date. Other selected ranges stay stable during the refresh.

<a id="s140"></a>**[140](https://mobbin.com/screens/489f80c4-ff88-45c5-a33e-a55ac4274051)** · [PNG](../references/mobbin/screens/140.png) · [Flow 22](#f22)

A white check and completion message replace the moving progress line. The revised calendar remains visible below. Reopening edit mode is the independent check that the intended record persisted.

<a id="s141"></a>**[141](https://mobbin.com/screens/bd4bd393-e1ff-409f-8f1d-127e0b84e293)** · [PNG](../references/mobbin/screens/141.png) · [Flow 23](#f23)

Year mode compresses twelve months into a three-column overview with small coral and teal marks. The next year begins below the first grid. The Month switch and close icon remain available at the top.

<a id="s142"></a>**[142](https://mobbin.com/screens/bb8fe7ef-35a5-4235-8313-f266beea2659)** · [PNG](../references/mobbin/screens/142.png) · [Flow 24](#f24)

Selecting a past day reopens a lower panel with the day’s index, several logged symbols and a teal add button. The daily cards below now refer to that selected date, separate from the current-day marker.

<a id="s143"></a>**[143](https://mobbin.com/screens/5bb9fce5-a242-48b9-a82f-6f59b0611c30)** · [PNG](../references/mobbin/screens/143.png) · [Flow 24](#f24)

The daily sheet opens on that date with Menstrual Flow first. A marked intensity chip and a lower category are visible. Edit alongside Categories opens layout management while the date remains the parent context.

<a id="s144"></a>**[144](https://mobbin.com/screens/1f6a064d-6413-446b-a37a-14eeb8ee117e)** · [PNG](../references/mobbin/screens/144.png) · [Flow 24](#f24)

Edit Categories displays an enabled Suggested Categories switch and a plain list of group names. Supporting text distinguishes automatic personalization from manual arrangement. No removal icons or grips are present in this state.

<a id="s145"></a>**[145](https://mobbin.com/screens/c508d7e6-93bd-4b32-879e-ec307ca6b56d)** · [PNG](../references/mobbin/screens/145.png) · [Flow 24](#f24)

Turning suggestions off reveals red minus buttons and right-edge reorder grips on each editable row. The list retains its order until a separate edit occurs.

<a id="s146"></a>**[146](https://mobbin.com/screens/bb52036d-a5d3-46fe-9648-a9c501c7036a)** · [PNG](../references/mobbin/screens/146.png) · [Flow 24](#f24)

One row lifts with a soft shadow while the Mood group moves above it. The remaining rows preserve their icons and spacing to indicate the insertion point.

<a id="s147"></a>**[147](https://mobbin.com/screens/99f5e724-b5b1-4336-adb5-1b253f91018d)** · [PNG](../references/mobbin/screens/147.png) · [Flow 24](#f24)

Releasing the row settles Mood into first position among the editable categories. The red removal controls and grips remain visible for subsequent adjustments.

<a id="s148"></a>**[148](https://mobbin.com/screens/fe06b593-1c92-4cc5-a45d-8661c4540cfe)** · [PNG](../references/mobbin/screens/148.png) · [Flow 24](#f24)

A swipe exposes a red Delete button beside a test-related category. The shifted row identifies the scope of the proposed removal. The remainder of the category list stays in edit mode.

<a id="s149"></a>**[149](https://mobbin.com/screens/68ccfcb1-9365-4daa-84bf-3059194aacd0)** · [PNG](../references/mobbin/screens/149.png) · [Flow 24](#f24)

The selected category is absent and the rows below it move up. Another test-related category remains present, showing that the change was confined to a single group.

<a id="s150"></a>**[150](https://mobbin.com/screens/77dd11a7-932c-4589-a0f2-8cc4ccd6999f)** · [PNG](../references/mobbin/screens/150.png) · [Flow 24](#f24)

Back in the daily editor, Menstrual Flow retains the leading position. Mood now follows it, preserving the distinction between the pinned group and the manually ordered list of other categories.

<a id="s151"></a>**[151](https://mobbin.com/screens/c643f882-7f13-40e4-a757-733904cd5542)** · [PNG](../references/mobbin/screens/151.png) · [Flow 24](#f24)

Scrolling down reveals the next intimacy and symptom groups with their existing outlined selections. The captured day label and cycle index deserve separate verification across edits because these frames can come from different example states.

### Insights, topics and learning

<a id="s152"></a>**[152](https://mobbin.com/screens/a47276c6-1ffc-45f0-b684-56cab2b15939)** · [PNG](../references/mobbin/screens/152.png) · [Flow 25](#f25)

The Insights tab opens with profile, search, bookmark and notification controls above illustrated topic shortcuts. Section headings separate small horizontal card rails by theme. The bottom bar keeps Insights visually selected.

<a id="s153"></a>**[153](https://mobbin.com/screens/c3446c0d-c0e6-4c51-9f3e-7326ea5f54be)** · [PNG](../references/mobbin/screens/153.png) · [Flow 25](#f25)

Scrolling reveals a row of illustrated frequently asked questions, followed by audio cards carrying a small format badge. The pinned search, bookmark and notification controls remain accessible as content changes.

<a id="s154"></a>**[154](https://mobbin.com/screens/1e822a00-46ce-4c7a-966a-67806ff7688e)** · [PNG](../references/mobbin/screens/154.png) · [Flow 25](#f25) · [Flow 28](#f28)

A recommendation row and expert-guide section use different illustration styles but the same card proportions. A partially visible neighboring card invites horizontal movement independently of vertical feed scrolling.

<a id="s155"></a>**[155](https://mobbin.com/screens/a47ad0fd-b017-47f3-ac52-103f1ddc077c)** · [PNG](../references/mobbin/screens/155.png) · [Flow 26](#f26) · [Flow 27](#f27) · [Flow 29](#f29) · [Flow 30](#f30)

A date-specific topic heading occupies the top of another Insights example. Three icon shortcuts precede illustrated rails. This common starting state leads to a topic, a course, bookmarks or notifications.

<a id="s156"></a>**[156](https://mobbin.com/screens/7b759a2f-0541-464e-8c44-7fa6ebbf57b1)** · [PNG](../references/mobbin/screens/156.png) · [Flow 26](#f26)

Opening a topic first displays pale line and card placeholders on white. The close button is already available, so a loading state has a visible exit before the material arrives.

<a id="s157"></a>**[157](https://mobbin.com/screens/5d20f16b-a014-40ae-af93-9f71616a73ed)** · [PNG](../references/mobbin/screens/157.png) · [Flow 26](#f26)

The loaded topic uses a teal header image with a title, short introduction and search field. Horizontally arranged subtopics lead into a white group of collapsed questions and a lower video row.

<a id="s158"></a>**[158](https://mobbin.com/screens/6ce35e0d-f3c4-49b3-8820-1e060b0f619b)** · [PNG](../references/mobbin/screens/158.png) · [Flow 26](#f26)

The subtopic strip has shifted to later items and one question has expanded. A reviewer line and paragraph appear beneath its label while the header and search field remain visible.

<a id="s159"></a>**[159](https://mobbin.com/screens/d85ff12c-19f5-4638-b197-f0df8e53c506)** · [PNG](../references/mobbin/screens/159.png) · [Flow 26](#f26)

Scrolling within the topic brings the expanded answer further into view. The header collapses to a compact navigation title. Additional questions remain closed below it, each with its own disclosure indicator.

<a id="s160"></a>**[160](https://mobbin.com/screens/d90f3779-533f-48aa-9b09-718e9ddd3734)** · [PNG](../references/mobbin/screens/160.png) · [Flow 26](#f26)

The lower portion of the topic switches from questions to video and illustrated learning rails. Thumbnail durations distinguish short clips from cards. A new section begins before the lower edge.

<a id="s161"></a>**[161](https://mobbin.com/screens/5340be38-a188-488e-8a41-16b72db96e82)** · [PNG](../references/mobbin/screens/161.png) · [Flow 26](#f26)

The topic ends with illustrated three-up rows for several content themes and a community discussion preview. The compact heading and close action remain visible, offering a route back without opening a public conversation.

<a id="s162"></a>**[162](https://mobbin.com/screens/3fba06c7-b554-46cd-9487-ae5e74721a32)** · [PNG](../references/mobbin/screens/162.png) · [Flow 27](#f27)

On the Insights feed, a course tile is now centered in the reproductive-health rail. A small video-course badge and photographic cover distinguish the multi-part item from neighboring static cards.

<a id="s163"></a>**[163](https://mobbin.com/screens/96c257a8-b1ea-47d4-b53a-f7f6cd7712e9)** · [PNG](../references/mobbin/screens/163.png) · [Flow 27](#f27)

Course detail opens with a wide pale teal image, a large title and a reviewer block. A brief introduction precedes thumbnail rows for the welcome clip, preliminary reading and first lesson.

<a id="s164"></a>**[164](https://mobbin.com/screens/886a1e54-5883-4144-b966-d9053c3ef5b1)** · [PNG](../references/mobbin/screens/164.png) · [Flow 27](#f27)

After scrolling, the header collapses to the course name with a bookmark button. The vertical syllabus now exposes several numbered episodes. Each row combines an image, duration where applicable, a title and an excerpt.

<a id="s165"></a>**[165](https://mobbin.com/screens/05133c38-ba26-46a4-a435-8515793a6417)** · [PNG](../references/mobbin/screens/165.png) · [Flow 27](#f27)

Opening a video replaces the syllabus with a black player and small central spinner. A sound control remains at the upper edge. No duration or playback progress is yet visible.

<a id="s166"></a>**[166](https://mobbin.com/screens/08d2f633-0674-43ca-b535-78d1e8dd05ea)** · [PNG](../references/mobbin/screens/166.png) · [Flow 27](#f27)

Playback begins in a portrait frame with black bands above and below. Short subtitles overlap the lower picture, and the compact audio control remains visible in the corner.

<a id="s167"></a>**[167](https://mobbin.com/screens/6aa49e82-63e4-42b6-b2fa-b9ea9ef4e7dc)** · [PNG](../references/mobbin/screens/167.png) · [Flow 27](#f27)

A tap reveals a centered pause control, close and audio controls, a time scrubber and additional viewing controls. The captions sit above this overlay and remain readable while the transport is visible.

<a id="s168"></a>**[168](https://mobbin.com/screens/40261f06-6636-4bc8-ad38-087c2ef87d13)** · [PNG](../references/mobbin/screens/168.png) · [Flow 27](#f27)

Closing the player restores the scrolled syllabus. A short progress line under the opening thumbnail distinguishes a previously started item from subsequent episodes. Resume behavior requires an additional playback check.

<a id="s169"></a>**[169](https://mobbin.com/screens/3faaf278-5941-4c5c-91f4-50d7938d256b)** · [PNG](../references/mobbin/screens/169.png) · [Flow 28](#f28)

A linked educational topic opens with a pale violet illustration, large title and reviewer information. A paragraph leads into rows of related articles. A bookmark control remains available near the top.

<a id="s170"></a>**[170](https://mobbin.com/screens/a234f8d7-f888-45ec-a549-f7957b7e4102)** · [PNG](../references/mobbin/screens/170.png) · [Flow 28](#f28)

Selecting an article presents a compact Insights header, title and reviewer block over a single-column text page. A wide thumbnail introduces the body. The page is documented as a reading layout without repeating medical claims.

<a id="s171"></a>**[171](https://mobbin.com/screens/e0c04ff6-6dfe-4e54-b70d-478a9aedb89e)** · [PNG](../references/mobbin/screens/171.png) · [Flow 29](#f29)

Bookmarks groups saved material by type. One tall story card and one illustrated topic card occupy separate sections on a white surface. A single close control returns to browsing.

<a id="s172"></a>**[172](https://mobbin.com/screens/3e5a3475-84f6-44d9-93a6-3c2851191f11)** · [PNG](../references/mobbin/screens/172.png) · [Flow 30](#f30)

Notifications opens with a back arrow and settings gear. A New section contains one pale coral announcement, a small icon and a text route to community rules. The rest of the screen leaves room for later items.

<a id="s173"></a>**[173](https://mobbin.com/screens/4f192fa8-a2c0-48e3-98c0-ece1a697f54d)** · [PNG](../references/mobbin/screens/173.png) · [Flow 30](#f30)

Opening the announcement reveals a warm illustrated header and a long rules document. The introduction begins beneath a date marker, followed by bold section headings. Back stays accessible throughout.

<a id="s174"></a>**[174](https://mobbin.com/screens/0f6b3816-70c5-4dff-8609-0ba14e8c1e24)** · [PNG](../references/mobbin/screens/174.png) · [Flow 30](#f30)

The lower part of the rules page contains appeal information and links to more resources. The navigation title remains compact while the reader moves through the dense text.

### Community feed and posting

<a id="s175"></a>**[175](https://mobbin.com/screens/74efe3db-2c2d-4022-bee8-f2180daa41a5)** · [PNG](../references/mobbin/screens/175.png) · [Flow 31](#f31) · [Flow 36](#f36) · [Flow 38](#f38) · [Flow 39](#f39)

Secret Chats opens with a search field, notification badge and category filters. A contextual invitation precedes an illustrated featured post. Counts, bookmark and an excerpt establish the social feed’s interaction pattern.

<a id="s176"></a>**[176](https://mobbin.com/screens/81426eab-4a29-4edf-8929-6e590fa9ce7b)** · [PNG](../references/mobbin/screens/176.png) · [Flow 31](#f31)

Scrolling exposes more of a reply preview, a link to all comments, and an Interests carousel. The filter row remains above this content, leaving a short route back to the saved and followed views.

<a id="s177"></a>**[177](https://mobbin.com/screens/06c42694-7011-4914-a3a8-6cff5ab077d1)** · [PNG](../references/mobbin/screens/177.png) · [Flow 31](#f31)

The interests shelf is now central. Each square image carries a short topic name and the heading offers See All. A second discussion card begins immediately beneath the horizontal row.

<a id="s178"></a>**[178](https://mobbin.com/screens/875619cf-c922-4c6b-a21b-dca70cfd9a8b)** · [PNG](../references/mobbin/screens/178.png) · [Flow 31](#f31)

A restricted-topic post fills the central part of the feed. Its cover displays a content boundary. The interaction row and a short reply preview occupy separate areas below it. The atlas omits the responses themselves.

<a id="s179"></a>**[179](https://mobbin.com/screens/7b288058-c699-4a31-b5bf-f3464d93f2bc)** · [PNG](../references/mobbin/screens/179.png) · [Flow 31](#f31) · [Flow 34](#f34)

A poll card includes a topic avatar, Follow control, large question and five unselected answer rows. Counts and a bookmark occupy the lower edge. This capture precedes both following the topic and choosing an answer.

<a id="s180"></a>**[180](https://mobbin.com/screens/0aa571df-7d67-4562-aedd-930e14c5b274)** · [PNG](../references/mobbin/screens/180.png) · [Flow 32](#f32)

Another feed state adds My Posts to the filter strip and a floating New Post action near the lower edge. The composer opens from this entry while the current feed remains its return destination.

<a id="s181"></a>**[181](https://mobbin.com/screens/395b51f7-7903-4b29-b07f-b582497fd5a7)** · [PNG](../references/mobbin/screens/181.png) · [Flow 32](#f32) · [Flow 33](#f33)

The new-post sheet contains a small community avatar, blank text area and focused keyboard. Image and poll controls sit directly above the keyboard. The Post pill is inactive while the draft is empty.

<a id="s182"></a>**[182](https://mobbin.com/screens/fec0887e-9794-4730-ba64-755195109691)** · [PNG](../references/mobbin/screens/182.png) · [Flow 32](#f32)

A short draft activates Post. The keyboard remains visible and the two attachment controls stay available. Rehearsal should use original synthetic text in a local fixture.

<a id="s183"></a>**[183](https://mobbin.com/screens/3b841eab-b84a-43a6-8ffd-6f702d49cc86)** · [PNG](../references/mobbin/screens/183.png) · [Flow 32](#f32) · [Flow 33](#f33)

A poll is now attached beneath the draft. A question field, two filled answer rows, an Add Option action and an independent removal icon show how the poll fits within the post.

<a id="s184"></a>**[184](https://mobbin.com/screens/5892d142-2f6a-4573-aa4c-0ea8b3844eb9)** · [PNG](../references/mobbin/screens/184.png) · [Flow 32](#f32)

The category chooser replaces the draft editor with a long list of broad gray rows. No category is highlighted and Done appears muted. Back returns to the editing context.

<a id="s185"></a>**[185](https://mobbin.com/screens/5f230461-8a35-4682-ab5e-3582af2ca87c)** · [PNG](../references/mobbin/screens/185.png) · [Flow 32](#f32)

Selecting one category turns the entire row coral and activates Done. Other potential destinations remain visible, making the selected audience easier to verify before the next step.

<a id="s186"></a>**[186](https://mobbin.com/screens/4a088b5c-bd16-4a58-a052-a4a78a7a9c02)** · [PNG](../references/mobbin/screens/186.png) · [Flow 32](#f32)

The resulting post detail shows the submitted text, a poll with empty totals, a category badge and a comment composer. Top and Newest order controls appear even before any replies. This is a reference result, with no live post submitted here.

<a id="s187"></a>**[187](https://mobbin.com/screens/849f5fa8-f45f-4d43-87fa-2ca10fd60e10)** · [PNG](../references/mobbin/screens/187.png) · [Flow 33](#f33)

Adding a poll can also open an empty poll editor within the existing draft. The keyboard focuses the question and the unfinished attachment temporarily disables posting. Completing it returns to the filled state in 183.

### Following, discussion and interests

<a id="s188"></a>**[188](https://mobbin.com/screens/6b139e16-ab6e-41dd-92ec-553e47361df8)** · [PNG](../references/mobbin/screens/188.png) · [Flow 34](#f34)

The poll topic now carries a Following label. Its answer circles are still empty. This distinction matters because subscribing to a topic and casting a vote are independent actions.

<a id="s189"></a>**[189](https://mobbin.com/screens/53819c50-11d9-4b0e-8e32-2b7b69d06556)** · [PNG](../references/mobbin/screens/189.png) · [Flow 34](#f34) · [Flow 35](#f35)

One answer has been selected. A coral bar and percentages replace the empty radio state, allowing the distribution to be compared across rows. The Following label remains present.

<a id="s190"></a>**[190](https://mobbin.com/screens/7a55c7a7-3cbd-4ef8-96c7-d909316fe42c)** · [PNG](../references/mobbin/screens/190.png) · [Flow 35](#f35)

Opening the conversation initially shows gray skeletons for the post and reply list. Back and the notification icon are available above the loading surface. No real reply text should be visible in this transient state.

<a id="s191"></a>**[191](https://mobbin.com/screens/ba0942e5-550b-44e9-8527-78bacba12eca)** · [PNG](../references/mobbin/screens/191.png) · [Flow 35](#f35)

The poll loads above a focused comment composer. The keyboard fills the lower portion and a small coral send arrow sits at the edge of the text field.

<a id="s192"></a>**[192](https://mobbin.com/screens/a24c0628-f511-493a-b2d0-0e2d83f533a8)** · [PNG](../references/mobbin/screens/192.png) · [Flow 35](#f35)

A multiline draft increases the height of the composer and pushes part of the post upward. The poll remains visible at the top. Its result should stay independent of edits in the new comment.

<a id="s193"></a>**[193](https://mobbin.com/screens/73a5d70c-77c6-497c-a29d-04d6f06d5370)** · [PNG](../references/mobbin/screens/193.png) · [Flow 35](#f35)

After submission, the keyboard is absent and a reply appears under the sort controls. A My filter is now present. The composer returns to its compact placeholder state.

<a id="s194"></a>**[194](https://mobbin.com/screens/cb1c89d8-10ea-447d-9e01-f506af5533dc)** · [PNG](../references/mobbin/screens/194.png) · [Flow 35](#f35)

Scrolling brings the newly visible reply and its response actions into focus. A nested reply field appears beneath it, distinct from the bottom field for commenting on the overall post.

<a id="s195"></a>**[195](https://mobbin.com/screens/6f14e2ca-ec00-40e6-8acf-9b40cdfd9df3)** · [PNG](../references/mobbin/screens/195.png) · [Flow 36](#f36)

The featured topic’s overflow opens an action sheet over the feed. It offers hiding the current topic or managing broader interests, plus a separated Cancel action.

<a id="s196"></a>**[196](https://mobbin.com/screens/46f55e63-e579-4537-9226-b7a09bf39449)** · [PNG](../references/mobbin/screens/196.png) · [Flow 36](#f36)

Interests opens with filter chips and themed groups. Each topic has a circular illustration and separate follow and block controls. A filled coral heart identifies an existing followed topic.

<a id="s197"></a>**[197](https://mobbin.com/screens/97cb0b96-17e6-4645-a601-2daed5195397)** · [PNG](../references/mobbin/screens/197.png) · [Flow 36](#f36)

Scrolling the All view reveals additional well-being and health groups. The upper filters remain visible while row icons and independent preference controls repeat down the page.

<a id="s198"></a>**[198](https://mobbin.com/screens/ee45c3c8-8152-46a0-9edd-ab045d5e21aa)** · [PNG](../references/mobbin/screens/198.png) · [Flow 36](#f36)

Farther down, parenthood, medical-topic and general community groups appear. A followed item in the premium section remains marked, illustrating that choices in other sections survive the scroll.

<a id="s199"></a>**[199](https://mobbin.com/screens/0ca2fd26-551b-4869-b2ef-4378ca0baf12)** · [PNG](../references/mobbin/screens/199.png) · [Flow 36](#f36)

Tapping a block control opens a named confirmation over the dimmed list. Its explanation identifies the effect on the feed and offers cancellation or confirmation. No personal health status follows from a topic choice.

<a id="s200"></a>**[200](https://mobbin.com/screens/e9d8bfdd-5b25-4106-8511-0d1f1dc49a44)** · [PNG](../references/mobbin/screens/200.png) · [Flow 36](#f36)

The confirmation disappears. A coral prohibition symbol now marks the selected topic while surrounding hearts remain unchanged, showing that blocking is distinct from following.

<a id="s201"></a>**[201](https://mobbin.com/screens/f983b7eb-82f1-4aa4-b1f0-24a35f1c6a6f)** · [PNG](../references/mobbin/screens/201.png) · [Flow 36](#f36)

Selecting a category chip in Interests narrows the list to a single group. The chip turns coral and the existing followed heart remains visible on its matching row.

<a id="s202"></a>**[202](https://mobbin.com/screens/e84779f6-abb1-46f6-aea3-c97fb5cc1f01)** · [PNG](../references/mobbin/screens/202.png) · [Flow 36](#f36)

Selecting My switches to a short cross-category list of followed items. Their filled hearts and section headings preserve the origin of each preference without requiring the entire catalog.

### Hiding, reporting, finding and saving

<a id="s203"></a>**[203](https://mobbin.com/screens/2b6f860b-41a3-4741-bac6-8614116d53d6)** · [PNG](../references/mobbin/screens/203.png) · [Flow 37](#f37)

A post’s overflow offers Hide This Topic above the broader management action. Cancel is isolated in its own row, and the dimmed post remains identifiable behind the sheet.

<a id="s204"></a>**[204](https://mobbin.com/screens/1ae0efc7-7cb6-464e-aa61-f832a511a35d)** · [PNG](../references/mobbin/screens/204.png) · [Flow 37](#f37)

The original card is replaced by a muted acknowledgment explaining that the discussion has been hidden. Undo occupies a wide button above the next post. This immediate reversal belongs to the feed itself.

<a id="s205"></a>**[205](https://mobbin.com/screens/28c866c8-71dd-4e49-860f-9dd5957c8c03)** · [PNG](../references/mobbin/screens/205.png) · [Flow 38](#f38)

A featured discussion opens in an archived state with a large cover, reaction controls and a pinned introductory panel. Sorting includes an expert filter. The footer identifies the thread as read-only.

<a id="s206"></a>**[206](https://mobbin.com/screens/f8e42994-64b6-4825-9c58-bb8815ab42ad)** · [PNG](../references/mobbin/screens/206.png) · [Flow 38](#f38)

The reply list has scrolled to a long comment with a trailing overflow control. A reply attributed to a community role follows. The read-only footer remains visible while moderation options can still be reached.

<a id="s207"></a>**[207](https://mobbin.com/screens/d04468d3-f148-4bd5-a516-71993ce1fba4)** · [PNG](../references/mobbin/screens/207.png) · [Flow 38](#f38)

The comment menu offers three separate actions concerning the comment, its author or blocking. It sits above a dimmed thread and a distinct cancellation button. Each branch has a different scope.

<a id="s208"></a>**[208](https://mobbin.com/screens/5f0e4772-7c53-48c0-ae50-b51d6421f031)** · [PNG](../references/mobbin/screens/208.png) · [Flow 38](#f38)

A confirmation sheet shows a large check, thanks and a statement that the report will be reviewed. OK dismisses the receipt. The visual confirmation provides no evidence about a later moderation decision.

<a id="s209"></a>**[209](https://mobbin.com/screens/19aa9346-79ec-4cc2-a163-0851da79a3c8)** · [PNG](../references/mobbin/screens/209.png) · [Flow 39](#f39)

Focusing community search opens a keyboard and a short list of popular terms. The top field is empty and Cancel remains visible. The results area is private to the search flow.

<a id="s210"></a>**[210](https://mobbin.com/screens/1f48ac70-7d04-4d68-a215-166ec0168c7b)** · [PNG](../references/mobbin/screens/210.png) · [Flow 39](#f39)

The partial query narrows the suggestions to one matching completion. A small clear icon appears in the field and the keyboard’s Search action becomes available.

<a id="s211"></a>**[211](https://mobbin.com/screens/a62ab021-19b9-4992-bac8-cc7eec916408)** · [PNG](../references/mobbin/screens/211.png) · [Flow 39](#f39) · [Flow 40](#f40)

Submitting dismisses the keyboard and organizes results into named groups. The first lists discussions with topic avatars and comment totals. A See All route and illustrated interest tiles follow below it.

<a id="s212"></a>**[212](https://mobbin.com/screens/70b24d7f-f9f2-4125-b5ec-0841ca8dc702)** · [PNG](../references/mobbin/screens/212.png) · [Flow 39](#f39)

Scrolling exposes the full interest tiles and the beginning of matching replies. The query remains pinned above them. A separate See All action applies specifically to the reply section.

<a id="s213"></a>**[213](https://mobbin.com/screens/a61374b2-b006-42e9-8d29-4c1d29c6077f)** · [PNG](../references/mobbin/screens/213.png) · [Flow 39](#f39)

The reply results use compact gray excerpts beside community avatars. Matched words are emphasized and reaction counts remain small. The external reporting set should use fabricated excerpts.

<a id="s214"></a>**[214](https://mobbin.com/screens/b746646c-185b-4a7f-bbd2-2c114867e37c)** · [PNG](../references/mobbin/screens/214.png) · [Flow 39](#f39)

The lower results continue the same reply format and end in a centered action to view all matching replies. The original query and community destination remain visible.

<a id="s215"></a>**[215](https://mobbin.com/screens/50c072b2-ba32-4c00-9526-7126723dd66b)** · [PNG](../references/mobbin/screens/215.png) · [Flow 40](#f40)

A selected discussion opens with a wide photographic banner, title, heart and empty bookmark. The response area has several sort filters and a compact comment field at the bottom.

<a id="s216"></a>**[216](https://mobbin.com/screens/bc613a11-de0b-487a-9a86-e5eb0105f0be)** · [PNG](../references/mobbin/screens/216.png) · [Flow 40](#f40) · [Flow 41](#f41)

Tapping the bookmark fills its silhouette. The post-level heart remains unfilled and the comments below retain their positions. Saving a post is distinguishable from reacting to it.

<a id="s217"></a>**[217](https://mobbin.com/screens/8edd1379-c0af-4f0f-909b-b58971c3f7c2)** · [PNG](../references/mobbin/screens/217.png) · [Flow 41](#f41)

A small heart beside an individual reply has turned coral. The filled post bookmark and unfilled post-level heart remain as before. This sequence provides a useful three-way state check.

### Messages and guided conversations

<a id="s218"></a>**[218](https://mobbin.com/screens/805ee984-337b-4ed3-8bed-bb6abcab207d)** · [PNG](../references/mobbin/screens/218.png) · [Flow 42](#f42) · [Flow 44](#f44)

Messages lists several threads with distinct colored topic icons, bold subjects, short snippets and right-aligned times. Small red dots indicate unread items. The compose icon opens the directory for a new conversation.

<a id="s219"></a>**[219](https://mobbin.com/screens/5fe6d040-6fdb-41b5-ae7b-78c85c8e1731)** · [PNG](../references/mobbin/screens/219.png) · [Flow 42](#f42)

Opening an item presents a short left-aligned assistant message beneath a centered branded header. A wide OK action near the bottom provides the next step without opening a keyboard.

<a id="s220"></a>**[220](https://mobbin.com/screens/a66f535c-0d6e-472f-90a2-daf56e71fd17)** · [PNG](../references/mobbin/screens/220.png) · [Flow 43](#f43)

Another Today example leads into a contextual health-assistant route. The selected date, countdown and daily cards are fully visible before the invitation appears.

<a id="s221"></a>**[221](https://mobbin.com/screens/68f6f935-4ff9-4063-a485-0f1487b6600f)** · [PNG](../references/mobbin/screens/221.png) · [Flow 43](#f43)

A lower panel dims Today and displays an illustrated topic, a short prompt and two suggested responses. The upper-right close allows the person to leave without answering. The underlying selected date remains recognizable.

<a id="s222"></a>**[222](https://mobbin.com/screens/21bc0d9c-02ec-4054-b532-1ac16a5ac47c)** · [PNG](../references/mobbin/screens/222.png) · [Flow 43](#f43)

A dedicated conversation opens on white with a close control, branded heading and a small animated-ellipsis placeholder. The response content has not yet arrived.

<a id="s223"></a>**[223](https://mobbin.com/screens/c8e40575-e835-4b76-b94f-5eccd2060c7c)** · [PNG](../references/mobbin/screens/223.png) · [Flow 43](#f43)

Introductory gray message bubbles now explain why a conversation was offered and invite the reader to proceed. A single coral response is available near the bottom. Its wording is part of the reference, separate from a journal record.

<a id="s224"></a>**[224](https://mobbin.com/screens/b609bf92-ce43-4ff2-8c36-3657694a7ad3)** · [PNG](../references/mobbin/screens/224.png) · [Flow 43](#f43)

A self-assessment introduction shows a reviewer, the scope of the tool, a warning and two information routes. A prominent acknowledgment follows. The material is documented as a guarded entry to an example interface.

<a id="s225"></a>**[225](https://mobbin.com/screens/ba68aee4-032b-4f71-add4-6d26f160b2ea)** · [PNG](../references/mobbin/screens/225.png) · [Flow 43](#f43)

The information route opens a blue illustrated heading and a scrollable explanation of the chat’s scope. A list follows below the introductory text. Back provides a way to read this material without starting the questionnaire.

<a id="s226"></a>**[226](https://mobbin.com/screens/0482506d-3f84-42f3-8c1c-f9ec3d6b48ea)** · [PNG](../references/mobbin/screens/226.png) · [Flow 43](#f43)

The lower portion continues a cautionary list and ends with further information and privacy links. The compact title remains at the top. The list is intentionally not transcribed into this atlas.

<a id="s227"></a>**[227](https://mobbin.com/screens/b5c73333-d632-4436-8051-4cf130fe6651)** · [PNG](../references/mobbin/screens/227.png) · [Flow 43](#f43)

Returning to the conversation shows an acknowledgment in a right-aligned coral bubble and additional gray text explaining that the user may exit. A lower OK control advances separately from accepting the preceding information.

<a id="s228"></a>**[228](https://mobbin.com/screens/4a36a2d3-e6ef-4027-9d71-0c9bac827218)** · [PNG](../references/mobbin/screens/228.png) · [Flow 43](#f43)

The next prompt uses a row of four illustrated choices with one selected radio state. A fallback option and Send appear underneath. An interface test can exercise selection and cancel using only fictional data.

<a id="s229"></a>**[229](https://mobbin.com/screens/ed0558ae-4f28-4cf8-8fac-0f34c0ac83bc)** · [PNG](../references/mobbin/screens/229.png) · [Flow 43](#f43)

A later question uses an illustration and several text rows with round selectors. One selected row is pink and Send remains prominent. The neighboring captures omit intermediate questions, so this pair cannot specify the full decision logic.

<a id="s230"></a>**[230](https://mobbin.com/screens/3849126d-2a95-4ffd-bc0f-bf2384c6fc1c)** · [PNG](../references/mobbin/screens/230.png) · [Flow 43](#f43)

A pale warning panel occupies most of the screen beneath a thin progress line. It defines limitations and asks for acknowledgment. The panel should be reviewed for readable text and accessible navigation without interpreting its medical content.

<a id="s231"></a>**[231](https://mobbin.com/screens/60d10634-cdbe-4746-823b-040780111c58)** · [PNG](../references/mobbin/screens/231.png) · [Flow 43](#f43)

Near the end, a five-point satisfaction scale appears beneath concluding messages. One response is selected. Skip and Send are separate actions, allowing a feedback decision independent of the conversation’s outcome.

<a id="s232"></a>**[232](https://mobbin.com/screens/ce2b3ee0-142c-48d4-9e2b-5c702c0556c9)** · [PNG](../references/mobbin/screens/232.png) · [Flow 43](#f43)

The selected feedback appears as a right-aligned response, followed by a short exchange and Finish. The composer area is now a terminal action. No individual result or real conversation is reproduced here.

<a id="s233"></a>**[233](https://mobbin.com/screens/310e1a09-68e9-4a59-b13b-532ddc16b4c8)** · [PNG](../references/mobbin/screens/233.png) · [Flow 44](#f44)

Start a New Chat opens a directory of topics with circular illustrations, summaries, estimated durations and chevrons. The close button returns to the inbox without starting an interaction.

<a id="s234"></a>**[234](https://mobbin.com/screens/f9b53c99-c4c4-45b1-ad68-e65543e60ecc)** · [PNG](../references/mobbin/screens/234.png) · [Flow 44](#f44)

Scrolling to the end reveals additional topics and an illustrated footer with a prominent How Assistant Works button. This provides an information route independent of choosing a topic.

<a id="s235"></a>**[235](https://mobbin.com/screens/9d8343d2-fd48-4ad6-a238-c2f7983558e8)** · [PNG](../references/mobbin/screens/235.png) · [Flow 44](#f44)

The explanation page opens with the feather mark, an assistant heading and a description of automated conversation. A prominent limitations heading and further text follow in a single column.

<a id="s236"></a>**[236](https://mobbin.com/screens/b4df7cff-f4b2-49e2-a228-13bb62031ec2)** · [PNG](../references/mobbin/screens/236.png) · [Flow 44](#f44)

The lower portion groups capability descriptions and a separate data-handling section with Learn More. This is explanatory reference material. Its presence cannot establish the behavior of any local service or storage system.

### Partner information and linking

<a id="s237"></a>**[237](https://mobbin.com/screens/2b92a5d3-e939-4a18-9460-1d0220e4b55f)** · [PNG](../references/mobbin/screens/237.png) · [Flow 45](#f45)

Partner opens with a portrait-led purple header, a short benefits list and an example comparing two people’s views. A wide Link Your Partner button remains above the tab bar.

<a id="s238"></a>**[238](https://mobbin.com/screens/eb51150a-72ea-4369-a19b-a868e4c041d0)** · [PNG](../references/mobbin/screens/238.png) · [Flow 45](#f45)

Scrolling centers the two mock phones, one showing the person’s interface and one a partner preview. The examples use labels to distinguish their audiences, and the linking action remains available below.

<a id="s239"></a>**[239](https://mobbin.com/screens/c234b830-0387-453c-b6b4-a3e76fef4f86)** · [PNG](../references/mobbin/screens/239.png) · [Flow 45](#f45)

Two learning clips introduce how the feature works and how pairing occurs. A white FAQ block follows, including scope, data visibility and stopping sharing. All rows are collapsed in this example.

<a id="s240"></a>**[240](https://mobbin.com/screens/77a3353e-f451-4373-acb9-b1eb240ca6c9)** · [PNG](../references/mobbin/screens/240.png) · [Flow 45](#f45)

Expanding the first FAQ inserts explanatory text directly below its question and moves the remaining rows down. The linking button stays fixed while the reader inspects the explanation.

<a id="s241"></a>**[241](https://mobbin.com/screens/6419c47a-2e82-4cef-8844-70a85b949935)** · [PNG](../references/mobbin/screens/241.png) · [Flow 45](#f45)

Lower in the Partner introduction, a horizontal testimonial carousel uses violet panels and small portraits. A bright green connection guide begins below them while the link action stays anchored above navigation.

<a id="s242"></a>**[242](https://mobbin.com/screens/527403d2-f8f1-4d83-bdc3-055e7995b183)** · [PNG](../references/mobbin/screens/242.png) · [Flow 45](#f45)

The green guide now shows both invitation and pairing as distinct numbered steps with icons. A separate module underneath previews a notification on a second device, illustrating what the recipient might see.

<a id="s243"></a>**[243](https://mobbin.com/screens/d8bb61c5-2fa2-4c4e-b0fa-c010d1a3d132)** · [PNG](../references/mobbin/screens/243.png) · [Flow 45](#f45)

A rail of educational previews leads into further questions about calendar visibility, editing, private entries and account modes. The expandable rows remain collapsed. The link action is still an explicit choice.

<a id="s244"></a>**[244](https://mobbin.com/screens/ade2efb3-8757-483b-ae1d-220438bd10ad)** · [PNG](../references/mobbin/screens/244.png) · [Flow 45](#f45)

The invitation screen presents a large pairing-code area, a Send button and a privacy warning. Cancel Invite is available near the bottom. Evidence should mask the entire code region.

<a id="s245"></a>**[245](https://mobbin.com/screens/a3f921e6-76e1-4b52-a46d-255b88fdcc05)** · [PNG](../references/mobbin/screens/245.png) · [Flow 46](#f46)

A lower Partner page combines remaining questions with a three-step illustration for inviting, pairing and sharing. Link Your Partner starts this route. None of the illustrated steps indicates that a link already exists.

<a id="s246"></a>**[246](https://mobbin.com/screens/41af98f4-927e-4009-b392-5f06415a0b7d)** · [PNG](../references/mobbin/screens/246.png) · [Flow 46](#f46)

The code-generation state retains the invitation header but replaces the code with a progress spinner. Sending is faded and a short line asks the person to remain on the page.

<a id="s247"></a>**[247](https://mobbin.com/screens/bc55fb7b-5a07-4618-a23d-4b3c8da94fe1)** · [PNG](../references/mobbin/screens/247.png) · [Flow 46](#f46)

Once a code is visible, the sending action becomes fully colored and cancellation remains available. This state identifies a prepared invitation. It does not establish that a recipient has access.

<a id="s248"></a>**[248](https://mobbin.com/screens/00e033f2-fd01-4841-be97-ca1d9c7e69fc)** · [PNG](../references/mobbin/screens/248.png) · [Flow 46](#f46)

An hourglass and checklist describe a pending link. The first step is marked, later steps remain gray and the masked code area offers a resend route. Cancellation remains available while pairing is incomplete.

<a id="s249"></a>**[249](https://mobbin.com/screens/7ca5e43d-b06a-410f-9b2b-0e7fe25f198e)** · [PNG](../references/mobbin/screens/249.png) · [Flow 46](#f46) · [Flow 47](#f47)

The connected view replaces the invitation with a control panel. Stop Sharing is prominent above an explanation of what the other person can see. A phone preview begins below the summary.

<a id="s250"></a>**[250](https://mobbin.com/screens/154080dd-7dda-458e-ad30-647c83591964)** · [PNG](../references/mobbin/screens/250.png) · [Flow 46](#f46)

Scrolling exposes a view-only cycle preview framed as a smaller phone. Explanatory copy underneath describes the intended recipient view. Independent permission testing is needed to establish actual data scope.

<a id="s251"></a>**[251](https://mobbin.com/screens/571ae270-e511-4b9e-bceb-244b15cb2381)** · [PNG](../references/mobbin/screens/251.png) · [Flow 46](#f46)

Example quizzes and polls sit in a partner-content preview. A second row begins with video material. These examples distinguish shared educational material from the person’s editable journal.

<a id="s252"></a>**[252](https://mobbin.com/screens/80310622-5341-4809-83eb-f4ac6e3628a2)** · [PNG](../references/mobbin/screens/252.png) · [Flow 46](#f46)

The next panel describes expert content and includes a device-notification illustration. Its surrounding copy describes what the partner might receive, with no visible system permission result.

<a id="s253"></a>**[253](https://mobbin.com/screens/d6f357ff-89e2-4bea-a722-580751157790)** · [PNG](../references/mobbin/screens/253.png) · [Flow 46](#f46)

At the end of the page, a final notification preview gives way to a customer-support card. A single pale Contact action is available without changing the active connection.

### Ending a connection

<a id="s254"></a>**[254](https://mobbin.com/screens/63d1aba2-ac19-4fea-af7f-ce09525cac80)** · [PNG](../references/mobbin/screens/254.png) · [Flow 47](#f47)

Stop Sharing opens a tall confirmation sheet. Two sections explain possible consequences depending on who pays. A continuation action and an explicit alternative to keep sharing remain separate at the bottom.

<a id="s255"></a>**[255](https://mobbin.com/screens/e8669950-d21d-44f5-89af-18283537f6aa)** · [PNG](../references/mobbin/screens/255.png) · [Flow 47](#f47)

Scrolling reveals the rest of the subscription explanation and a customer-support link. The choice to proceed or keep sharing remains pinned, so the person can review consequences without losing either option.

<a id="s256"></a>**[256](https://mobbin.com/screens/086b32d9-cfe9-471d-92b2-fe0df621a3f5)** · [PNG](../references/mobbin/screens/256.png) · [Flow 47](#f47)

A second confirmation explains the effect on the recipient, including loss of access to two categories. An explicit final Stop action and a keep-sharing alternative give this decision a distinct final checkpoint.

<a id="s257"></a>**[257](https://mobbin.com/screens/11eb913a-908d-401b-b219-f36d6f19ac54)** · [PNG](../references/mobbin/screens/257.png) · [Flow 47](#f47)

The sheet switches to a centered progress indicator below an access-cancellation heading. The prior confirmation controls are absent. This intermediate state should be distinguishable from success or an interrupted request.

<a id="s258"></a>**[258](https://mobbin.com/screens/19fef22b-31d5-475a-a21a-0f91578fc421)** · [PNG](../references/mobbin/screens/258.png) · [Flow 47](#f47)

A success message reports that sharing has stopped and offers one acknowledgment button. A real integration would also need to verify access removal from the recipient’s side and what happens after relaunch.

### Settings, profile and session changes

<a id="s259"></a>**[259](https://mobbin.com/screens/69fc25fb-196b-4ccd-a50c-ae4ed6382684)** · [PNG](../references/mobbin/screens/259.png) · [Flow 48](#f48)

Settings opens as a sheet with a circular avatar, account summary and View Profile. A four-tile experience grid identifies the active goal using an outline and check. A plan card follows beneath the goal choices.

<a id="s260"></a>**[260](https://mobbin.com/screens/cf95a741-9112-4458-86fe-c6322599ac93)** · [PNG](../references/mobbin/screens/260.png) · [Flow 48](#f48) · [Flow 55](#f55)

Scrolling reveals a grouped list for reports, community identity, content visibility, graphs, cycle settings, app preferences, privacy, reminders, help and product information. Each row pairs an icon with a disclosure indicator.

<a id="s261"></a>**[261](https://mobbin.com/screens/24a02e49-39a8-47e2-8275-ae352d48f952)** · [PNG](../references/mobbin/screens/261.png) · [Flow 48](#f48)

The lower portion includes a data-protection card and Learn More route, followed by policy, terms and accessibility links. The product mark closes the page. The card is a statement in the reference interface.

<a id="s262"></a>**[262](https://mobbin.com/screens/a89d9b0a-4c2e-4ec3-a121-a5c48655c6b2)** · [PNG](../references/mobbin/screens/262.png) · [Flow 49](#f49) · [Flow 52](#f52) · [Flow 54](#f54)

A second Settings variant uses a darker account card and a horizontal goal selector beneath a referral card. Reports and graph routes begin below it. This layout and the tile layout in 259 should be treated as different captured variants.

<a id="s263"></a>**[263](https://mobbin.com/screens/d0094f89-7c43-4a15-b814-4ad76c770527)** · [PNG](../references/mobbin/screens/263.png) · [Flow 49](#f49)

Selecting the profile card opens a dedicated page with Back and Log Out. A large circular character is an entry to picture editing. The summarized account field and lifestyle row precede a list of premium capabilities.

<a id="s264"></a>**[264](https://mobbin.com/screens/2b4cc1f4-6528-46ee-9d59-3076d004b472)** · [PNG](../references/mobbin/screens/264.png) · [Flow 49](#f49) · [Flow 61](#f61)

The lower profile displays additional capability rows and a prominent Manage My Data action with explanatory text. This action is the entry to the account-management branch and is visually separated from the feature list.

<a id="s265"></a>**[265](https://mobbin.com/screens/2c21c741-013e-44e4-bc63-d1ee3a2d33fc)** · [PNG](../references/mobbin/screens/265.png) · [Flow 49](#f49)

Create Your Avatar opens with a large preview, horizontal swatches and a dense character grid. Rings identify both the selected background and the active figure. Save is available in the upper-right corner.

<a id="s266"></a>**[266](https://mobbin.com/screens/111a2a94-db03-460b-abdf-5a8e20ddda52)** · [PNG](../references/mobbin/screens/266.png) · [Flow 49](#f49)

Selecting another character changes the figure inside the large circle while retaining its pink background. The selection ring moves to the matching tile lower in the scrolled grid.

<a id="s267"></a>**[267](https://mobbin.com/screens/cb5ee1c1-e403-46df-9341-7bbffa52d3b1)** · [PNG](../references/mobbin/screens/267.png) · [Flow 49](#f49)

Choosing a deeper swatch changes the preview background without changing the selected figure. The swatch strip has also shifted horizontally to expose colors outside its initial viewport.

<a id="s268"></a>**[268](https://mobbin.com/screens/d77a5445-d8e1-4a34-8260-c816931e8c98)** · [PNG](../references/mobbin/screens/268.png) · [Flow 49](#f49)

Saving dims the editor under a small confirmation alert. The avatar remains visible behind the message. An acknowledgment returns the person to the profile context.

<a id="s269"></a>**[269](https://mobbin.com/screens/58ce3124-84ec-4b0c-a4fc-079db11124ef)** · [PNG](../references/mobbin/screens/269.png) · [Flow 49](#f49) · [Flow 50](#f50) · [Flow 51](#f51)

The profile page now shows the chosen character and color above the existing account details. Lifestyle Settings and Log Out are both visible, making this updated state a shared starting point.

<a id="s270"></a>**[270](https://mobbin.com/screens/ef247bb2-2dee-44c4-8e66-c18fa027da42)** · [PNG](../references/mobbin/screens/270.png) · [Flow 50](#f50)

Lifestyle Settings presents separate rows for sleep, water, activity, weight, height and energy preferences. Editable values align on the right in teal. Smaller gray explanations occupy their own lines beneath some fields.

<a id="s271"></a>**[271](https://mobbin.com/screens/00aaef10-4789-4ae1-934f-a854e727c467)** · [PNG](../references/mobbin/screens/271.png) · [Flow 51](#f51)

Log Out leads to a confirmation on a neutral background. A brief question and two centered choices distinguish proceeding from cancellation. This route provides no evidence of account deletion.

<a id="s272"></a>**[272](https://mobbin.com/screens/9260a9b0-d81c-40e9-bcc3-5a18fe964fda)** · [PNG](../references/mobbin/screens/272.png) · [Flow 51](#f51)

After logout the introductory floral greeting reappears without a profile card. A full session test should additionally check restoration, background previews and whether earlier private screens can be reached through Back.

### Switching goals

<a id="s273"></a>**[273](https://mobbin.com/screens/0313c72a-488f-4267-ab78-40616abab989)** · [PNG](../references/mobbin/screens/273.png) · [Flow 52](#f52)

Selecting the conception-focused mode opens an explicit confirmation. The explanation names parts of the app that may change. Two actions allow cancelling or proceeding into the goal-specific questions.

<a id="s274"></a>**[274](https://mobbin.com/screens/6a45662b-cb7f-4d8c-8b1e-c0e52166ee1e)** · [PNG](../references/mobbin/screens/274.png) · [Flow 52](#f52)

A new setup sequence begins with a progress line, Skip and a single question over a long list of duration bands. Gray rows run past the lower edge, making scrolling part of the choice.

<a id="s275"></a>**[275](https://mobbin.com/screens/8131c04d-7cff-414a-8dd6-fdfc005b7c8e)** · [PNG](../references/mobbin/screens/275.png) · [Flow 52](#f52)

Selecting one band turns it coral and expands a supporting explanation inside the row. The lower Next action is now active. The percentage shown in the reference is contextual copy.

<a id="s276"></a>**[276](https://mobbin.com/screens/8b6b80ed-0ff3-4f66-9494-e57dd71ca7c4)** · [PNG](../references/mobbin/screens/276.png) · [Flow 52](#f52)

A later question asks how development updates should be grouped. The active cadence displays supporting text and other intervals remain selectable beneath it. Next stays anchored below the choices.

<a id="s277"></a>**[277](https://mobbin.com/screens/f92aea87-388d-42b6-b3b0-fb36b9b71a84)** · [PNG](../references/mobbin/screens/277.png) · [Flow 52](#f52)

Today now uses a large white circle with a test-related countdown, a secondary timing line and Log Period. The week strip, daily cards and navigation remain recognizable after the goal change. The countdown is a displayed estimate.

<a id="s278"></a>**[278](https://mobbin.com/screens/b633224b-1ff0-48de-b39b-23f37ea41c41)** · [PNG](../references/mobbin/screens/278.png) · [Flow 53](#f53)

A horizontal goal selector in the alternate Settings design is the starting point for the pregnancy-tracking branch. The current selection remains coral until the person explicitly chooses a different mode.

<a id="s279"></a>**[279](https://mobbin.com/screens/8b042453-c639-45a9-a861-47a6f0dfd58e)** · [PNG](../references/mobbin/screens/279.png) · [Flow 53](#f53)

An introductory page uses a large circular illustration, a centered welcome and short explanatory text. A single pink Next button sits near the bottom with an upper-left exit.

<a id="s280"></a>**[280](https://mobbin.com/screens/9ed48daa-5725-478b-ad98-da3c004b9848)** · [PNG](../references/mobbin/screens/280.png) · [Flow 53](#f53)

The next page displays an estimated pregnancy week under an illustration and explains the dating convention used in the interface. A secondary action permits changing the week before the primary mode-activation step.

<a id="s281"></a>**[281](https://mobbin.com/screens/52c3d892-f0ed-4049-9ad5-15f8adad46b2)** · [PNG](../references/mobbin/screens/281.png) · [Flow 53](#f53)

The week picker initially centers a neutral Select row against a pale coral band. Values fade above and below it. A close control returns to the previous explanation without committing a different week.

<a id="s282"></a>**[282](https://mobbin.com/screens/e4eab36b-c348-450d-b9b8-2d2cf2fdd8c3)** · [PNG](../references/mobbin/screens/282.png) · [Flow 53](#f53)

Rotating the picker centers a numeric week. A wide Activate Pregnancy Mode button appears at the lower edge. The selection and activation remain separate steps.

<a id="s283"></a>**[283](https://mobbin.com/screens/c113169e-2812-46f1-842a-b077cc9aef2e)** · [PNG](../references/mobbin/screens/283.png) · [Flow 53](#f53)

A new illustration combines an activity watch, documents and everyday objects above an invitation to personalize the mode. A short explanation and one button introduce a further questionnaire.

<a id="s284"></a>**[284](https://mobbin.com/screens/1af7ae04-3ad1-4d74-ba76-b7af2419014c)** · [PNG](../references/mobbin/screens/284.png) · [Flow 53](#f53)

A thin progress line and Skip sit above a question about stress frequency. Four gray rows present mutually distinct frequency bands. No option is visibly active in this frame.

<a id="s285"></a>**[285](https://mobbin.com/screens/7ad3d59d-ddbd-4647-bf81-21bbb654784c)** · [PNG](../references/mobbin/screens/285.png) · [Flow 53](#f53)

The questionnaire advances to dietary preferences with four choices. Back, Skip and the progress line share the upper area, providing routes to revise or omit an answer.

<a id="s286"></a>**[286](https://mobbin.com/screens/3878bc48-a6d7-427a-ae5a-492504ca84c1)** · [PNG](../references/mobbin/screens/286.png) · [Flow 53](#f53)

A large pink progress arc surrounds a percentage while the program is being prepared. The otherwise white page and centered message leave no competing controls at this moment.

<a id="s287"></a>**[287](https://mobbin.com/screens/f8fa1ce0-5085-470d-b46a-3cf74641c3c7)** · [PNG](../references/mobbin/screens/287.png) · [Flow 53](#f53)

A two-choice question interrupts the progress arc. The page is dimmed behind the alert, and the options sit side by side. A test should avoid accepting a default answer on behalf of the person.

<a id="s288"></a>**[288](https://mobbin.com/screens/735685a1-530d-4c38-91a4-8af8123b16c8)** · [PNG](../references/mobbin/screens/288.png) · [Flow 53](#f53)

The arc has completed and the percentage reaches its final value. The preparation message remains visible briefly, providing a distinct state before the summary loads.

<a id="s289"></a>**[289](https://mobbin.com/screens/ce739818-4b8c-4776-8bdd-ee9f2e5f67fe)** · [PNG](../references/mobbin/screens/289.png) · [Flow 53](#f53)

A short list of program features follows under a centered heading. Small icons align with each benefit. A single Next button near the bottom returns to the main experience.

<a id="s290"></a>**[290](https://mobbin.com/screens/b9868b90-6ff6-4f43-b7e1-94127c2aa327)** · [PNG](../references/mobbin/screens/290.png) · [Flow 53](#f53)

Today is now organized around a circular week illustration, a Details control and a small activity summary. A tooltip points to the monthly calendar. The daily stories below reflect the active mode.

<a id="s291"></a>**[291](https://mobbin.com/screens/1b0141e6-2ddb-46b0-b7ea-1cd4f1c2b7ab)** · [PNG](../references/mobbin/screens/291.png) · [Flow 53](#f53)

Opening Details expands the illustration to a warm full-screen scene. A horizontal week selector sits near the bottom above a collapsed information sheet. A white close icon returns to Today.

<a id="s292"></a>**[292](https://mobbin.com/screens/347a171b-a63b-4c2f-b8cf-9b0377c8b255)** · [PNG](../references/mobbin/screens/292.png) · [Flow 53](#f53)

Moving the selector to a much later week changes both the illustration and the bottom heading. The selected chip sits at the opposite end of the range. Viewing a different week should be distinguishable from changing the stored starting week.

<a id="s293"></a>**[293](https://mobbin.com/screens/3d7e8200-6fc9-4fe6-87f7-9f4959ca6333)** · [PNG](../references/mobbin/screens/293.png) · [Flow 53](#f53)

Raising the information sheet reveals the selected week, a reviewer block, paired size illustrations and a scrollable article. The sheet’s grab handle remains visible against the artwork behind it.

<a id="s294"></a>**[294](https://mobbin.com/screens/a915cf7f-2323-4b15-96dc-87257d7031d5)** · [PNG](../references/mobbin/screens/294.png) · [Flow 53](#f53)

Further scrolling exposes additional paragraphs and a collapsed References row. A bookmark sits at the lower edge. The atlas records navigation and attribution without reproducing developmental or medical claims.

### Reports and community profile

<a id="s295"></a>**[295](https://mobbin.com/screens/9bc6e5a9-8038-482d-afff-0484337ff906)** · [PNG](../references/mobbin/screens/295.png) · [Flow 54](#f54)

Report Preview opens a paginated document under a compact title and close button. A summary, dated period bars and the beginning of a second page are visible. Send or Print is a separate lower action.

<a id="s296"></a>**[296](https://mobbin.com/screens/60175e93-cc5c-42fe-924f-651cee67ccd4)** · [PNG](../references/mobbin/screens/296.png) · [Flow 54](#f54)

The second page carries a page-position indicator and a compact grid describing recorded events. Send or Print remains pinned. Sharing, printing or provider delivery cannot be established from this preview.

<a id="s297"></a>**[297](https://mobbin.com/screens/e4865724-34cb-4c01-89c8-a324b14e5ef3)** · [PNG](../references/mobbin/screens/297.png) · [Flow 55](#f55)

The Secret Chats profile is initially sparse. A community avatar, placeholder username and Edit Profile button occupy a pale card. The separate Explore action leads back to the public discussion area.

<a id="s298"></a>**[298](https://mobbin.com/screens/890b8542-25d9-42d7-a941-c5202ed08acb)** · [PNG](../references/mobbin/screens/298.png) · [Flow 55](#f55)

The editor separates avatar and background previews into two tiles with independent Edit actions. Username and profile tags occupy lower rows. A visibility note and large Done button clarify that this is a community-facing identity.

<a id="s299"></a>**[299](https://mobbin.com/screens/11d4818e-5e46-4e2f-a821-03fd44f06761)** · [PNG](../references/mobbin/screens/299.png) · [Flow 55](#f55)

The background editor offers skin-tone swatches, headwear choices and a grid of scenes. No background is selected in this initial state and Save is muted.

<a id="s300"></a>**[300](https://mobbin.com/screens/399de523-60b6-4216-bb95-a4b9d3430018)** · [PNG](../references/mobbin/screens/300.png) · [Flow 55](#f55)

Selecting an illustrated scene adds a pink border and check. The other controls retain their settings and Save becomes active. The choice can be previewed before changing the community profile.

<a id="s301"></a>**[301](https://mobbin.com/screens/7b471721-db72-475a-8bc7-0366be4435d7)** · [PNG](../references/mobbin/screens/301.png) · [Flow 55](#f55)

Back in the editor, the background tile now shows the chosen illustration alongside the existing avatar. Username and tag rows remain available, so a visual change can be made independently of identity fields.

<a id="s302"></a>**[302](https://mobbin.com/screens/9d365bce-cd50-432b-8ec3-1aac69e0d13a)** · [PNG](../references/mobbin/screens/302.png) · [Flow 55](#f55)

Generate Username opens with the selected avatar and a large gray placeholder. Generate is available, while the smaller removal control and lower Save action appear inactive until there is a candidate.

<a id="s303"></a>**[303](https://mobbin.com/screens/ab72af68-a679-4cf9-85aa-fbafd0d8d137)** · [PNG](../references/mobbin/screens/303.png) · [Flow 55](#f55)

A generated alias now appears in dark text. Regenerate and delete remain available, and Save turns coral. The actual alias is intentionally omitted from this description.

<a id="s304"></a>**[304](https://mobbin.com/screens/c4331ec3-3e1f-4bcc-beae-f6ab2ebab6ae)** · [PNG](../references/mobbin/screens/304.png) · [Flow 55](#f55)

Saving returns to the profile editor. The username row now contains a value, the selected background persists and the tag row still shows vacant slots.

<a id="s305"></a>**[305](https://mobbin.com/screens/000cb859-8b1e-4a98-a76d-a3e9c0d81f7d)** · [PNG](../references/mobbin/screens/305.png) · [Flow 55](#f55)

The tag editor shows the community avatar, a visibility explanation, five available slots and categories of rounded selectable chips. The initial empty selection leaves the lower Save button muted.

<a id="s306"></a>**[306](https://mobbin.com/screens/5774df72-560e-4a72-b10e-76a3b5c706c4)** · [PNG](../references/mobbin/screens/306.png) · [Flow 55](#f55)

Several chips now occupy the upper slots. Selected items in the category grid have coral outlines, small removal marks and a corresponding tag in the preview. Save is enabled. The chosen labels are excluded from this guide.

<a id="s307"></a>**[307](https://mobbin.com/screens/ff460f98-4c9b-44d5-b20d-75163e296149)** · [PNG](../references/mobbin/screens/307.png) · [Flow 55](#f55)

The profile editor summarizes the chosen tags as small pills, alongside the already saved alias and artwork. The final Done button closes the overall editing session.

<a id="s308"></a>**[308](https://mobbin.com/screens/41ba57dd-aa5a-45a4-b60d-5974d70b5f22)** · [PNG](../references/mobbin/screens/308.png) · [Flow 55](#f55)

The resulting community profile combines the large illustrated background, overlapping circular avatar, alias and tag pills in one card. Edit Profile and Explore remain separate. This public-facing surface differs from the private Settings profile.

### Graphs, cycle preferences and appearance

<a id="s309"></a>**[309](https://mobbin.com/screens/31a0e211-31bf-43ed-839f-16d441799053)** · [PNG](../references/mobbin/screens/309.png) · [Flow 56](#f56) · [Flow 57](#f57) · [Flow 58](#f58) · [Flow 62](#f62) · [Flow 63](#f63) · [Flow 64](#f64) · [Flow 65](#f65)

The lower Settings layout lists graphs, cycle preferences, app settings, access code, reminders, support and product information. Policy and accessibility links occupy the footer beneath the navigation rows.

<a id="s310"></a>**[310](https://mobbin.com/screens/d4669eaf-1750-4ccc-b6cb-6f7cb15b7c48)** · [PNG](../references/mobbin/screens/310.png) · [Flow 56](#f56)

Graphs & Reports asks what the person wants to analyze. Four icon-led rows open cycle length, period intensity, recurring patterns or event graphs. A separate report action sits beneath the group.

<a id="s311"></a>**[311](https://mobbin.com/screens/0fa5d4b9-0d84-4a49-a135-0e55ad75b5a1)** · [PNG](../references/mobbin/screens/311.png) · [Flow 56](#f56)

The cycle-length chart places an average above dated horizontal bars. The current cycle and a prior cycle have distinct captions and lengths. A link below the plot offers a way to add earlier period records.

<a id="s312"></a>**[312](https://mobbin.com/screens/a1d20e99-cdf5-47ed-ac75-51b93354d2fd)** · [PNG](../references/mobbin/screens/312.png) · [Flow 56](#f56)

The period-length and intensity chart uses coral runs with visible gaps for discontinuous records. Labels at the ends of the bars summarize duration. The same route for adding previous periods stays available.

<a id="s313"></a>**[313](https://mobbin.com/screens/9e6c45e5-efcf-481a-af67-e4a547a9c8ad)** · [PNG](../references/mobbin/screens/313.png) · [Flow 56](#f56)

A patterns page contains a compact example card with a conspicuous sample watermark. A highlighted word, small timeline and See All Cycles route illustrate the expected shape of a possible pattern without claiming an actual finding.

<a id="s314"></a>**[314](https://mobbin.com/screens/5ab4123b-6b83-48a5-abd9-a639b9ba4024)** · [PNG](../references/mobbin/screens/314.png) · [Flow 56](#f56)

See All Cycles expands the example into aligned timelines across several date ranges. A faint colored vertical strip and dots emphasize corresponding positions. Personal conclusions cannot be drawn from this visualization in isolation.

<a id="s315"></a>**[315](https://mobbin.com/screens/39f1b1d9-4c61-4065-8fee-43ee1338bb06)** · [PNG](../references/mobbin/screens/315.png) · [Flow 57](#f57)

Cycle and Ovulation settings include editable timing rows, explanatory text, an estimate-visibility switch and a separate control for displaying cycle sequence. A small calendar preview illustrates the current settings.

<a id="s316"></a>**[316](https://mobbin.com/screens/58145e88-71ed-4da4-a082-e4162ee628e5)** · [PNG](../references/mobbin/screens/316.png) · [Flow 57](#f57)

Enabling the sequence switch changes the preview to show day-position labels over calendar dates. The remaining timing controls and visibility preference are unchanged. The selection should be checked independently on the main calendar.

<a id="s317"></a>**[317](https://mobbin.com/screens/54d86529-5264-4595-ad02-8c309ad28524)** · [PNG](../references/mobbin/screens/317.png) · [Flow 58](#f58) · [Flow 59](#f59) · [Flow 60](#f60)

App Settings groups design, Health and language destinations above a separate metric-system switch. Teal icons distinguish the routes from the surrounding black text and white grouped rows.

<a id="s318"></a>**[318](https://mobbin.com/screens/e02054b8-e01b-49be-8bc2-5f24698cd22f)** · [PNG](../references/mobbin/screens/318.png) · [Flow 58](#f58)

App Design Settings places light and dark phone previews side by side. The light preview has a coral checked indicator and the surrounding page uses a pale grouped background.

<a id="s319"></a>**[319](https://mobbin.com/screens/cfcf5c30-89fa-4d2a-8e03-0e348b5cc971)** · [PNG](../references/mobbin/screens/319.png) · [Flow 58](#f58)

Selecting Dark moves the check to the dark preview. The surroundings immediately adopt charcoal surfaces, white labels and a dark navigation bar while both example phones remain visible.

<a id="s320"></a>**[320](https://mobbin.com/screens/0862b6c9-f810-42d6-bb1a-1218f2283c94)** · [PNG](../references/mobbin/screens/320.png) · [Flow 58](#f58)

Back in App Settings, the dark palette persists across grouped rows, icons and the still-off metric switch. This provides a return-path check outside the appearance selector itself.

<a id="s321"></a>**[321](https://mobbin.com/screens/8d81b012-0fc8-4fc5-878f-999dcf897d3e)** · [PNG](../references/mobbin/screens/321.png) · [Flow 58](#f58)

Today places a turquoise gradient above the black daily feed. The pale date strip, large white countdown and white Log period button keep their contrast. Story cards retain their bright borders against the darker surface.

<a id="s322"></a>**[322](https://mobbin.com/screens/10d53da4-0522-4468-99d6-f98598845e80)** · [PNG](../references/mobbin/screens/322.png) · [Flow 58](#f58)

Insights keeps its icon grid and illustrated learning cards while the search field, topic headings and bottom tabs use the darker appearance. A small badge remains visible on the bell at upper right.

<a id="s323"></a>**[323](https://mobbin.com/screens/f50eb6f8-ab1e-402d-99b3-7445c85c4f96)** · [PNG](../references/mobbin/screens/323.png) · [Flow 58](#f58)

Secret Chats presents dark filter pills and a coral Popular selection. The pinned expert feature keeps its photographic banner and colored labels. Reaction totals and a bookmark separate the feature from the next dark post.

<a id="s324"></a>**[324](https://mobbin.com/screens/4699be5b-4201-4eca-b2d3-dc4d38f9f77f)** · [PNG](../references/mobbin/screens/324.png) · [Flow 58](#f58)

Messages switches the thread list and empty area below it to charcoal. The three circular illustrations still introduce individual rows, with faint timestamps and coral unread dots at the far edge.

<a id="s325"></a>**[325](https://mobbin.com/screens/ee1e7015-3e34-44c7-81b5-40a4b3adb17d)** · [PNG](../references/mobbin/screens/325.png) · [Flow 58](#f58)

Partner retains a pale illustrated introduction inside the dark navigation frame. The fixed invitation button sits over a tinted footer above the dark tab bar. Look closely at the boundary between the page and footer.

### Device connections, language and account controls

<a id="s326"></a>**[326](https://mobbin.com/screens/837cb343-958a-429b-8b03-26fd2be4750f)** · [PNG](../references/mobbin/screens/326.png) · [Flow 59](#f59)

The Health app page opens with a gray connection switch, explanatory icon list and large heart illustration above a Flo icon. A back control stays visible above the list on the light background.

<a id="s327"></a>**[327](https://mobbin.com/screens/ff2f2bb1-c59b-491b-8ea0-54b4bd258bb8)** · [PNG](../references/mobbin/screens/327.png) · [Flow 59](#f59)

After the switch turns turquoise, four illustrated instructions replace the prior explanation and heart artwork. The frame shows an in-app connection preference. It cannot establish which permissions the operating system granted or whether data moved.

<a id="s328"></a>**[328](https://mobbin.com/screens/d6faa83a-02ba-4a75-94a8-af1816737bd5)** · [PNG](../references/mobbin/screens/328.png) · [Flow 60](#f60)

Change language begins with a long list of flags and names in their own scripts. A turquoise check identifies the active English variant. There is no prominent save button at the bottom.

<a id="s329"></a>**[329](https://mobbin.com/screens/2953b2f5-c5f1-4cd1-84cf-12dd15e43aea)** · [PNG](../references/mobbin/screens/329.png) · [Flow 60](#f60)

Later entries in the same language list mix Latin and other scripts and leave a little blank space after the final row. The navigation title stays in place while the selected row scrolls out of view.

<a id="s330"></a>**[330](https://mobbin.com/screens/d32631ca-6238-41f7-b605-9f3e87e3e037)** · [PNG](../references/mobbin/screens/330.png) · [Flow 61](#f61)

Manage my data opens as a closeable panel with separate rows for information requests, account details, consents and deletion. A distinct copyable identifier card sits below. Keep all identifiers synthetic in comparison evidence.

<a id="s331"></a>**[331](https://mobbin.com/screens/a36aa44b-a2e1-4eb0-b7bf-4fed2620013f)** · [PNG](../references/mobbin/screens/331.png) · [Flow 61](#f61)

The background dims behind a compact destructive confirmation. The message explains the consequences, followed by links for policy review, deletion in red and cancellation. Opening this alert alone gives no evidence that deletion occurred.

<a id="s332"></a>**[332](https://mobbin.com/screens/63d17c01-2fe7-486c-bf2d-a9a35f46690d)** · [PNG](../references/mobbin/screens/332.png) · [Flow 61](#f61)

A single pale processing panel replaces the confirmation controls while the underlying data management page remains dim. Capture this pending state with a delayed local fixture so the transition can be inspected independently.

<a id="s333"></a>**[333](https://mobbin.com/screens/54cedfa3-9736-4725-b274-e17298f6ee56)** · [PNG](../references/mobbin/screens/333.png) · [Flow 61](#f61)

The route returns to the empty first-name prompt with Skip at the top and a faint Continue button below. This is the observed interface after processing. Backend erasure cannot be verified from this page.

<a id="s334"></a>**[334](https://mobbin.com/screens/79d5c232-7c14-418e-abc7-0e0abe5cb1ba)** · [PNG](../references/mobbin/screens/334.png) · [Flow 62](#f62)

Access code has a single Secure access switch in its off position. A short caption below introduces the available protection options. The rest of the pale settings surface remains open.

<a id="s335"></a>**[335](https://mobbin.com/screens/c41fa642-52a0-486c-bf24-ffc45e9e78ec)** · [PNG](../references/mobbin/screens/335.png) · [Flow 62](#f62)

Enabling access presents a white sheet with a close button, a new-code prompt and four empty circles. A numeric keyboard occupies the lower portion. Record only the masked state using a disposable fixture.

<a id="s336"></a>**[336](https://mobbin.com/screens/aec9f81b-9fc5-4be6-9125-270bd9f8edb3)** · [PNG](../references/mobbin/screens/336.png) · [Flow 62](#f62)

The confirmation step updates the prompt and fills three of the four circles. The numeric keyboard remains in position. No entered digits appear in the indicator or belong in evidence notes.

<a id="s337"></a>**[337](https://mobbin.com/screens/b3eac62e-c622-4e33-9d23-eae744c8c61a)** · [PNG](../references/mobbin/screens/337.png) · [Flow 62](#f62)

Returning to Access code shows the pink enabled switch and a new Change code action beneath it. A screen comparison can verify the row arrangement. Verifying protection on subsequent launches requires a separate test.

### Reminders, help and privacy

<a id="s338"></a>**[338](https://mobbin.com/screens/c1b503c4-cbdc-4e36-9538-14374c53e3f1)** · [PNG](../references/mobbin/screens/338.png) · [Flow 63](#f63)

Reminders groups community notifications, cycle events, contraception and lifestyle entries in a long list. Some rows carry times below their labels. Turquoise text adds a reminder and a separate switch controls community alerts.

<a id="s339"></a>**[339](https://mobbin.com/screens/7c81aa5d-fbf0-4a0f-9ef4-b2eae8e21b62)** · [PNG](../references/mobbin/screens/339.png) · [Flow 63](#f63)

Scrolling reveals the remaining lifestyle rows and a distinct offers toggle near the bottom. The title remains anchored above the list, and the pill reminder action still separates the earlier section from the lifestyle group.

<a id="s340"></a>**[340](https://mobbin.com/screens/efa2b833-84d3-434c-a2c0-16c60fb4d754)** · [PNG](../references/mobbin/screens/340.png) · [Flow 64](#f64)

Help opens as a white sheet with a centered spinner and a close control in the upper left. Keep this first loading frame separate from the content page to catch slow or failed loads.

<a id="s341"></a>**[341](https://mobbin.com/screens/12757310-b5d3-4ebd-b037-7a0ef12c6e22)** · [PNG](../references/mobbin/screens/341.png) · [Flow 64](#f64)

A branded help center loads inside the sheet. A language menu sits opposite the wordmark. A lilac search band leads into a two-column grid of illustrated categories for account, billing and app questions.

<a id="s342"></a>**[342](https://mobbin.com/screens/837e3773-68f1-4796-bae4-6c57f4c8b46e)** · [PNG](../references/mobbin/screens/342.png) · [Flow 64](#f64)

Near the end of Help, the last two category cards sit above a large support prompt and coral Contact us button. A pale footer starts with several policy links stacked vertically.

<a id="s343"></a>**[343](https://mobbin.com/screens/228faf02-b501-4ce9-b5d7-e2a153243dde)** · [PNG](../references/mobbin/screens/343.png) · [Flow 64](#f64)

At the bottom, the contact action stays above the now fully visible footer with legal links, the wordmark and a small copyright line. The close control remains in the outer navigation bar.

<a id="s344"></a>**[344](https://mobbin.com/screens/ef0218d3-2ab1-43ba-a057-5d3c1445bdab)** · [PNG](../references/mobbin/screens/344.png) · [Flow 65](#f65) · [Flow 66](#f66)

About Flo presents a stack of rounded, illustrated panels in alternating colors. Each has a headline, a short explanation and a further reading link. The first three cover mission, editorial expertise and privacy.

<a id="s345"></a>**[345](https://mobbin.com/screens/597ed617-ccc8-4f6f-8b99-6c26911af0e1)** · [PNG](../references/mobbin/screens/345.png) · [Flow 65](#f65)

Scrolling About Flo moves the turquoise expertise panel to the top, followed by the peach privacy card and a pink membership card. The fixed title overlays a faint tint from the surrounding artwork.

<a id="s346"></a>**[346](https://mobbin.com/screens/e64943d7-423c-4e36-9b91-8de46ee32e8e)** · [PNG](../references/mobbin/screens/346.png) · [Flow 65](#f65)

Opening the mission card leads to a text article. A bold centered headline fills the top, followed by a smaller introduction, section heading and several left-aligned paragraphs. A back chevron restores the card stack.

<a id="s347"></a>**[347](https://mobbin.com/screens/95304972-b40b-4944-9a1e-145b20931201)** · [PNG](../references/mobbin/screens/347.png) · [Flow 66](#f66)

Privacy & security begins with a peach banner and an illustration of a document and shield. Grouped question rows sit underneath, with underlined text and chevrons leading to individual answers about collection and sharing.

<a id="s348"></a>**[348](https://mobbin.com/screens/3f1bddf9-136e-4b0c-a973-6e6408ca00df)** · [PNG](../references/mobbin/screens/348.png) · [Flow 66](#f66)

Farther down, data management questions precede an additional questions group. Several rows wrap over multiple lines. The small chevrons remain aligned along the right edge, with generous height for longer entries.

<a id="s349"></a>**[349](https://mobbin.com/screens/6f6fa95c-ee5f-4222-9ef2-431a28cb8502)** · [PNG](../references/mobbin/screens/349.png) · [Flow 66](#f66)

An answer opens under the same privacy title. A heavy question heading precedes an explanation and a long list with coral bullets. A final support route appears below. The page itself contains no editable controls.

### Returning to an account

<a id="s350"></a>**[350](https://mobbin.com/screens/6fa2e78c-0579-4757-aa36-4f0fedd8c0d4)** · [PNG](../references/mobbin/screens/350.png) · [Flow 67](#f67)

Returning from onboarding opens a branded browser sheet with close and menu controls. Sign-in options appear above an empty email field and muted Continue button. Browser navigation and sharing controls line the bottom.

<a id="s351"></a>**[351](https://mobbin.com/screens/d8b757e9-a69a-4a07-b61d-637b0953cf3e)** · [PNG](../references/mobbin/screens/351.png) · [Flow 67](#f67)

Entering an email activates the coral Continue action. Provider options remain above the filled field. The address is intentionally omitted here and must be replaced by synthetic text in any replay.

<a id="s352"></a>**[352](https://mobbin.com/screens/8134728e-3978-4f2d-a2cd-46b7e1a2b2bc)** · [PNG](../references/mobbin/screens/352.png) · [Flow 67](#f67)

The next page reduces the email to an editable summary, introduces a password field with a visibility control and adds a recovery link. Continue returns to a faint inactive state until input is present.

<a id="s353"></a>**[353](https://mobbin.com/screens/c65787d7-3137-4c68-b1a5-c42266bf97e3)** · [PNG](../references/mobbin/screens/353.png) · [Flow 67](#f67)

With masked password blocks present, the main button becomes bright coral again. The edit link, visibility icon and recovery route remain visible. Reference captures should exercise focus and contrast without retaining actual credentials.

<a id="s354"></a>**[354](https://mobbin.com/screens/e0dad574-5e81-478b-9bda-76cd765e9848)** · [PNG](../references/mobbin/screens/354.png) · [Flow 67](#f67)

A circular progress indicator and short account setup message appear over a blurred pastel background. The recorded route next reuses Today at screen 065. This transition alone gives no evidence of a live authentication exchange.

### Device surfaces

<a id="s355"></a>**[355](https://mobbin.com/screens/c04adbc7-f15d-4b84-9f92-2a7b34a4b833)** · [PNG](../references/mobbin/screens/355.png) · [Flow 68](#f68)

A purple Live Activity appears above the lock screen shortcuts. It combines a timer, a small progress indicator, a short invitation, a white Check in action and a large illustrated character at the right.

<a id="s356"></a>**[356](https://mobbin.com/screens/436496bf-56fd-4836-b211-e1dcba820119)** · [PNG](../references/mobbin/screens/356.png) · [Flow 69](#f69)

The compact Dynamic Island reduces the activity to a tiny illustration at the leading edge and a timer at the far end. The surrounding canvas is neutral, isolating the minimum occupied width.

<a id="s357"></a>**[357](https://mobbin.com/screens/d815f565-30a6-4a16-8b44-121ced2e365b)** · [PNG](../references/mobbin/screens/357.png) · [Flow 69](#f69)

The expanded island places the character beside a larger timer and two-line prompt, with a circular coral arrow at the right. The surrounding shadow and curved black container distinguish it from the compact state.

<a id="s358"></a>**[358](https://mobbin.com/screens/3ace1625-8de6-4329-91a6-18015a4e94bc)** · [PNG](../references/mobbin/screens/358.png) · [Flow 70](#f70)

The widget reference shows two white rounded layouts together. A wide version adds a miniature month beside the reminder and coral Update button. The small square version keeps the mark, prompt and action alone.
