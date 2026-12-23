# HTCommander Plus — Requirements & Fresh-Start Audit

**Status:** Working source of truth  
**Audit date:** 2026-12-22  
**Repository:** STEMwithMrDuda/HTCommander.plus  
**Fresh-start branch:** `fresh/htcommander-plus-requirements-audit-2026-12-22`  
**Baseline:** `main` (the Classic-based upstream baseline)  

## 1. Mission

HTCommander Plus is HTCommander Classic with a small number of carefully selected improvements. Classic is the product and the source of truth. This is not a rewrite, redesign, replacement, or competing application.

The objective is to make a few specific parts of Classic more useful while retaining its proven functionality, screens, controls, workflows, radio support, map, and compatibility.

**Guiding rule: preserve what works, reuse what exists, and change only what demonstrably needs changing.**

## 2. Non-negotiable development rules

1. Inspect the Classic implementation before proposing or making a change.
2. Determine whether Classic already provides the requested behavior.
3. Prefer exposing or reorganizing an existing capability over implementing it again.
4. Make the smallest targeted change that satisfies an explicitly requested improvement.
5. Preserve existing features, screens, controls, workflows, data, integrations, map markers/icons/layers/interactions, and radio compatibility.
6. Do not remove capabilities to simplify the interface. Do not create duplicate implementations.
7. Avoid speculative features, unrelated cleanup, unnecessary dependencies, abstractions, services, or architectural changes.
8. Keep upstream conventions and compatibility.
9. Give direct technical feedback when a request is unnecessary, risky, or inferior to an existing implementation.
10. Work autonomously on independent tasks. Ask only when a decision materially changes product direction, requires authorization, or risks irreversible consequences.
11. Keep updates concise. Report only actual changes, tests, verification, and genuine blockers.
12. Never claim tests, builds, CI, or physical-radio behavior succeeded unless verified.

## 3. Git and branch rules

- Never develop directly on `main`.
- Create a new branch for each distinct development task; do not reuse old development branches unless explicitly authorized.
- Keep `main` untouched unless the user explicitly authorizes a merge.
- Keep changes focused and reviewable. Avoid trivial PRs/commits.
- Run proportionate tests and preserve/add regression coverage where appropriate.
- Associate CI results with the exact commit SHA tested.
- Distinguish software verification from physical-radio validation.
- CI activity must not prevent other independent work.

## 4. User-requested product improvements

The following are the agreed product direction captured from the user's project discussions. They are improvements to Classic, not permission to rebuild existing functionality.

### 4.1 Home experience
- Make Home more useful and easier to navigate.
- Give weather appropriate prominence.
- Organize access to existing features so users can reach them conveniently.
- Prefer links/navigation into existing screens over replacement screens or duplicated tools.
- Do not invent a new weather subsystem until the existing Classic weather sources and presentation are audited.

### 4.2 Existing APRS map
- Keep using Classic's existing full-featured map.
- Preserve its markers, icons, layers, marker actions, and interactions.
- Do not create a replacement map or a second map implementation.
- Improve access to the existing map only where the audit shows a real navigation problem.

### 4.3 APRS messages and packet understanding
- Improve how APRS messages and packet details are presented.
- Explain packet content in plain language so users do not have to decode APRS abbreviations or packet syntax themselves.
- Where the underlying packet provides the information, explain sender, recipient, message text, acknowledgement/status, position reports, RF/APRS-IS context, digipeater path, and iGate involvement.
- Preserve access to the original packet/raw details and existing advanced functionality. Plain-language explanations supplement, not replace, protocol data.
- Inspect existing message parsing and display first; extend/reuse it rather than duplicate protocol logic.

### 4.4 Weather and APRS weather
- Make weather easier to find from Home.
- Present weather information already available through Classic's existing sources.
- The user has also requested that weather received through APRS weather transmissions be surfaced usefully.
- Audit what weather data Classic already receives, stores, and displays before deciding whether any new presentation or parsing is needed. Do not imply that an Internet forecast feed is already part of the requirement.

### 4.5 WXBOT access
- Prior discussion identified a request to make WXBOT easier to reach in the weather area and in APRS message composition.
- Verify the exact existing WXBOT workflow and integration in Classic before changing anything.
- Treat this as improved access/presentation of an existing capability, not a request to create a new bot or duplicate its message logic.

