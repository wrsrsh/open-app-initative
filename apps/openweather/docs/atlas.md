# OpenWeather

Read the weather at a glance, scrub through the forecast and personalize the scene.

This project studies (Not Boring) Weather from Not Boring Software LLC.

[Hug project](https://linear.app/taicu/project/openweather-2440715c23d0) · [Review recordings on HUG-392](https://linear.app/taicu/issue/HUG-392) · [Project source](https://github.com/wrsrsh/open-app-initative/tree/main/apps/openweather)

## How the experience works

The number in the middle of the forecast is also part of the illustration. A time scrub can change the value, the condition and the whole scene, while the chosen place stays fixed above it. The hourly selector, the detailed forecast and the current appearance must agree about which location and hour are active.

Lead with the condition a person steps outside into. Reveal timing, chances of precipitation and details as they scrub or scroll. Preserve the selected place and units.

An oversized dimensional symbol reacts to time and conditions. Expressive lettering, an hourly track and tactile transitions distinguish the forecast from settings.

## Method and sources

Render original scenes from structured observations. Keep sample weather clearly marked. Check location permission, manually saved places, units, motion settings, nighttime and unavailable data.

The public Mobbin entries are a partial reference set. Link each observed screen to its page, retain flow order and report missing states separately. App Store artwork supplies context only.

The [publisher listing](https://apps.apple.com/us/app/not-boring-weather/id1531063436) identifies Not Boring Software LLC and version 3.55(0). The linked store illustrations show the product in context. They do not establish a pixel comparison.

[Changing a skin](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad) · [Weather options](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)

The following index covers 20 public Mobbin frames from 3 pages. A number belongs to this guide. The step in a linked flow identifies the original frame within that page.

## Forecast

### Open a place and read the current condition

Choose a saved place with a fixed cloudy example. Check the oversized temperature, condition label and seven-day row. Reopen at night and compare a sunny day.

Begin with the Seattle example. The skyline is spare enough to read the location, a large numeral, the cloud volume and a short line of daily icons together. Open the place chooser and select a warmer example. Wait for the previous scene to leave before comparing the color and weather object.

The place, date and units describe the same forecast. Night and day scenes match the observation time and remain readable in low contrast.

[HUG-385](https://linear.app/taicu/issue/HUG-385) · [Mobbin flow, steps 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328) · [Mobbin flow, steps 5, 6](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad) · [Mobbin screen](https://mobbin.com/explore/screens/6e535b76-89ac-4b43-a6ae-572cd3af381e) · [Publisher image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/b1/1b/10/b11b1055-ba4b-7dc9-bf1a-c63e5b090850/331bbcb8-fbae-482d-88b2-878a4f823c53_weather-iphoneB-1.png/320x480bb.jpg) · [Publisher image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/70/47/33/704733e3-d2cc-80d2-ccbc-93f0da5af64c/e5c7abc1-8200-4b00-9e71-c1db97d75fdc_weather-iphoneB-8.png/320x480bb.jpg)

### Explore hourly changes and detail cards

Scrub through the hour strip and open temperature, sun and air details. Move between adjacent days and close the weather panel.

Move the time rail from now into the evening. The selected hour should be visible when the user lifts a finger. Enter the detail cards and note the temperature, the sun’s position and the wind direction for the chosen place. Compare the chart cursor and summary when moving backward through the cards.

The visible time, selected hour, chart and units move together. Missing air or sun values are shown as unavailable. The selected place survives the return.

[HUG-386](https://linear.app/taicu/issue/HUG-386) · [Mobbin flow, steps 7, 8, 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/6b/ab/1e/6bab1e8e-2705-4718-5ff9-2e9b0e579589/81964e46-2d92-4644-96ce-d3a864bb5d58_weather-iphoneB-2.png/320x480bb.jpg) · [Publisher image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/fb/12/69/fb1269a1-b04a-5246-5eaa-c6dd5b7abb22/fa6d8b5e-5729-4829-98fb-99b540bb6f5c_weather-iphoneB-4.png/320x480bb.jpg)

### Handle saved places, location and offline weather

Decline location, search for a place, save it, switch to another and remove the first. Disconnect the forecast provider and reopen the saved place.

Search for a city, save it and reopen the place list with the keyboard dismissed. Cancelling a move to the current location must leave the example available. A city in the catalog can remain searchable after its saved row is removed. Compare saved and search results separately.

Manual location remains available. The last valid update has a time and a stale indicator. An offline example never claims to be a current observation.

[HUG-387](https://linear.app/taicu/issue/HUG-387) · [Mobbin screen](https://mobbin.com/explore/screens/6e535b76-89ac-4b43-a6ae-572cd3af381e) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/6b/ab/1e/6bab1e8e-2705-4718-5ff9-2e9b0e579589/81964e46-2d92-4644-96ce-d3a864bb5d58_weather-iphoneB-2.png/320x480bb.jpg)

## Conditions and alerts

### Convert units and compare precipitation detail

Change Celsius to Fahrenheit, inspect wind and rain and return to the initial unit system. Repeat while a future hour is selected.

Switch from one unit system to the other and compare a known reading at the same hour. The displayed value, high and low, detail axis and precipitation units should update consistently. Reopen after a restart. A changed sky or a newly selected hour can make two otherwise correct temperatures appear inconsistent.

Display rounding does not alter the source data. Units remain consistent across overview, detail and any widget preview.

[HUG-388](https://linear.app/taicu/issue/HUG-388) · [Mobbin flow, steps 5, 6, 7](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad) · [Publisher image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/6b/ab/1e/6bab1e8e-2705-4718-5ff9-2e9b0e579589/81964e46-2d92-4644-96ce-d3a864bb5d58_weather-iphoneB-2.png/320x480bb.jpg) · [Publisher image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/30/46/a5/3046a5c8-044e-22ce-4950-0686367d52b7/b3638168-cb21-475b-b123-4162c0e4ebbf_weather-iphoneB-3.png/320x480bb.jpg)

### Present an example alert and review its timing

Use a dated demonstration alert, reveal details and dismiss it. Move the example clock outside its validity window.

Open the example storm badge, read the interval and return to the same hour. Check the state at the beginning, in the middle and after the supplied period. The walkthrough uses sample conditions and alert copy. It cannot establish live warning coverage.

Test alerts are unmistakable and expire correctly. Missing forecasts do not generate a false all-clear. No real weather warning is sent.

[HUG-389](https://linear.app/taicu/issue/HUG-389) · [Mobbin flow, steps 6](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad) · [Publisher image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/22/dd/9a/22dd9a9a-fc3c-6a3b-30a8-f7618c1265ed/d2f825d8-6ad6-47fe-a991-20568ed51554_weather-iphoneB-5.png/320x480bb.jpg)

## Personalization

### Select and preview a skin

Open the skin library, compare a dark and colorful theme, apply one and return to the main scene. Reopen the chooser after a fresh launch.

Open the skin library and choose a second design. Preview without applying, then apply it and inspect both the next forecast and the selected design on return. On systems where the icon changes, allow the confirmation to close before inspecting the sky. Separate the system-owned alert from the app view in the comparison.

The preview has a reversible selection. Applying a skin retains the same place and forecast, and motion settings remain respected.

[HUG-390](https://linear.app/taicu/issue/HUG-390) · [Mobbin flow, steps 1, 2, 3, 4, 5, 6](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad) · [Publisher image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/8c/2a/15/8c2a15e6-8e51-a545-f9f4-f13dde740631/bcd4dd21-d6b1-430a-bf04-bc4040d7a4c9_weather-iphoneB-6.png/320x480bb.jpg) · [Publisher image 7](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/0e/c7/aa/0ec7aac6-c745-468b-0a84-9e68693a81f9/813f4bf8-b25f-4296-9042-2446d82f960b_weather-iphoneB-7.png/320x480bb.jpg)

### Check the upgrade and coin sequence without billing

Open the options page, compare plan presentations, cancel a simulated selection, then complete a local demonstration of the coin reveal.

Inspect the plans and switch tiers in the demonstration. The selected period, loading indicator and confirmation lead to a rotating coin. Record the coin above the slot, at contact and after it disappears. Repeat with reduced motion. The study never submits a transaction or activates a paid account.

No charge or StoreKit request occurs. Cancel leaves the selected skin unchanged. The example animation can be skipped without locking navigation.

[HUG-391](https://linear.app/taicu/issue/HUG-391) · [Mobbin flow, steps 1, 2, 3, 4, 5, 6, 7, 8, 9, 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328) · [Publisher image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/8c/2a/15/8c2a15e6-8e51-a545-f9f4-f13dde740631/bcd4dd21-d6b1-430a-bf04-bc4040d7a4c9_weather-iphoneB-6.png/320x480bb.jpg)

## What to verify in a build

Treat the purchase demonstration and skin selection as separate sequences. Review the original movie for the keyboard transition and the exact frame where the icon alert clears. Check the hourly readout at a known location and time. A still of a cloud cannot establish the accuracy of a live forecast.

## Publisher material

- [Image 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/b1/1b/10/b11b1055-ba4b-7dc9-bf1a-c63e5b090850/331bbcb8-fbae-482d-88b2-878a4f823c53_weather-iphoneB-1.png/320x480bb.jpg) · Open a place and read the current condition
- [Image 2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/6b/ab/1e/6bab1e8e-2705-4718-5ff9-2e9b0e579589/81964e46-2d92-4644-96ce-d3a864bb5d58_weather-iphoneB-2.png/320x480bb.jpg) · Explore hourly changes and detail cards · Handle saved places, location and offline weather · Convert units and compare precipitation detail
- [Image 3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/30/46/a5/3046a5c8-044e-22ce-4950-0686367d52b7/b3638168-cb21-475b-b123-4162c0e4ebbf_weather-iphoneB-3.png/320x480bb.jpg) · Convert units and compare precipitation detail
- [Image 4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/fb/12/69/fb1269a1-b04a-5246-5eaa-c6dd5b7abb22/fa6d8b5e-5729-4829-98fb-99b540bb6f5c_weather-iphoneB-4.png/320x480bb.jpg) · Explore hourly changes and detail cards
- [Image 5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/22/dd/9a/22dd9a9a-fc3c-6a3b-30a8-f7618c1265ed/d2f825d8-6ad6-47fe-a991-20568ed51554_weather-iphoneB-5.png/320x480bb.jpg) · Present an example alert and review its timing
- [Image 6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/8c/2a/15/8c2a15e6-8e51-a545-f9f4-f13dde740631/bcd4dd21-d6b1-430a-bf04-bc4040d7a4c9_weather-iphoneB-6.png/320x480bb.jpg) · Select and preview a skin · Check the upgrade and coin sequence without billing
- [Image 7](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/0e/c7/aa/0ec7aac6-c745-468b-0a84-9e68693a81f9/813f4bf8-b25f-4296-9042-2446d82f960b_weather-iphoneB-7.png/320x480bb.jpg) · Select and preview a skin
- [Image 8](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/70/47/33/704733e3-d2cc-80d2-ccbc-93f0da5af64c/e5c7abc1-8200-4b00-9e71-c1db97d75fdc_weather-iphoneB-8.png/320x480bb.jpg) · Open a place and read the current condition

## Screen notes

### Flow 1 · (Not Boring) Weather iOS Subscribing to !Weather Flow

**[001 · Step 1 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** A plan sheet covers the forecast. A large coin sits behind the benefits list. The close and restore controls stay at the top and a single annual choice sits above the dark action.

**[002 · Step 2 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** The list of plans is open. A two-part picker appears above an outlined yearly option, while the coin turns edge-on behind the list.

**[003 · Step 3 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** The higher tier is active. The selection moves toward the monthly row above a second annual choice. The highlighted accent changes from yellow to purple.

**[004 · Step 4 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** The monthly row has a purple check and outline. A black action spanning the sheet is ready below it. The coin shows its opposite face.

**[005 · Step 5 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** The plan rows dim while a spinner replaces the action title. Restore and close remain visible in their original positions.

**[006 · Step 6 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** A centered success dialog draws focus away from the spinning state. Its single action continues the sequence.

**[007 · Step 7 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** The pricing controls have gone. A yellow coin hangs above a dark slot on a pale background. A short instruction encourages a tap.

**[008 · Step 8 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** The coin turns and falls until its bottom edge meets the slot. Small sparkles trail it and the upper chrome remains unchanged.

**[009 · Step 9 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** The coin has disappeared. A burst of fine white lines marks the slot. The empty space above it makes the end of the motion clear.

**[010 · Step 10 of 10](https://mobbin.com/explore/flows/86e2b50b-881c-42d6-9e42-c97ac75c3328)** Seattle appears on a charcoal canvas. A black cloud mass hangs over a tall dark 9. White condition text and seven compact forecast columns are visible below.

### Flow 2 · (Not Boring) Weather iOS Changing skin Flow

**[011 · Step 1 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** The settings sheet shows a grid of small material samples. A multicolor cube is selected. Location, units, source and alert rows are visible below the grid.

**[012 · Step 2 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** A full-height dark skin preview turns the digits into two luminous folded forms. A short description and outlined action sit just above the material carousel.

**[013 · Step 3 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** Selecting another swatch replaces the dark view with warm paper, a blue and gold cloud character and large geometric numerals. The apply action sits below the title.

**[014 · Step 4 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** An iOS confirmation appears above the same preview. The small icon and acknowledgment belong to the system dialog. Underlying skin controls are still dimmed.

**[015 · Step 5 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** The warm skin is now active over Lisbon. A blue cloud and colorful 21 sit above the mostly cloudy label. A highlighted hourly rail stretches along the bottom.

**[016 · Step 6 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** The selected hour has moved into the evening. The blue background, cyan cloud, redesigned digits and precipitation reading change together while the rail remains reachable.

**[017 · Step 7 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** A temperature detail card shows the themed number above a compact list of measurements and an hourly curve. A dark cursor marks the sample on the curve.

**[018 · Step 8 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** The sun panel keeps the same vertical layout. A large smiling sun replaces the number and the rows supply UV and daylight information above the graph.

**[019 · Step 9 of 9](https://mobbin.com/explore/flows/26c02e4a-98b4-4c22-83b5-97e52fff3fad)** The air panel replaces the sun with a weather vane and changes the rows to wind and air measurements. A horizontal graph remains at the same lower position.

### Page 3 · (Not Boring) Weather iOS Weather Info

**[020 · Individual capture](https://mobbin.com/explore/screens/6e535b76-89ac-4b43-a6ae-572cd3af381e)** A separate capture returns to Seattle with a dark cloud and 9. It is a second forecast state, separate from the earlier coin sequence.