### 4.6 Radio controls
- Make only targeted improvements where Classic has a demonstrated usability or functional limitation.
- Preserve existing radio-control code, device support, protocol handling, and workflows.
- The integration work previously explored standby visibility and direct frequency entry for VFO B, plus compact H/M/L transmit-power controls. These are **audit candidates, not automatically approved requirements**: confirm they correspond to the user's actual requested changes and verify device/firmware support before retaining them.
- Any power-level labels and wattage must be grounded in the relevant radio/manual capability, not guessed.
- Physical-radio validation must be reported separately from software tests.

### 4.7 Audio, SSTV, and other existing capabilities
- Preserve existing audio controls, SSTV, advanced tools, and desktop functionality.
- Do not assume these need new screens or redesign. Audit whether any specific access/presentation change was requested; otherwise leave them alone.

## 5. Audit of previously introduced integration work

The prior integration branch contains work that must be reassessed against this document and the actual Classic implementation before it is treated as part of Plus.

| Previously introduced change | Audit disposition |
|---|---|
| Home shortcut to the existing APRS Map | Keep only if it materially improves Home navigation. The map itself already exists and must not be rebuilt. |
| VFO B standby display and direct frequency editing | Verify against the user's actual request, Classic's existing behavior, device/firmware constraints, and regression risk. Do not retain merely because it was implemented. |
| H/M/L transmit-power controls | Verify whether requested, whether Classic already supports the function, and whether the labels/capabilities are accurate for each supported radio. |
| Flutter/pub CI dependency caching | Infrastructure-only optimization; not a product requirement. Keep separate from product scope and do not let it drive application design. |
| Palette presets, packet/TNC changes, queue fixes, or other integration work | Individually inspect origin, user request, Classic baseline, correctness, and test coverage. Retain only necessary user-requested improvements or independently justified bug fixes. |

No previously created feature is automatically grandfathered into the fresh start. No working Classic capability should be replaced simply to preserve prior Plus work.

## 6. Explicitly out of scope unless the user later requests it

- Rewriting or redesigning the application.
- Replacing the Classic map, APRS parser, radio services, screens, or workflows.
- Removing advanced functionality to make a simplified interface.
- Duplicating existing weather, APRS, audio, SSTV, or radio features.
- Broad modernization for its own sake.
- New architecture, dependencies, or services without a demonstrated need.
- Unrequested visual redesigns or speculative enhancements.
- Merging into `main` without explicit authorization.

## 7. Required implementation workflow

For each proposed change:

1. **Locate:** identify the exact Classic screen, widget, service, data model, and behavior involved.
2. **Audit:** document what already works and the precise user-visible gap.
3. **Decide:** choose the smallest reuse-based change—or make no change if Classic already satisfies the need.
4. **Implement:** work on a new task branch, preserve existing conventions, and avoid unrelated edits.
5. **Verify:** run relevant analysis/tests and add regression tests for meaningful behavior.
6. **Review:** inspect the diff for duplication, removed functionality, compatibility regressions, and scope creep.
7. **Report:** summarize what changed, why, exact verification performed, and anything requiring physical-radio testing.

## 8. Fresh-start baseline and current status

This requirements document is being committed on a new branch created from `main`, not from the prior integration branch. This deliberately separates the requirements baseline from earlier experimental/integration work.

The prior integration branch and its pull requests are not deleted or rewritten by this audit. They remain available for comparison. No merge to `main` is authorized by this document.

**Fresh start means:** use Classic/main as the implementation baseline, use this document as the requirements source of truth, and re-evaluate each earlier change from first principles. It does not mean discarding the user's agreed requirements or deleting historical work.

## 9. Open audit checks (not product-direction questions)

These are code-inspection tasks, not requests for the user to repeat decisions:

- Inventory Classic's Home, weather, APRS messages, WXBOT, map, radio controls, audio, SSTV, advanced tools, and desktop behavior.
- Map each requested improvement to the exact existing implementation.
- Identify which needs only navigation/presentation changes and which have a genuine functional gap.
- Compare earlier integration commits against the Classic baseline and this requirements list.
- Produce a short keep/rework/drop recommendation for each prior change before carrying it into implementation.

---

This document is the working source of truth for HTCommander Plus. Update it when the user makes a new explicit product decision. Do not silently broaden scope or reinterpret the mission.


## 10. Verified Classic baseline audit (2026-12-22)

The source audit was performed against `main` at commit `9ef1fd7b57028192e0e3b278f34e5204b1a384fb`.

| Area | What Classic already does | Fresh-start decision |
|---|---|---|
| Home | There is no Home tab in the Classic tab list. Existing feature tabs and tab customization are present. | Add a focused Home tab; preserve every existing tab and saved ordering. Place Home first only for installations whose saved order does not already include it. |
| APRS map | The full `MapTab` exists with station markers, marker details/actions, tracks, and optional weather-radar layer. | Do not alter or duplicate the map. Home links to the existing Map tab. |
| APRS weather | `WeatherData` parses received APRS weather; the APRS conversation and map already show readable weather summaries. | Surface recent received reports on Home using existing APRS packet events/history. Do not add another weather parser or external forecast service. |
| WXBOT | `AprsWeatherDialog` already prepares WXBOT request text and the APRS tab sends it through the existing `SendAprsMessage` pipeline. | Home exposes that existing workflow by routing to APRS and invoking its native dialog/send path. No second transmitter; scheduled recurring requests are a separate requested enhancement. |
| APRS messages | The APRS tab already provides conversations, message history, and a packet-details dialog with decoded fields and raw packet context. | Add a plain-language interpretation to the existing details dialog; retain the original packet and all existing decoded details. |
| Navigation | Classic already supports customizable tab order, hiding, and detaching tabs. | Add Home without removing, renaming, or replacing existing tabs. Keep the user's saved order intact. |
| Radio frequency editing | The existing keypad frequency editor reads and writes channel A. VFO B is displayed/selected in dual-channel mode, but the editor is explicitly A-only. | This is a genuine limitation. VFO B editing remains an audit candidate because the previously explored hidden-slot workaround needs exact firmware/device verification before it is carried forward. |
| Transmit power | Classic already has channel-level power settings in its channel data; the compact VFO H/M/L controls are not part of the Classic radio panel. | Do not add controls or wattage claims until the exact user-requested behavior and each radio's reported capability are confirmed. |

### Previously proposed additions deliberately not carried into this fresh implementation

- Separate Messages tab: not added; the existing APRS conversation experience remains the messaging destination.
- SSTV: Classic already has full SSTV transmit and receive capability inside Comms. Preserve that existing integration; the latest decision is not to add a dedicated SSTV page or section.
- NOAA weather-radio dialog and new radio tuner workflow: not added; this was not established as a requested Plus change.
- Automatic scheduled WXBOT requests: this was incorrectly excluded in the first implementation pass. The requirement is to support user-configurable recurring requests; implement this through the existing WXBOT/APRS send pipeline, with interval controls and clear enable/disable state.
- New visual theme/palette system: not added; no change is necessary to deliver the confirmed Home/APRS requirements.
- Standalone replacement map, weather engine, APRS parser, or transmitter: not added.

## 11. Fresh implementation status

Implementation branch: `work/classic-home-aprs-explanations-2026-12-22`, created from the requirements-audit branch, which itself was created from Classic `main`.

Changes on this branch:
- Added a weather-focused Home tab using existing APRS packet/history events.
- Added quick navigation to the existing Radio, APRS, and Map tabs.
- Routed Home's WXBOT request action through the existing APRS dialog and send pipeline.
- Added plain-language APRS packet explanations to the existing packet-details dialog while preserving raw packet data and decoded fields.
- Added focused unit tests for message, ACK/REJ, position, RF/APRS-IS, digipeater, and iGate explanations.

Not included in PR #11's first implementation pass: scheduled forecasts, NOAA tuner changes, a second Messages screen, theme redesign, or unverified radio hardware work. Scheduled WXBOT requests are addressed in the follow-up implementation below. A dedicated SSTV page is not planned.

Verification status: GitHub Actions CI run #140 passed against implementation commit `cf14feb841129fec3e6270c6f35ac29e04496b1b` (Flutter analysis, localization parity, and the configured unit-test suite including the APRS explanation regression tests). Physical-radio validation is not claimed.

## 12. Confirmed follow-up decisions — APRS messaging and Comms (2026-12-22)

This section records the user's latest explicit decisions and supersedes any conflicting earlier wording in this document, including the earlier suggestion that a dedicated SSTV page should be added.

### 12.1 Preserve Classic Comms/SSTV with a targeted audio-transmit extension

- Keep the existing Comms section, layout, and workflows intact; the only requested Comms addition here is the targeted WAV/MP3 radio-transmission extension below.
- Preserve speech-to-text, audio recording, Morse decoding, image transfers, CSV/TXT export, and all other existing Comms functions.
- Classic already automatically detects and receives SSTV while monitoring incoming audio. Received images appear in the existing Communication/Comms tab as they arrive.
- Double-click a received SSTV image to view it larger. Right-click the image and choose **Details** to view its SSTV signal report.
- Do not add a dedicated SSTV page, tab, or section. Do not rebuild or duplicate SSTV reception, decoding, image display, or reporting.
- Preserve the existing WAV-to-radio transmit path and extend its file picker to accept MP3 as well as WAV. Both formats must be converted to the radio's existing 32 kHz mono 16-bit PCM transmit format and sent through the existing `TransmitVoicePCM` command.
- Before transmission, offer a finite repeat count (1–20) or a **Loop** option that continues until the operator stops it. Keep the existing Cancel transmit control available while repeats are active, including between clips.
- Add a transmit-volume slider. Apply automatic peak normalization with digital headroom before the user-selected level; this reduces digital clipping risk but cannot guarantee that a radio's analogue transmit-audio path will not distort.
- MP3 decoding uses a native decoder and does not raise Android's existing minimum supported API level. The browser build remains outside the existing file-path-based Comms audio-transmit workflow; do not imply that MP3 works there.
- Do not change local recording playback, SSTV handling, or the existing Comms workflows.
- The earlier statement in section 10 that a dedicated SSTV page was a valid next improvement is superseded by this decision.

### 12.2 APRS guided message composition

Add a guided composition experience within the existing APRS messaging workflow. It must use Classic's existing message parsing, transport, sending mechanisms, and integrations wherever possible; it is not a replacement APRS messaging system.

The agreed interaction is:

1. **Choose a message type** based on what the operator is trying to do.
2. **Use a smart form** that asks only for fields relevant and required for that type, using appropriate text fields, dropdowns, and toggles.
3. **Offer optional information checkboxes** for suitable station/device data.
4. **Show a plain-language preview** before sending so the operator can review the message and included information.
5. **Explain received packets simply.** Keep the explanation concise and useful; do not overwhelm users with protocol lessons. Preserve access to the original packet and existing decoded/advanced details.

The first group of message-type workflows to support is:

- **Weather:** WXBOT forecast requests and relevant weather reports/observations.
- **Email and Internet services:** email gateway messaging, existing Winlink integration, and other Internet/APRS-IS messaging or service requests where Classic and the relevant service actually support them.
  - The guided email path uses the established `EMAIL-2` APRS-IS gateway convention: the email address is the first word of the message body, followed by the message. Use the normal numbered APRS message/acknowledgement flow; email gateway delivery is interactive, not a blind automated send. Reference: https://www.aprs-is.net/email.aspx.
  - Winlink remains in Classic's existing `WLNK` conversation and retains its existing authentication and message workflow; do not create a second Winlink implementation.
- **Station messaging:** direct messages, replies, group messages, check-ins/status, and signal-report requests where supported.
- **Location and assistance:** send or request location, location with a description, ETA/travel updates, and assistance or priority messages where supported.

These are guided workflows, not permission to invent non-standard packet formats. Before implementing each type, verify its actual supported APRS convention, existing Classic path, and any service-specific constraints. If a proposed workflow is not supported by the existing protocol/service, explain that limitation rather than silently generating an incompatible packet.

### 12.3 Optional included station information and safeguards

- Offer relevant opt-in checkboxes such as current location, battery voltage, battery percentage, altitude, speed/course, heading, temperature, weather data, station comment, or timestamp, as applicable to the selected message type.
- Only show/use a reading when the connected radio or phone actually provides it. Identify the source accurately. Do not infer voltage from battery percentage or treat those values as interchangeable.
- The first guided-composer pass exposes only readings already available in Classic: GPS/saved station coordinates, GPS altitude/speed/heading, radio battery percentage, and current UTC time. Classic does not currently expose a verified battery-voltage or temperature reading through this APRS composer, so those options remain hidden rather than fabricated.
- Location and other personal/device information must never be included silently; each must be explicitly opted into.
- Retain the operator's checkbox choices as appropriate, while making the included information visible in the preview.
- Use only options relevant to the selected message type. Avoid cluttering every form with every possible field.
- Warn when optional content makes the message too long or otherwise unsuitable for the selected transport. Do not silently truncate important content.
- Preserve an advanced path to inspect the actual outgoing packet.

### 12.4 Recurring WXBOT requests

- User-configurable automated/recurring WXBOT weather requests are an explicit requirement.
- Provide configurable request intervals and a clear enabled/disabled state.
- Reuse Classic's existing WXBOT request formatting, saved location/report/time settings, APRS message transport, and transmit safeguards.
- Do not create a second APRS transmitter or duplicate WXBOT message logic.
- Make the schedule visible and controllable from Home.
- Do not transmit when the radio/APRS connection is unavailable or the existing send path cannot safely send. Report skipped or failed requests clearly and avoid building an uncontrolled backlog.
- The current in-app scheduler runs only while the HTCommander process remains active; it does not run after the app is terminated. Android may delay it while the app is backgrounded. Do not claim guaranteed background delivery unless a platform scheduler is later implemented and verified.
- Manual WXBOT access and scheduled requests are distinct capabilities; the manual Home shortcut already present in the current implementation is not the scheduler.

### 12.5 Implementation order and scope

- Preserve all existing Comms/SSTV behavior, apart from the explicitly requested WAV/MP3 transmit extension above.
- Inspect the existing APRS composer, Winlink integration, WXBOT workflow, optional station-data sources, and send pipeline before implementation.
- Implement guided forms by extending/reusing the existing APRS workflow, not by creating a parallel messaging subsystem.
- Keep packet explanations short and plain-language, with raw packet and advanced details retained.
- Treat recurring WXBOT scheduling as a confirmed requirement, but implement it through the existing safe send pipeline.
- Do not add unrelated screens, duplicate integrations, speculative packet types, or broad redesigns.



## 13. Follow-up implementation recorded on this branch

Branch: `work/aprs-guided-messaging-decisions-2026-12-22`, based on the current Home/APRS implementation branch. This branch does not modify `main`.

Implemented in this follow-up:
- Added a guided APRS composer entry in the existing APRS menu and routed completed messages through the existing `SendAprsMessage` pipeline.
- Added guided message types for direct station messages, APRS-IS email through `EMAIL-2`, location/ETA updates, QST announcements, and the existing WXBOT request dialog.
- Added short check-in, on-the-way, signal-report, location-update, ETA, location-request, and assistance templates.
- Added opt-in checkboxes for only the data Classic currently exposes to this workflow: GPS/saved coordinates, GPS altitude/speed/heading, radio battery percentage, and current UTC time. Voltage and temperature are not exposed because no verified source is currently available in this path.
- Kept Winlink in its existing `WLNK` conversation and authentication workflow.
- Simplified packet explanations to short summaries while preserving raw packet and decoded details in the existing details view.
- Added configurable recurring WXBOT requests to Home, using the saved WXBOT settings and existing APRS send pipeline. Missed intervals do not create a backlog; requests older than five minutes are discarded if APRS was not ready to handle them.
- Added a regression test for the existing WXBOT request format and included it in CI.

Runtime limitation: recurring requests are driven by an in-app timer while the HTCommander process remains active. The schedule stops when the app is terminated, and Android may delay it while backgrounded. Guaranteed background scheduling is not claimed.

Verification status: source changes and test wiring have been committed to this branch. A successful Flutter analysis/test run is not claimed until GitHub Actions completes against the exact follow-up commit. Physical-radio behavior is not validated by software CI.


## 14. APRS message-type filtering

The combined **All APRS Messages** feed includes a horizontal, single-select category filter. The filter is a view-only convenience and does not change stored packets, conversations, or the existing packet-details workflow.

Categories:
- All
- Direct messages
- Weather
- Position reports
- Telemetry
- Status
- Other

A second compact source selector offers **Both**, **RF only**, and **Internet only**. The default is Both. The existing APRS-IS visibility preference remains authoritative, so Internet traffic is still hidden when the operator has disabled APRS-IS visibility in the existing menu. The established visual distinction between RF and Internet message bubbles is retained.

Classification uses the parsed APRS packet type, decoded weather fields, and the station callsign for WXBOT messages. WXBOT requests (messages addressed to WXBOT) and replies/reports (messages sent by WXBOT) are always classified as Weather, regardless of direction. Weather data takes precedence over position when a weather station includes both readings and coordinates in one packet. The existing dedicated Bulletins feed remains separate and unchanged.

Selecting a category can reveal that packet category even when the legacy Show All option is off. Focused station conversations retain their existing behavior. The source selector and category filter apply only to the combined All APRS Messages feed.

Focused unit tests cover packet categories, WXBOT requests/replies, and RF/APRS-IS source selection; they are included in CI.
