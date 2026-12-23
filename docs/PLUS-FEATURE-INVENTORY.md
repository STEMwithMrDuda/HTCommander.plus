# HTCommander.plus — Plus Feature Inventory & Product Requirements

**Purpose:** This is the canonical running record of the Plus interface's agreed product direction, requested features, implementation status, and safety/compatibility constraints. Update this file whenever a feature is agreed, materially changed, implemented, deferred, or explicitly rejected.

**Last updated:** 2026-12-22  
**Development branch:** `feature/vero-basic-interface`  
**Scope:** HTCommander.plus only. APRSdroid modernization is a separate project.

## Status key

- **Implemented (source-level):** Code is present, but may still need build, runtime, radio, or device validation.
- **Partial:** Some of the requested workflow exists; remaining parts are listed.
- **Planned / agreed:** User-approved requirement not yet implemented.
- **Investigating:** Needs protocol or hardware verification before implementation.
- **Deferred:** Deliberately postponed.
- **Rejected:** Explicitly ruled out; do not reintroduce without asking.

A source-level implementation is not proof of successful hardware behavior. Do not describe a feature as radio-verified unless it has actually been tested on the relevant radio.

---

## 1. Product architecture and principles

### 1.1 Plus and Classic modes
- Preserve the original HTCommander functionality.
- Provide two modes in the same app/backend:
  - **Plus:** VERO-inspired interface with the Home dashboard as the default landing screen and a separate A/B radio-control screen.
  - **Classic:** Original HTCommander interface and workflows.
- Plus uses the approved VERO HTML design inside Flutter WebView on supported platforms; do not rebuild that design from scratch in Flutter.
- Classic should remain unchanged by Plus-specific work.
- When Plus does not yet support a verified workflow, route to the existing Classic feature or clearly indicate that the action is unavailable. Never simulate a radio operation.
- Guard Plus controls by actual radio-model capabilities. Do not expose VERO-only controls on unsupported radios.
- Current Plus platform scope documented in README: Android, iOS, and macOS.

### 1.2 Engineering principles
- Reuse existing HTCommander services, models, events, and validated radio commands.
- Do not invent undocumented radio commands, byte encodings, or capabilities.
- Preserve upstream Apache-2.0 scope. The original Plus interface and independently authored Plus materials are covered separately by `PLUS-LICENSE`.
- Do not copy GPLv2 APRSdroid code into this project.
- Keep APRSdroid modernization separate from HTCommander.plus.
- Be RF-first and useful off-grid wherever possible; Internet features must be clearly identified.
- Distinguish implemented, source-verified, protocol-verified, and hardware-tested behavior.

## 2. Plus interface, appearance, and layout

### 2.1 Radio control UI
- **Implemented (source-level):** Approved VERO-inspired radio UI is the Plus foundation.
- **Implemented (source-level):** Stacked A/B radio display, live radio state, selected-VFO indication, and native bridge.
- **Implemented (source-level):** Direct VFO A tuning through the existing validated HTCommander workflow.
- **Implemented (source-level):** When APRS is assigned to B, its displayed frequency opens the keypad and can be changed by writing the actual APRS memory-channel record; the UI waits for the radio's channel-write acknowledgement/readback before the display changes.
- **Implemented (source-level; hardware validation pending):** General-purpose direct keypad tuning of VFO B uses the paired hidden slot 253, selects B in the same settings write, and restores the previous regular B memory when leaving free-tune. The slot pairing is inferred from the radio's reserved VFO channel-ID range and still requires physical confirmation.
- **Implemented (source-level):** Top A/B frequency visibility and channel selection behavior from the approved design.
- **Implemented (source-level):** Each stacked VFO card now owns its numeric MHz entry, keypad shortcut, tuning-step selector, and step-down/step-up controls; no separate tuning panel is required.
- **Implemented (source-level):** Squelch is placed directly above the A/B cards, with Scan beside Dual Watch.
- **Implemented (source-level):** The TX indicator distinguishes voice transmission on A from APRS packet operation on B when APRS mode is enabled.

### 2.2 Themes
The six Plus appearance presets are CSS-only and scoped to the Plus WebView; Classic uses a separate Flutter System / Light / Dark theme controller.
1. Traditional Amateur Radio
2. Time Circuits
3. Modern Tactical
4. Cyberpunk Radio
5. Industrial Hardware
6. Modern Spacecraft

### 2.3 Widget and page customization
- **Implemented (source-level):** Hide/restore widgets, move widgets between pages, reorder widgets, create/remove custom pages, and persist layouts locally.
- **Implemented (source-level):** Restore an individual page to its default layout.
- **Implemented (source-level):** Reset all Plus layouts to the original VERO defaults.
- Layout reset must not erase radio settings, channels, contacts, or messages.
- **Deferred:** Fine-grained sub-widgets, resizing, and multiple copies of the same widget.

### 2.4 Attribution
- Plus design/program attribution: **Nick Duda, N9ASE**.
- Public redistribution of covered Plus materials must retain the attribution required by `PLUS-LICENSE`.
- Private use does not require a public credit display.

## 3. Core radio operation

### 3.1 A/B operation
- Preserve normal A/B VFO and memory operation.
- Tap A or B to select that channel; do not add a dedicated A/B swap button.
- A/B frequency display remains readable and visible.
- Manual A/B selection takes priority over receive-follow behavior.
- **Implemented (source-level):** Loading saved channels into A or B.
- **Implemented (source-level):** Selecting B enables the radio's existing dual-channel mode when required.
- **Implemented (source-level):** APRS-on-B frequency editing writes the B-assigned APRS memory channel and relies on the radio's existing WRITE_RF_CH acknowledgement/readback.
- **Implemented (source-level; hardware validation pending):** General-purpose free-tune VFO B editing is now separate from APRS-on-B memory-frequency editing. The B free-tune path uses paired slot 253; see Section 4.16 for the inference and validation caveat.

### 3.2 Receive-follow / transmit selection
- **Implemented (source-level):** Optional TX-follows-last-received behavior, default hold time 0.5 seconds, configurable from 250 ms to 10 seconds.
- Manual A/B selection overrides receive-follow until the current reception ends.
- New reception during the hold period cancels restoration and follows the new receiving channel.
- Device switching/disposal must cancel timers and restore manual selection where possible.
- This behavior must never override the dedicated APRS/voice separation requirements in Section 4.

### 3.3 Power, scan, dual-watch, squelch
- **Implemented (source-level):** Per-VFO L/M/H selector based on verified channel power flags and existing WriteChannel workflow.
- **Implemented (source-level):** Scan and Dual Watch are adjacent on the main Radio screen; squelch is available above the stacked VFO cards.
- Nominal VERO labels: Low 8 W, Medium 25 W, High 50 W VHF / 40 W UHF.
- Power control is unavailable for free-tune slots without a loaded memory channel or fixed-power channels.
- **Implemented (source-level):** Dual-watch, scan, and squelch controls use existing WriteSettings serialization.
- Squelch range is 0–15.
- Existing dual-channel encodings are 0=off, 1=A, 2=B, 3=C; Plus exposes A/B only.

### 3.4 PTT and audio
- **Implemented (source-level):** Plus PTT uses pointer down/up/cancel/lost-pointer-capture and reuses the existing HTCommander microphone/audio pipeline.
- PTT is gated by connection and platform audio capability.
- **Implemented (source-level):** On physical radios, PTT checks the live selected-VFO setting, selects VFO A when B/C is selected, and waits for the radio's Settings readback before forwarding microphone PCM. The original selection is restored after the 500 ms audio drain, unless the user has deliberately selected another VFO.
- If the radio's selected-VFO setting is unavailable, A has no configured RX/TX frequency, A is transmit-disabled/assigned to APRS, or A selection cannot be confirmed, physical-radio PTT is not started. Internet pseudo-radio PTT is unchanged.
- PTT must release on disposal; no stuck-transmit state.
- Radio speaker volume (0–15) is distinct from app output volume/mute.
- Audio settings hand off to the existing Classic audio settings.
- Hardware validation remains outstanding.

### 3.5 FM broadcast radio
- **Implemented (source-level):** Plus shortcut opens the existing native FM radio dialog.
- FM controls are shown only when connected radio Info reports `supportRadio`.
- This is broadcast FM reception, not amateur VHF/UHF operation.

## 4. Dedicated APRS mode on Channel B — agreed design

This is a major agreed feature. The following requirements supersede any assumption that APRS is simply an ordinary memory named APRS.

### 4.1 Default APRS-on-B mode
- **Implemented (source-level, initial mode-control milestone):** When a connected radio has an APRS memory channel and A is not APRS, Plus automatically assigns that memory to B on first use. The preference and B-channel backup are persisted per radio MAC address. If APRS was already assigned to B before Plus enabled its mode, Plus normalizes the radio to dual-channel mode with voice A selected.
- **Implemented (source-level):** A small APRS ON/OFF control is available on the Radio page. Enabling uses an existing APRS memory; it never silently overwrites a channel. If none exists, Plus opens the Classic APRS tab, where the user can explicitly invoke APRS configuration and choose the memory slot.
- **Implemented (source-level):** A remains selected for voice operation when APRS is assigned to B. Plus blocks loading an APRS memory into A and blocks enabling APRS-on-B when A is already APRS.
- **Implemented (source-level):** Disabling restores the prior B channel index and dual-channel selection only if B still contains the APRS channel Plus assigned. If the user manually changes B, Plus discards the stale backup and leaves the manual choice alone.
- **Implemented (source-level):** If APRS was already on B before Plus had a backup, disabling moves B to A's voice channel rather than guessing at an unknown previous assignment.
- **Hardware validation pending:** The radio's accepted settings/readback and preservation of VFO-slot assignments must still be tested on the target radio.
- B's APRS presentation is visually distinct and remains identified as APRS.
- When APRS is disabled, B returns to the saved channel where that state is available; otherwise B safely mirrors A until the user chooses another memory.
- The UI reflects actual B channel state, not merely a local preference.

### 4.2 APRS radar appearance
- **Implemented (source-level, initial visual milestone):** Channel B has a restrained green radar treatment with concentric rings and a slow sweep animation when native state identifies the B memory as APRS.
- **Implemented (source-level):** Persistent APRS · B indicator at the top of the radio display.
- Reduced-motion preference disables the animation.
- **Implemented (source-level, initial mode milestone):** The ON/OFF preference and backup are persisted per radio, but the radar and APRS · B indicator continue to follow the actual accepted B channel named APRS. This avoids showing APRS mode when the radio has not actually assigned the APRS memory to B.
- Keep the radar subtle; frequency and radio state remain the focus. Do not use a map background for this mode.

### 4.3 User-configurable APRS frequency
- **Implemented (source-level):** When APRS is actually assigned to B, tapping its displayed frequency opens direct keypad entry; the existing tuning-step controls also adjust it.
- **Implemented (source-level):** A clearly visible **Set to default frequency** action appears on the APRS B card.
- **Implemented (source-level):** The default APRS frequency is configurable in the APRS page's APRS radio settings and is also saved when configuring an APRS channel. The initial regional default is selected from the device locale (US default 144.390 MHz).
- User may choose another frequency for a private/local APRS arrangement (for example, two stations communicating off the standard APRS frequency).
- Do not impose application-level legality restrictions or hard-code the standard frequency as the only permitted value. The user is responsible for their amateur-radio operating choices.
- The app must still validate that the radio can accept the requested frequency and report failures honestly.
- Keep the configured APRS frequency distinct from a confirmed live radio frequency. Never claim a tune succeeded until confirmed.

### 4.4 Dual-watch and receive arbitration
- **Implemented (source-level):** Enabling APRS on B assigns the APRS memory to B and enables the radio's dual-channel mode with A selected, allowing the radio's existing A/B receive-watch behavior. Whether the firmware alternates between both channels as expected remains a physical-radio validation item.
- **Implemented (source-level):** Hardware-TNC APRS transmission waits while live status positively identifies voice A receiving.
- **Implemented (source-level):** Incoming APRS RF frames are suppressed before APRS decode/history/ACK/notification side effects when live status positively identifies voice A receiving and APRS is assigned to B.
- When A is no longer active, APRS may resume if B and the radio are available.
- Confirm actual VERO dual-watch behavior and receiver limitations; dual-watch may alternate rather than receive simultaneously. Do not promise simultaneous independent receivers.
- If radio hardware/firmware cannot guarantee the requested arbitration, clearly report the limitation and implement the safest supported behavior.

### 4.5 Voice PTT versus APRS packet transmission
- Microphone PTT is always voice on A, never APRS on B.
- Recent APRS reception on B must never redirect voice PTT to B.
- Receive-follow must not override this separation.
- If A is unavailable or not in a valid voice-transmit state, block PTT; never fall back to APRS B.
- If user presses PTT while APRS is merely receiving, A voice operation should take priority, subject to verified radio capability.
- If APRS is actively transmitting a packet on B and PTT is pressed:
  - If a packet is queued but no fragment has been handed to the radio, voice PTT takes priority; the queued packet waits.
  - Once the first hardware-TNC fragment is handed to the radio, the frame is treated as non-interruptible. PTT is blocked until the complete frame is acknowledged.
  - The current UI reports that the APRS packet is transmitting when the user attempts PTT; no unsafe interrupt/abort promise is made.
  - A user-toggleable protection setting remains deferred until a real radio-level abort capability is verified.
  - Never allow simultaneous conflicting voice and packet transmissions.
- PTT always overrides APRS reception and any APRS receive activity when A is available.
- **Implemented (source-level):** APRS-on-B is held during voice PTT and while live radio status identifies voice A receiving; receive-side filtering occurs before APRS decode and side effects. Firmware timing and the actual receiver behavior remain hardware-validation items.
- **Source-level implementation now present:** Queued APRS hardware-TNC packets yield to voice PTT; a frame already handed to the radio completes before PTT is admitted. A-priority receive/transmit checks are also implemented at the hardware queue and APRS receive-handler boundaries.
- **Source-level implementation now present:** Physical-radio PTT selects VFO A and waits for the radio's settings readback before sending microphone PCM. VFO A remains pinned during the complete PCM run and 500 ms drain; the previous B/C selection is restored afterward unless the user deliberately changed it. The audio protocol itself has no VFO field, so the actual RF result still requires hardware verification.

### 4.6 APRS packet workflow
- APRS packets are transmitted only by the APRS packet workflow, never by microphone PTT.
- APRS send path must use the configured APRS B frequency and obey A-priority / PTT lockout.
- **Investigated:** The current APRS message outbox selects a radio by finding a saved channel named `APRS`, then dispatches `TransmitDataFrame` using that channel's ID. It does not currently verify that the APRS channel is assigned to VFO B or that B is the live packet-frequency source.
- **Investigated:** Automatic message ACKs independently dispatch `TransmitDataFrame` using the APRS channel ID. ACKs therefore need the same central arbitration/routing gate as user messages, WXBOT requests, and beacons; guarding only the message composer would be incomplete.
- **Investigated:** APRS receive classification and software-modem selection rely on channel-name/ID tags. For paired audio receive devices, the software modem refreshes the followed channel from the radio's current `HtStatus`; this is a single current-channel view, not proof of independent simultaneous A/B receive streams.
- **Investigated:** Software-modem packet transmission uses a radio-global clear-channel queue and holds queued PCM while receive audio or radio TX activity is detected. Existing cancellation is tag-based and can remove pending work, but does not provide a verified abort of PCM already handed to the radio.
- **Investigated:** The software beacon handler is a separate direct RF producer, alongside outbox messages and automatic ACKs. It also dispatches `TransmitDataFrame` using the APRS channel ID, so it must use the same arbitration authority.
- **Investigated:** Radio settings expose independent A/B channel assignments, and dual-watch status reports the currently active channel ID. Existing tests verify that receive highlighting follows either assigned VFO without changing selection.
- **Implementation distinction:** Upstream `VfoTune` / `tuneKeypadVfo()` was A-only. Plus now extends it with an explicit B target using paired hidden slot 253. APRS-on-B frequency editing remains separate and writes the actual APRS memory record with acknowledgement/readback, rather than using the free-tune path.
- **Investigated:** Hardware-TNC frames are fragmented for transport. If cancellation occurs after the first fragment is already in flight, the driver preserves the remaining fragments rather than dropping the tail of a partially sent AX.25 frame. Treat this as non-interruptible until the complete frame is acknowledged; do not claim that queue cancellation guarantees immediate RF abort.
- **Implemented (source-level):** The APRS handler uses the originating radio's live `Settings` and `HtStatus` snapshots to identify A reception. It preserves legacy APRS-on-A and APRSSat behavior and fails open when status is unknown; physical dual-watch timing still needs validation.
- **Implemented (source-level):** Structured APRS messages, automatic ACKs, WXBOT requests, and software beacons routed through the APRS memory channel reach the radio's hardware-TNC queue, where target channel identity is retained and the final fragment handoff enforces the voice-hold and A-receive gates.
- **Implemented (source-level):** The queue distinguishes queued from handed-to-radio frames. Queued APRS yields to PTT; once a fragment is in flight, the complete AX.25 frame is allowed to finish because no verified radio-level abort exists.
- **Implemented (source-level):** Incoming APRS RF frames are filtered before decode, history, message events, ACKs, and notifications when live status identifies A receiving and APRS is assigned to B. APRS-IS and historical paths remain separate.
- **Addressed at source level:** `Radio._syncPositionNotification` now defers registration until A/B channel assignment is known and suppresses the firmware position-change notification while APRS is assigned to B. This prevents firmware-originated position beacons from bypassing the app's A-priority/PTT arbitration in that mode. Outside APRS-on-B, the existing GPS/location-sharing registration behavior is preserved. Hardware verification is still required.
- **Producer-routing audit (2026-12-21):** Completed for the Plus single-radio product boundary. User messages and retries retain the selected radio's device ID and MAC identity, resolve that radio's APRS memory channel, and dispatch through its existing `TransmitDataFrame` path. Automatic RF ACKs use the device ID of the radio that received the message and that same radio's APRS channel. Manual and scheduled WXBOT requests reuse `SendAprsMessage` and therefore the same outbox/queue path; WXBOT does not have a parallel RF sender. Software beacons are a separate Classic/shared producer and use their configured preferred radio plus that radio's APRS channel; their legacy fallback behavior remains unchanged for Classic. Firmware-originated position beacons are suppressed when APRS is assigned to B because they bypass the app queue. Hardware-TNC transmission retains the explicit channel ID, and APRS-on-B falls back to hardware TNC rather than the A-only software AFSK path.
- **Intentional shared-backend boundary:** The native APRS handler does not require every APRS memory to be assigned to B, and WXBOT does not impose a B-only check. This is intentional: the same backend must preserve Classic APRS-on-A and APRSSat. Plus itself remains a single-radio UI/product; no multi-radio Plus selection or routing behavior is being added. The existing Plus mode assignment/readback path establishes APRS on B, while the shared radio queue applies B-specific arbitration when the live A/B assignment identifies APRS on B.
- **Validation boundary:** Existing focused tests cover outbox routing and radio identity, automatic ACK transmission on the receiving radio, APRS-on-B receive arbitration, firmware-beacon suppression decisions, and hardware-TNC queue ownership. These are source-level/unit-test guarantees, not physical-radio proof. Software-modem PCM already handed to the radio remains non-interruptible with the currently verified protocol.
- APRS reception must be suspended whenever A is actively receiving or transmitting, as required above.
- No silent Internet fallback when an RF-only action is requested.
- Ensure pending packets are handled safely when A becomes active or APRS mode is disabled.

## 5. APRS messaging, activity, map, and contacts

### 5.1 Plain-language APRS
- **Implemented (source-level):** Plus activity and message snapshots use decoded packet data and readable labels rather than requiring users to interpret raw packet syntax.
- Show sender, destination, message text, time/age, RF vs APRS-IS source, acknowledgement/rejection state where known, and path/gateway context.
- Explain station positions, weather reports, digipeaters, and iGates in plain language.
- Do not imply that an AX.25 path proves every listed hop retransmitted the packet.
- Message delivery is not simulated; use existing Classic APRS messaging workflow where Plus does not yet support an action.

### 5.2 APRS map
- **Implemented (source-level):** Map RF / Internet / Both filter with separate RF and APRS-IS station histories and persisted selection.
- **Implemented (source-level):** Station selection provides coordinates, source, message/weather context, copy coordinates, external Maps handoff, and editable message draft with coordinates.
- External navigation handoff only; no built-in turn-by-turn navigation.
- **Implemented (source-level):** Newer packet history cannot move a station marker backward in time; RF evidence is retained when older Internet history is processed.
- Map context actions should be available for selected APRS objects/stations where data supports them.
- Do not invent local event listings or speculative local RF frequency recommendations.

### 5.3 APRS contacts
- **Implemented (source-level):** Home contact snapshot from radio station data and Message action handing off to existing APRS conversation workflow.
- **Implemented (source-level):** Global APRS packet, APRS-IS, GPS, and cached-history subscriptions remain active when Plus opens without a connected radio; only radio-specific subscriptions are conditional on a selected radio. This keeps the no-radio Home dashboard populated from available APRS services. Radio GPS coordinates are cleared when the selected device changes so a disconnected radio's stale position is not presented as current.
- Preserve native contact/message handling rather than duplicating protocol logic.

## 6. APRS weather and WXBOT

### 6.1 Weather station observations
- **Implemented (source-level):** Actual received APRS weather packets populate the Plus weather view with station identity, report time/age, measurements, source, and position when available.
- Weather observations must be clearly distinguished from forecasts.
- **Implemented (source-level):** Home and APRS weather summaries filter ignored stations.
- **Implemented (source-level):** Ignore durations: 1 hour, 24 hours, 7 days, or until restored. Restore controls remain available after a station ages out of the current packet cache.
- **Implemented (source-level):** Ignored station's tiny weather reading can remain beside its map marker only while recent RF station evidence is present and the marker is in the selected map dataset.
- Ignore suppresses primary weather summaries, not all APRS activity/map visibility.
- Current map badge recent-RF threshold is 60 minutes; treat as an implementation threshold subject to field feedback.

### 6.2 WXBOT forecasts
- **Implemented (source-level):** Manual WXBOT forecast request and reply display. Manual requests select RF when an APRS radio/channel is available and not locked for another operation; otherwise they use APRS-IS when enabled and transmit-capable. They do not send on both links.
- **Implemented (source-level):** Optional automatic RF-only WXBOT requests, default OFF, interval options 30 minutes, 1 hour, 2 hours, or 4 hours.
- No immediate transmission on startup/restore; first automatic request occurs after the selected interval.
- Plus and Classic each keep the in-process scheduler alive while their respective interface is active. Requests are skipped when no usable RF APRS channel exists, transmit permission is disabled, the radio is locked by another operation, the saved location/settings are invalid, or a request is already pending.
- Manual RF requests now share the pending-request gate with automatic requests. The pending deadline is broker-shared between Plus and Classic so switching interfaces cannot immediately duplicate an outstanding request. A matching RF reply clears the pending state; a five-minute timeout releases the gate if no reply arrives. APRS-IS replies remain separately labelled and do not satisfy an RF request.
- **Implemented (source-level):** Shared request formatting and interval validation, with automated tests for supported intervals, invalid inputs, and generated WXBOT command text.
- The scheduler remains in-process: it is not a reliable Android background/closed-app scheduler. Do not promise delivery while the app is suspended or terminated.
- WXBOT is the chosen forecast/automated weather request solution.

### 6.3 NOAA weather radio — audio only
- **Implemented (source-level):** Plus Home weather card links to a seven-channel NOAA preset page: 162.400, 162.425, 162.450, 162.475, 162.500, 162.525, and 162.550 MHz.
- Uses the radio's native NOAA selector fields (noaaCh and wxMode) and reserved NOAA channel ID 254; it does not create or overwrite ordinary memory-channel records.
- Saves the current VFO A channel and dual-watch selection per radio before entering NOAA mode, and offers a stop action that restores the saved state.
- NOAA mode is treated as receive-only in Plus: microphone PTT, voice messaging, SSTV/audio file transmission, Morse live keying, and file transfer are blocked while VFO A is on the NOAA channel. APRS on the independent B channel remains governed by the existing APRS arbitration rules.
- The UI uses the live HT status channel ID (254+) to indicate active NOAA reception; the persisted weather-mode preference alone is not treated as proof that the tuner is on NOAA.
- **Hardware verification still required:** Confirm the zero-based noaaCh mapping and the firmware's channel-A 254 entry/restore behavior on a supported physical radio before calling this fully verified.
- NOAA use is ordinary **audio broadcast reception only**. No NOAA digital data, text, SAME decoding, NOAA/NWS text alerts, or NOAA alert integration.
- WXBOT, not NOAA, is used for APRS-based weather forecasts and requests.

## 7. Other Plus feature integrations

- **RepeaterBook:** Existing Classic integration remains the source of truth. Plus shortcut hands off to Classic radio tools; do not fabricate repeater results.
- **Channels:** Plus channel list is currently read-only with search and Load A / Load B actions. Editing/importing/organizing/group assignment remains in Classic.
- **SSTV:** Plus send shortcut reuses the existing Classic Comms picker/preview/encoder/transmit workflow. Received image browsing remains in Classic; full Plus receive-history integration is deferred.
- **FM broadcast:** See Section 3.5.
- **Audio controls:** See Section 3.4.
- **DTMF:** The Plus Radio screen opens the existing Classic Comms screen; the DTMF engine is available there, but the current shortcut opens generic Comms rather than selecting DTMF mode directly. Treat this as a partial handoff, not a one-tap DTMF workflow, until the mode handoff is verified or improved.
- **Repeater direct-range / Talk Around / Reverse (frequency choice awaiting user clarification):** The user wants to hear stations directly and transmit back on the same frequency to check simplex range before asking them to move to a duplex repeater channel. Do not implement until the exact frequency is confirmed: the repeater output (the radio's normal RX frequency) or the repeater input (the radio's normal TX frequency). The radio channel model carries a talkAround flag and Classic's channel editor exposes it; available manual material describes that flag as transmitting on the channel's RX frequency, which corresponds to the repeater output. That may not match a request to use the repeater input. Reuse existing channel-write/readback only if its semantics match the user's answer; otherwise inspect the protocol and use a verified supported method. No new radio command may be invented.
- **Meshtastic:** **Deferred / back burner.** Reconsider only if a suitable official implementation can be reused under licensing terms compatible with the project's distribution goals. If not, Meshtastic is omitted from Plus. Do not write a new PhoneAPI, BLE transport, protocol stack, or clone as a workaround. See [Meshtastic Integration](MESHTASTIC_INTEGRATION.md) for the explicit stop condition.
- **Meshtastic:** **Deferred / back burner.** Reconsider only if a suitable official implementation can be reused under licensing terms compatible with the project's distribution goals. If not, Meshtastic is omitted from Plus. Do not write a new PhoneAPI, BLE transport, protocol stack, or clone as a workaround. See [Meshtastic Integration](MESHTASTIC_INTEGRATION.md) for the explicit stop condition.
- **NOAA:** Audio-only saved channel group as described in Section 6.3.

### 7.1 APRS position source selection
- **Already implemented in upstream HTCommander (reused unchanged by Plus):** The License settings provide an explicit choice between the radio/serial GPS source, phone location, and a manually selected map position.
- Manual and phone location override the serial GPS input; selecting the GPS source clears the override so the live GPS source can take over.
- The software beacon handler consumes the shared `GpsData` fix and falls back to a connected radio's reported `Position` when no app GPS fix is available.
- Manual coordinates are persisted and are not silently overwritten by phone GPS. No Plus-specific reimplementation is needed unless a future UX change is requested.
- A radio-reported position is not proof that every supported radio contains an onboard GPS receiver.

### 7.2 Deferred future enhancement — Android lock-screen radio display
- **Deferred:** A persistent Android notification/lock-screen head-unit view showing VFO A and B frequencies, active VFO, and channel names where available.
- It should update from radio-reported settings/status changes, including channel changes made with the radio microphone, and open the app when tapped.
- Revisit only after the core Plus experience is working. Reliable implementation likely requires moving Bluetooth Classic connection ownership out of the Activity lifecycle into an Android connected-device foreground service; a persistent notification alone is insufficient.
- Respect Android notification permission and lock-screen privacy settings. Do not promise visibility or background connectivity when the OS/user has disabled them.
- This is an optional upgrade and must not delay core radio operation or compromise connection stability.

## 8. Explicitly rejected or out of scope

- NOAA/NWS text-alert integration, NOAA digital messaging, and NOAA alert decoding — **rejected**.
- Built-in turn-by-turn navigation — **out of scope**; use external Maps handoff.
- A dedicated A/B swap button — **rejected**; tap the A or B display to select it.
- Fake radio operations, fabricated repeater results, simulated APRS delivery, or unsupported controls — **rejected**.
- APRSdroid code or architecture merged into HTCommander.plus — **out of scope**.
- Local event feature and speculative local RF-frequency recommendations — **rejected/deferred**.
- Do not revive previously rejected complexity without explicitly asking the user.

## 9. Validation and release discipline

Before marking radio behavior complete:
1. Inspect the existing HTCommander workflow and protocol model.
2. Confirm the command and data semantics from source/protocol evidence.
3. Implement without changing Classic behavior.
4. Run available formatting, static checks, and tests.
5. Build the relevant platform when possible.
6. Test with the actual target radio for tuning, dual-watch, voice PTT, APRS TX/RX arbitration, and recovery after interruption.
7. Record exactly which validation steps passed and which remain outstanding.

At the time this inventory was created, source-level features described above have not all been revalidated in a full build or on physical hardware. Never claim physical-radio validation without a recorded test.

**Previous successful automated validation (2026-12-21, commit `6a5738e`):** GitHub Actions run [50861726652](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50861726652) passed Flutter static analysis and the complete Flutter test suite (2,261 tests). A later run on commit `f79aede` failed during analysis because an unused local variable was treated as a warning; the variable was removed in commit `2986db9`, and rerun [50909737957](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50909737957) was in progress when this note was updated. The earlier successful run is not evidence that the later NOAA changes pass. Android package and phone-only smoke checks are still outstanding. No physical VR-N7500 validation is claimed.

## 9.1 APRS-on-B implementation audit (2026-12-21)

A focused source audit identified the following integration constraints. These are implementation findings, not hardware-test results:

- The Plus radio snapshot resolves A and B independently from `RadioSettings.channelA/channelB`, the channel list, and VFO channel slots. It marks the radar active from the actual resolved B channel name. The first dedicated mode-control milestone now persists an enabled preference and previous B assignment per radio MAC, auto-assigns an existing APRS memory to B on first use, and provides a guarded ON/OFF control. The display still deliberately follows the accepted live B assignment rather than trusting the preference alone.
- The existing APRS sender targets the APRS memory-channel ID rather than a VFO number. `AprsTab` discovers a connected radio by finding a saved channel named exactly `APRS` (or an APRS satellite lock), then dispatches the existing `SendAprsMessage` workflow. When that APRS memory is assigned to B, the hardware-TNC transport retains its channel identity and applies the APRS-on-B receive/PTT arbitration described below. The sender still does not independently require that the APRS memory be assigned to B; producer-level mode enforcement remains a verification item.
- APRS channel discovery still scans the saved channel list rather than requiring B assignment. The Plus UI separately identifies APRS-on-B from the live B memory record, while the native hardware-TNC queue uses the explicit APRS channel ID and applies B-specific arbitration when the live A/B assignment is known. This source-level arrangement still needs verification against the radio firmware and all APRS producers.
- Existing voice PTT and software-modem safeguards identify whether VFO A is named APRS. This is intentional for the existing AFSK/audio path, which transmits via A. With APRS moved to B, voice PTT must remain associated with A; however, A-priority receive arbitration and APRS packet-TX protection are separate requirements and are not implemented by that existing A-only check.
- `AprsFrameEventArgs` currently carries parsed APRS/AX.25 packet data, fragment and historical status, but no explicit receiving radio/VFO identity. Therefore Plus cannot safely infer from an APRS frame alone that it arrived on B, nor distinguish B reception from another source solely using this event payload.
- The current radio receive snapshot uses `HtStatus` and `RadioSettings` to derive the displayed/receiving VFO. That can support UI indication, but the exact semantics and timing must be verified against the VERO dual-watch firmware before using it as a hard receive gate.
- `WriteSettings` supports changing channelA/channelB indexes and dual-channel mode. This is a candidate for assigning a pre-existing APRS memory to B, but it does not itself create a channel, tune a free VFO, or prove the radio accepted the requested configuration.
- The upstream `VfoTune` helper remains A-oriented. Plus now has a separate B free-tune path that writes inferred paired hidden slot 253 and selects B, plus a distinct APRS-B memory-frequency editor using confirmed `WriteChannel` acknowledgement/readback. Slot 253's pairing is inferred from the reserved VFO range and remains subject to physical firmware validation; keep these two tuning paths separate.
- The WXBOT automatic scheduler checks for an available APRS radio and general radio lock, then submits RF-only traffic through the existing `SendAprsMessage`/`TransmitDataFrame` path. It does not independently verify that the APRS memory is assigned to B or inspect A receive state; queued APRS-on-B frames are instead held at the radio's hardware-TNC queue boundary during voice PTT and positively identified A reception. Producer-level APRS/B assignment remains a verification item, especially for multi-radio and legacy APRS-on-A configurations.

- The native `AprsHandler` accepts incoming APRS frames only when the decoded fragment is tagged with channel name `APRS` (or the APRS-satellite lock usage). It builds message acknowledgements using that channel's memory-channel ID. This means a B-mode implementation can potentially reuse the existing channel-ID transport without inventing a new RF protocol, provided the APRS memory is genuinely assigned to B and the radio/native stack reports the correct active channel.
- The software modem already has separate general and APRS AFSK modem pipelines. Incoming PCM is routed to the APRS modem when its channel tag is `APRS`; otherwise it goes to the general modem. Outgoing TNC fragments are routed to the APRS modem by their `APRS` channel name or matching APRS channel ID. This is a useful foundation: the modem does not fundamentally require APRS to be VFO A, but the selected channel identity must be correct.
- Software-modem channel access is radio-global. In addition to receive/TX sensing, its queue now observes the explicit voice-transmit hold: queued packets wait, and a packet finishing encoding during voice ownership is held until the hold is released. This is source-level voice priority, not active-packet preemption; PCM already dispatched to the radio cannot be reliably aborted.
- APRS handler frame processing receives the originating radio device ID and the channel-tagged `TncDataFragment`; acknowledgements are sent back through the same radio and APRS channel ID. The event's missing VFO field is therefore less limiting than initially suspected for normal radio-originated software-modem frames: the fragment's channel name/ID can identify the channel, assuming the upstream radio status tags it accurately. The public `AprsFrameEventArgs` still omits that source metadata for downstream UI consumers.

**Implementation consequence (updated 2026-12-21):** APRS-on-B frequency editing, hardware-TNC queue arbitration, A-receive suppression before APRS side effects, firmware-position-beacon suppression, physical PTT's confirmed VFO-A selection, and software-modem queue awareness of voice PTT are present at source level. Remaining work is to verify APRS mode/B assignment at every producer and validate dual-watch, PTT, and transmit timing on hardware. Neither an in-flight hardware-TNC frame nor PCM already handed to the radio can be promised interruptible.


## 9.2 Ordered pre-hardware completion tasks

**Purpose:** This is the execution order for completing the Plus application before its first connection to the physical VR-N7500. Complete these tasks in sequence. A task may expose work that must be fixed before proceeding; do not skip ahead and mark it complete on assumption. Plus is a single-radio experience; retain multi-radio functionality in Classic.

### Task 1 — Finish the APRS-on-B producer-routing audit

**Status: Completed — source audit**

- Traced user messages/retries, automatic RF acknowledgements, manual and scheduled WXBOT requests, software beacons, and firmware-originated position notifications.
- Confirmed user messages retain the intended radio identity (device ID plus MAC where available), resolve that radio's APRS memory channel, and dispatch through the existing sender and radio/TNC queue.
- Confirmed automatic ACKs dispatch through the radio that received the message and use that radio's APRS channel.
- Confirmed WXBOT reuses the existing APRS message sender; it does not create a separate RF transport.
- Confirmed software beacons are a separate Classic/shared producer. Their configured-radio and fallback behavior remains unchanged so Classic multi-radio operation is preserved.
- Confirmed firmware-originated position beacons are suppressed in APRS-on-B mode because they bypass the app's arbitration queue.
- Confirmed APRS-on-B uses the hardware TNC rather than the A-only software AFSK route, and that the queue retains the explicit APRS channel ID.
- Preserved APRS-on-A and APRSSat. The shared native backend intentionally does not impose a universal B-assignment requirement because Classic still supports those modes.
- **Product boundary clarified:** Plus remains a single-radio experience. Multi-radio behavior remains in Classic; this audit does not add multi-radio controls or routing to Plus.
- Reused the existing APRS sender and radio/TNC queue. No parallel transport was introduced.

**Completion evidence:** Source paths and producer destinations were inspected. Existing focused tests cover outbox radio identity/channel dispatch, automatic ACK routing, APRS-on-B arbitration, firmware-beacon suppression, and TNC queue ownership. Physical-radio timing and firmware acceptance remain for the later hardware-test stage.

### Task 2 — Close APRS arbitration and regression-test gaps

- **Implemented in source/tests:** Added hardware-TNC queue regression tests proving that a fresh APRS-on-B frame remains queued during voice PTT hold and is handed off after PTT release, and that APRS work waits while B is receiving and resumes after the channel becomes idle.
- Existing coverage continues to verify queued APRS-on-B waits during A reception and resumes on the idle status transition, and that an already-started multi-fragment APRS frame retains its PTT interlock across fragment-acknowledgement gaps.
- Existing arbitration tests preserve APRS-on-A and APRSSat behavior, APRS receive suppression during voice A reception/PTT hold, and suppression of firmware position beacons in APRS-on-B mode.
- Task 1's producer audit confirms user messages, automatic ACKs, WXBOT requests and software beacons use the shared hardware-TNC queue for APRS-on-B. Firmware-originated position beacons are suppressed because they bypass that queue.
- **Product boundary:** Plus remains single-radio. No Plus multi-radio controls or isolation requirement are added; Classic multi-radio behavior remains unchanged.
- Preserve the distinction between queued work and a frame/PCM burst already handed to the radio. A started hardware-TNC frame is not treated as interruptible because no verified radio-level abort exists.
- **Not claimed:** Physical-radio arbitration timing and firmware acceptance remain unverified. The full Flutter CI suite subsequently passed on commit `514e2e4d4d0c2d570c16e9156eeda68fad655958` (Task 4 evidence below).

**Execution evidence:** The complete Flutter suite passed on commit `514e2e4d4d0c2d570c16e9156eeda68fad655958` in CI run [50965324103](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50965324103): 2,339 passed, 5 skipped. This run includes the later APRS arbitration tests; physical-radio timing and firmware acceptance remain unverified.

### Task 3 — Complete weather/WXBOT lifecycle tests

- Added shared, testable WXBOT lifecycle decisions in `src/lib/aprs/wxbot_request.dart` and wired the APRS tab to use them for the five-minute pending deadline, automatic-send prerequisites, and matching RF-reply recognition.
- Added regression tests for the common pending gate and its five-minute expiry. Manual requests check the same pending state before opening the dialog and again after it closes; automatic requests refuse to start while that state is pending. The persisted `WxBotPendingUntil` broker value is the shared state consumed by the APRS tab used by Plus and Classic.
- Added tests for automatic-request skip conditions: disabled scheduler, already-pending request, blank/invalid location, no APRS radio, transmit permission disabled, and radio locked for another use. Invalid time/report indexes remain covered by the request-builder tests.
- Added reply-matching tests proving that only an incoming RF WXBOT message addressed to the local callsign clears the gate; APRS-IS copies, outgoing messages, unrelated senders/addressees, and missing local callsign do not.
- Automatic requests remain RF-only. Manual requests retain RF-first behavior with APRS-IS used only when no usable RF path exists. No background service was introduced; the periodic scheduler remains in-process and timer-based.
- **Execution evidence:** The complete Flutter suite passed on commit `514e2e4d4d0c2d570c16e9156eeda68fad655958` in CI run [50965324103](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50965324103): 2,339 passed, 5 skipped.

**Completion evidence:** The lifecycle decision paths and listed regression cases are covered in automated tests and were executed by the successful full-suite CI run above.

**Pre-Task 4 product and wiring audit (2026-12-21):** Reviewed the current Plus WebView UI, its native bridge, radio/APRS/WXBOT state wiring, Home/Radio/APRS/Weather/Channels/Explore/Settings surfaces, and the Plus-versus-Classic boundaries against the agreed requirements. This was a source/product review, not a replacement for Task 4 CI or Task 6 phone runtime checks.

- **Resolved by current widget-tree inspection — Plus WXBOT scheduler ownership:** When `_veroBasicMode` is true, `main.dart` builds `VeroBasicView` instead of the Classic tab tree. The only `AprsTab` construction in `main.dart` is the Classic APRS tab factory; it is not mounted offstage alongside Plus. Therefore the Classic `AprsTab` WXBOT timer is not active in Plus mode, and `VeroBasicView` is the sole Plus scheduler using its selected `widget.deviceId`. Keep the separate snapshot-producer gap open: Plus currently subscribes to `PlusAprsSnapshot`, but that snapshot is published by `AprsTab`, which is not mounted in Plus mode.
- **Fixed — pre-existing APRS-on-B state:** If the APRS memory was already assigned to B before Plus enabled APRS mode, the old path could leave dual-channel mode off or leave B selected. Plus now enables dual-channel mode with voice A selected in that case; a focused helper test covers the selection decision. Execution is pending Task 4 CI.
- **Fixed — DTMF handoff:** The Radio screen's DTMF button was being disabled by leftover prototype cleanup even though it already had a valid handoff to Classic Comms. Restored the handoff to the existing DTMF workflow.
- **Clarified — uplink monitoring:** The Plus UI exposed a disabled toggle with no native bridge action. It now states plainly that uplink monitoring is not currently available in Plus; no unsupported radio command is sent.
- **Removed — inert setting:** Removed the emergency-template confirmation checkbox because Plus has no corresponding emergency-template transmit workflow and the setting was not connected to any behavior.
- **Validation boundary:** No full test suite, static analysis, Android build, or device smoke test was run as part of this review. Those checks remain in Tasks 4–6. No physical-radio behavior was tested.

### Task 4 — Run and obtain a fully green CI workflow

**Status: Completed on source commit `801d580c88aaef2ccd3b24e725df83ebe929e5b7`.** Post-merge confirmation on the feature branch is also running.

- Flutter CI push run [51226737686](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51226737686) and PR run [51226741035](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51226741035) both passed on the exact source commit `801d580c88aaef2ccd3b24e725df83ebe929e5b7`. The full-suite log reports **2,401 tests passed and 5 skipped**.
- Legacy CI run [51226741068](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51226741068) passed analysis, localization parity, and its targeted unit tests. Its analyzer now uses `--no-fatal-infos` to match the main Flutter workflow; existing info-level lints were not mass-cleaned as unrelated work.
- Android Debug APK run [51226737775](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51226737775) passed dependency resolution, APK build, and artifact upload.
- The completed integration PR #16 was merged into `feature/vero-basic-interface` as merge commit `1a0dabc31f310de72b0eb08ad801eb696801cd61`. `main` was not changed.
- Post-merge Flutter CI run [51228236727](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51228236727) and Android build run [51228236409](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51228236409) are running against that merge commit; record their final outcomes when complete.

**Completion evidence:** The complete Flutter suite, analyzer, localization parity, targeted CI tests, Android debug build, and artifact upload all passed on the exact integrated source commit. The post-merge runs are a final branch-level confirmation, not a substitute for phone or radio testing.

### Task 5 — Verify and retain the Android debug APK artifact

**Status: Completed — verified APK artifact available.**

- Successful workflow: [Android Debug APK run 51226737775](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51226737775), built from source commit `801d580c88aaef2ccd3b24e725df83ebe929e5b7`.
- Artifact: `htcommander-plus-android-debug`, ID `17618609105`, ZIP size **113,195,747 bytes**, SHA-256 `c3ba73d127e1460dd41341920cc8c05b4072740e026f6bccd1e3457eb61eaa3d`. It expires **2026-12-30 02:26 UTC**.
- The ZIP was downloaded and inspected. It contains `app-debug.apk`, **200,792,545 bytes**, SHA-256 `7e4e464c16469455c3a326f4187b8498d369fe030c812d9d5699552fdd3eb700`.
- This is a debug-signed test build using the existing application ID. If Android reports a signature mismatch with an existing installation, uninstalling the previous app may be required; that clears its local app data. Back up anything important first.
- This is packaging evidence only; it does not prove phone runtime behavior or radio compatibility.

**Completion evidence:** The APK artifact is accessible from the successful workflow run and its contents and hashes were verified after download.

### Task 6 — Install and smoke-test the APK on the Android phone without a radio

**Status: Pending user phone smoke test. Do not mark complete from CI alone.**

- The user previously installed APK run 51065351632 and reported that the app launched in Plus mode but the Plus content area was blank. This remains an unresolved phone-runtime finding until retested.
- A targeted Android WebView Hybrid Composition change is included in the current integrated source and in the APK from run 51226737775. It addresses the reported rendering symptom, but the fix is **not confirmed** until the user verifies the new APK on their phone.
- Perform a clean install, first launch, and permission-prompt check.
- Confirm Plus/Home renders rather than showing a blank content area; navigate through Home, Radio, APRS, and Weather.
- Check available APRS/history dashboard data, map/station selection, guided message handoffs, filter controls, RepeaterBook/SSTV/FM/audio/settings handoffs, and available page/widget customization.
- Confirm unavailable radio operations are clearly disabled or handed off to Classic rather than pretending to succeed.
- Do not pair or connect the VR-N7500 during this task.

**Completion evidence:** The app installs, launches, and completes the phone-only smoke checks; record the Android version/device and any defects found.

**Outstanding launcher artwork:** The exact previously approved icon artwork was not available in the repository or accessible conversation/Library files. The existing launcher icon has intentionally been retained rather than substituting different artwork. Supply/retrieve that exact asset before considering the icon request complete.

### Task 7 — Record final evidence and approve the hardware-test handoff

**Status: Pending Task 6 phone smoke test.**

- The CI, source commit, merge commit, and APK artifact evidence are recorded above.
- Resolve or explicitly record every remaining phone-only defect, especially the previously reported blank Plus content area.
- Confirm Section 9.3 contains the physical-radio test sequence and that no radio-dependent behavior has been incorrectly marked as passed.
- Only after Task 6 is complete, declare the app ready to connect to the VR-N7500.

**Completion evidence:** This document contains the evidence for Tasks 1–6 and an explicit hardware-test handoff decision.

**Pre-hardware exit condition:** Tasks 1–7 are complete; current CI is green, the Android debug APK is built and retained, and it installs and launches on the phone without a radio. This establishes readiness to begin the separate physical-radio test sequence in Section 9.3; it does not claim radio compatibility or successful RF operation.

## 9.3 Implemented features awaiting physical-radio testing

These items have been reviewed in source and have supporting automated tests where practical. They are not unfinished implementation tasks for the pre-hardware milestone; they are the work to verify once the app is installed and connected to the actual radio.

1. **Home dashboard and radio-fed data.** Verify the dashboard receives current radio/GPS information, APRS activity and weather, and clears stale radio-derived data when disconnecting or switching radios. Its source implementation and no-radio cached-history test are present; actual radio-fed behavior belongs in hardware testing.
2. **A/B radio controls and channel tuning.** Verify selecting A/B, direct keypad entry, step tuning, channel Load A/Load B, selected-VFO state, power controls, scan, dual-watch, receive-follow, and restoration of the previous regular B memory. The paired hidden B VFO slot 253 is inferred from the reserved channel range and specifically needs firmware confirmation.
3. **PTT and radio audio.** Verify physical microphone capture and transmit, PTT press/release/cancel, receive audio, speaker/software volume, selection of VFO A before voice PCM, the 500 ms audio drain, restoration of the previous VFO, and safe behavior when APRS is queued or already transmitting. Source code reuses HTCommander's existing Comms/RadioAudio pipeline; automated audio, microphone, and arbitration tests already exist.
4. **APRS-on-B operation.** Verify the radio accepts the APRS memory assignment to B and its frequency edits; test actual RF send/receive, acknowledgements, beacons and WXBOT traffic, dual-watch A/B receive behavior, voice-A priority, queued packet release, and the conservative completion of an already-started hardware-TNC frame. Also verify legacy APRS-on-A and APRSSat are unaffected. This remains the most important hardware-dependent integration test.
5. **NOAA Weather Radio listening.** Verify the seven displayed channel numbers map to the correct native NOAA channel frequencies, the radio enters its built-in weather receiver, audio is received, the stop action restores the prior A channel and dual-watch state, and all Plus transmit entry points remain blocked while NOAA is active. The Plus page, native settings write/restore path, receive-only guards, and settings serialization tests are present. Firmware channel mapping and reception have not been proven without the radio.
6. **Radio connection and recovery.** Verify Bluetooth connection, disconnect/reconnect, settings/channel readback, app recovery after radio loss, and switching between radios. No source-level test can establish the actual VR-N7500's firmware response or Bluetooth behavior.
7. **Radio-dependent feature handoffs.** Verify SSTV transmission/receive workflows, FM broadcast receiver controls where supported, and any other feature that requires the radio to be connected. RepeaterBook and other Internet-only handoffs can be checked during the phone-only smoke test and do not need to block hardware testing.

**Do not mark these hardware items complete until tested on the user's actual supported radio.** The pre-hardware exit condition does not claim radio compatibility or successful RF operation.

## 9.4 Program-wide HTCommander.plus functionality audit — in progress (2026-12-21)

**Scope correction:** This is a complete audit of the entire HTCommander.plus application—not just the Plus interface, the seven pre-hardware tasks, or the features recently reviewed. It includes both Plus and the full Classic application in this repository: every tab, screen, menu, dialog, control, radio command, background service, integration, persistence path, and cross-feature interaction. Classic-only features must be audited in their own right, not merely assumed correct because Plus can open them. It is separate from Task 4 CI. Source inspection, automated tests, phone-only runtime checks, and physical-radio checks must remain separately labeled.


### Full-application coverage still required

The first table below is only an initial Plus-surface trace. It does **not** complete the newly clarified full-application scope. The audit must separately inventory and trace all Classic areas, including at minimum:

- Radio panel, radio connection/switching, radio information, all settings dialogs, channel/group management, channel import/export/share, regions, memory programming, firmware update, and device-specific capability paths.
- Comms: Chat, Speak, PTT, Morse, Morse Key, DTMF, SSTV receive/send/history, audio file send/receive, recording, file transfer/YAPP, audio relay, and all platform-specific audio paths.
- APRS: RF and APRS-IS transports, messages/conversations, ACK/retry/outbox, beacons, APRS configuration, paths/digipeaters, satellite APRS, weather, WXBOT, contacts, maps, filters/history, notifications, and all producer/arbitration paths.
- Map, Satellite tracking/Doppler, GPS and location-source selection, NOAA weather, FM broadcast, Audio, Contacts, Mail/Winlink, Terminal, BBS, Torrent, Packets, Debug, EchoLink, AllStarLink, MeshCore, RepeaterBook, and other enabled integrations.
- App-level menus, permissions, credential storage, notifications, update flow, logging/crash handling, hosted/web behavior, platform support, app lifecycle, reconnect/disconnect, offline/error behavior, and data migrations.

For every Classic feature, record whether it is available on the target platforms, whether it is gated by settings/credentials/radio capabilities, and whether Plus-specific changes have affected it. Preserve the upstream/Classic implementation unless a demonstrated defect or agreed Plus requirement justifies a change.

### Initial source-trace findings (not a completion report)

| Area | Source-level finding | Audit status |
|---|---|---|
| Home | APRS weather reports, station positions, contacts, GPS and radio telemetry have independent Plus-side data paths. However, the activity/message/WXBOT forecast snapshot is published only by Classic AprsTab. Plus mode replaces the Classic tab tree, so that snapshot has no live producer while Plus is active and can remain stale. | Confirmed live-data gap; needs a shared or Plus-side snapshot producer |
| Radio | A/B selection, tuning, dual-watch, scan, squelch, power, PTT and audio controls have native bridge handlers using existing radio services. The selected radio is represented by the Plus view's deviceId; no Plus multi-radio selector is intended. Two source-level UI mismatches were found: free-tune VFO records are published with an apparent Low power state although the setPower handler only accepts regular channel-table records; and frequency display/input formatting is fixed to three decimals even though the UI offers a 6.25 kHz step, which can round away the exact tuned frequency. | Confirmed UI/control gaps; fix and add focused tests |
| Radio — Talk Around | The native channel model has a talkAround flag; the existing Classic channel editor reads/writes it through WriteChannel. The Plus radio screen has no active Talk Around toggle. The old HTML toggleUplink() helper only changes local text/toasts and is not a native radio operation. | Confirmed Plus gap; implementation and firmware verification required |
| APRS | Plus displays native APRS packet/activity/weather snapshots and hands message composition/history and advanced tools to the existing APRS tab. APRS-on-B has its own mode, tuning, arbitration and voice-separation implementation. | Partial audit; continue through all APRS producers, user flows and delegated screens |
| Weather | NOAA selection is gated by reported radio capability and uses native settings writes plus a saved-state restore path. NOAA is receive-only in Plus. WXBOT automation reuses the APRS sender and is RF-only for unattended requests. | Partial audit; audio and firmware mapping require device validation |
| Channels | The active Plus channel library is a read-only view of actual radio memories with search and Load A / Load B. Channel creation, editing, importing and group organization are delegated to Classic. Old browser-local prototype functions for adding sample channels are not the active channel-library workflow. | Partial audit; verify every handoff and channel assignment edge case |
| RepeaterBook | Plus opens the existing native RepeaterBook dialog, passing the selected radio, channel list, location and saved API token. The dialog stages assignments before writing. | Partial audit; verify token errors, location fallback, frequency filtering and staged-write behavior |
| Messages | Plus opens the existing APRS Messenger for composing, delivery routing, acknowledgements and message history; the Plus page itself does not claim to transmit or mark delivery. | Partial audit; verify prefill, policy handoff and lifecycle |
| Explore / SSTV | The active Plus send action hands off to the existing Comms SSTV picker/encoder/transmit workflow. The old WebView SSTV receive/gallery prototype is not the production receive path; receiving/history remain in Classic Comms. | Partial audit; verify the native handoff and transmit guards |
| Explore / satellite | Plus opens the existing Classic Satellite tools; Plus does not claim live satellite guidance itself. | Partial audit; verify tab selection and capability boundaries |
| Settings | Theme, compact A/B strip, tuning step and TX-follow preferences are stored locally by the WebView; radio/advanced settings and connection management are delegated to Classic. The displayed default-power selector is disabled and is not an active setting. A startup assignment resets the visible TX-follow hold selector to 0.5 seconds after the saved value is restored, while the internal hold duration remains saved; this can make the displayed value disagree with actual behavior. | Confirmed UI persistence mismatch; fix and add focused coverage |
| DTMF | The Plus Radio shortcut opens Classic Comms and explicitly requests DTMF mode through the native broker handoff. | Source-level handoff implemented; phone-only verification pending |
| Meshtastic | Plus integration remains explicitly deferred pending official-code reuse and license review. | Deferred by decision |


### Additional confirmed source-level gaps from the first pass

- **APRS snapshot producer is absent in Plus mode:** the existing Classic AprsTab is the only source publisher for PlusAprsSnapshot (recent activity, messages and WXBOT forecast cards). Main switches from the Classic tab tree to VeroBasicView for Plus, so AprsTab is not mounted to refresh that snapshot. VeroBasicView independently handles weather observations and station positions, but its AprsFrame/AprsPacketList callbacks do not rebuild the message/activity/forecast snapshot. This means Plus can show stale cached APRS activity/messages/forecasts while live APRS packets continue arriving. Reuse the existing snapshot logic or extract it into a shared producer rather than maintaining two divergent implementations.
- **Frequency precision — source fix committed 2026-12-22:** The Plus frequency formatter now retains up to five decimal places while trimming unnecessary trailing zeros (minimum three), and is used for VFO, editable, channel-library, and APRS default-frequency displays. This preserves the 0.00625 MHz step (6.25 kHz) rather than rounding it away at three decimals. A static asset regression assertion was added. The change awaits CI and device confirmation.
- **TX-follow hold selector — source re-audit 2026-12-22:** The current HTML restores the saved duration into `holdSeconds` and the selector during startup, and the native `setFollow` command is sent afterward using that restored value. No later unconditional selector reset exists in the current source. The previously documented mismatch is no longer reproducible in the current code and is marked resolved by source inspection; saved-setting behavior still merits a device check.
- **Free-tune power control — source re-audit 2026-12-22:** Current native snapshots report null power for a missing VFO memory channel; the Plus wrapper disables the selector and displays that power requires a loaded memory channel. The native `setPower` bridge also rejects a missing channel record with a clear message. The previously recorded editable-Low mismatch is no longer present in current source. Physical-radio behavior remains unverified.
- **NOAA restore transaction:** leaving NOAA removes the saved per-radio restore record before the WriteSettings command has been confirmed by radio readback. If the write is rejected or the connection drops, the app may lose the saved normal A-channel/dual-watch state. The success toast is also shown immediately after dispatch, not after confirmed readback. Retain the restore record until the restored settings are observed and distinguish “requested” from “confirmed.”
- **Layout customization registry gaps:** the customization script's default-page registry omits the built-in Messages page even though it is a visible page and has a registered message-inbox widget. Consequently Messages is absent from widget destination selectors and Reset this page does nothing when invoked there. The registry also omits visible Home contacts, APRS map, and APRS radio-settings cards, so those cards cannot be independently hidden/moved/reordered. Reconcile the registry with every active built-in page and intended widget.
- **Classic handoff availability:** the Plus handoff selects a Classic tab by label. If the target tab is hidden by the user's HiddenTabs preference or unavailable by capability (for example Satellite while SatelliteSupport is off), RequestSelectTab only stores a pending tab name; it does not unhide the tab or explain why it did not open. The subsequent one-shot APRS/Comms request is dispatched after the frame regardless, so if the target lazy tab never builds, the request can be lost. Test and improve all Plus-to-Classic handoffs for hidden/unavailable tabs, especially APRS compose, SSTV send, DTMF/Comms, Map and Satellite.
- **Resolved in current source — DTMF shortcut mode:** Plus dispatches `RequestDtmfModeFromPlus` when opening Classic Comms. `CommsTab` subscribes to that request and calls `_setMode(VoiceTransmitMode.dtmf)`, so the shortcut selects the DTMF keypad rather than relying on the previously saved Comms mode. Add/retain a focused regression test for this handoff and verify it during phone-only smoke testing.
- **Power capability gating:** the radio protocol model exposes a supportMediumPower capability bit, but the Plus snapshot and setPower handler do not consume it; the UI cycles L/M/H on every supported radio. Verify the capability meaning and gate Medium where the connected model does not support it. The watt labels are hard-coded nominal values, not live RF power measurements; do not describe them as measured output.
- **Layout customization registry gaps:** the customization script's default-page registry omits the built-in Messages page even though it is a visible page and has a registered message-inbox widget. Consequently Messages is absent from widget destination selectors and Reset this page does nothing when invoked there. The registry also omits visible Home contacts, APRS map, and APRS radio-settings cards, so those cards cannot be independently hidden/moved/reordered. Reconcile the registry with every active built-in page and intended widget.
- **Power capability gating:** the radio protocol model exposes a supportMediumPower capability bit, but the Plus snapshot and setPower handler do not consume it; the UI cycles L/M/H on every supported radio. Verify the capability meaning and gate Medium where the connected model does not support it. The watt labels are hard-coded nominal values, not live RF power measurements; do not describe them as measured output.

- **Credential encryption coverage — source fix committed 2026-12-22:** The native `SecretStore` migration already covers RepeaterBook, Agent, mail, EchoLink, Winlink, web-server, APRS.fi, Home Assistant, and AllStar credentials. The APRS-IS passcode was the remaining scalar `AppSettings` credential missing from `DataBroker._secretKeys`; it has now been added so existing plaintext values are migrated into the OS-native secret store and scrubbed from the ordinary preferences/desktop backup on supported platforms. On platforms without native secure storage, credentials remain memory-only for the current session; they are not persisted in plaintext. This source change awaits CI and migration-path regression verification; do not claim all credential storage is encrypted on platforms without a native secret store.

- **Global transmit permission — shared ingress and producer audit:** `RadioAudio` is the shared PCM ingress and rejects PCM/key-down when permission is disabled; explicit hold-release is allowed so the transmitter can unkey. The native `Radio` independently fails closed for TNC submissions, clears queued fragments when permission is disabled, and rechecks permission before each fragment handoff. On 2026-12-22, the Comms `_canSend` eligibility getter was corrected to include `_allowTransmit`, and `FileTransferHandler._available` was changed from an enabled-by-default check to the shared fail-closed `transmitPermissionEnabled(..., default: 0)` interpretation. Existing permission tests cover unset/null as disabled and the hold-release exception. The two UI/default corrections are committed but await CI; no physical-radio behavior is claimed.
- **MeshCore transmit policy:** MeshCoreTab and MeshCoreManager contain no AllowTransmit checks, and MeshCore remains available when the global setting is off. Because MeshCore uses a separate LoRa device, confirm whether the app-wide transmit permission is intended to cover it; if yes, gate direct/group messages, reactions, adverts and retries in the manager, not just the UI.

### Confirmed prototype leftovers to account for

- toggleUplink() remains as an HTML helper that only changes local explanatory text and a toast; it does not issue a radio command. It must not be treated as a working uplink/reverse feature.
- Legacy local VFO simulation helpers such as setTx() and swapVFO() remain in the HTML source but are not the native radio-control path. Active frequency controls use the bridge.
- Legacy local channel-add/group helpers and the local SSTV demo/gallery are not the active production workflows. The active channel list is read-only, and SSTV is handed to Classic Comms.
- These leftovers should be cleaned up or clearly isolated once the full audit confirms they are unreachable; avoid deleting anything until all references and intended prototype behavior have been checked.


### Additional user-requested audit items (2026-12-21)

- **Theme completeness:** Inventory every theme/appearance option created for HTCommander.plus. Verify each theme is present in the theme selector, actually applies across all Plus screens and delegated surfaces where applicable, persists after app restart, and has correct light/dark/system behavior. Identify themes that exist only as definitions, are missing from the selector, are incomplete, or render inconsistently. Report the exact theme names and status; do not assume every defined theme is selectable or complete.
- **Transmit recorded audio files:** Determine whether Plus/HTCommander can transmit prerecorded MP3 and other audio files over the radio. Trace file selection/import, supported formats and codecs, decoding/playback, audio routing into the radio's transmit path, PTT start/stop and timeout behavior, Bluetooth/audio focus, progress/cancel/error handling, and whether transmission is actually RF audio rather than local playback. Compare with existing Classic functionality and reuse it where appropriate. Clearly distinguish a working implementation from UI-only playback or unsupported formats; do not claim MP3 support until the complete path is evidenced and, later, tested on hardware.

These items are part of the full program-wide audit and must be resolved before Task 4 is proposed.
### Additional audit results — themes, audio files, and Talk Around (2026-12-21)

- **Plus themes — definitions and selector:** All six current Plus themes are both defined in the WebView CSS and present in its selector: Traditional Amateur Radio (default), Time Circuits, Modern Tactical, Cyberpunk Radio, Industrial Hardware, and Modern Spacecraft. The selected value is applied through `body[data-theme]` and persisted in WebView `localStorage` as `veroTheme`.
- **Theme scope limitation:** These six palettes apply to the Plus HTML/WebView pages only. The selector explicitly says it does not change Classic mode. Classic Flutter screens use the separate application-wide System / Light / Dark theme selector backed by `ThemeController` and DataBroker persistence. Delegated Classic tabs/dialogs therefore do not inherit the selected Plus palette. Plus itself has a single dark-oriented palette set; no Plus-specific light/system variants exist. This is a confirmed scope distinction, not evidence that six selector entries are missing.
- **Additional Classic color palette:** Channel tiles, imported-channel tiles, and shared channel chips use a separate `ChannelPalette` with light and dark variants selected from Flutter theme brightness. This is a component palette, not another full-application theme.
- **Theme validation status:** Source definitions and selector values match. The Plus CSS still contains fixed semantic colors and hard-coded backgrounds in selected status/APRS treatments, so palette consistency is not proven. No dedicated automated tests were found for all six themes, persistence after restart, contrast, or delegated Flutter surfaces. Mark visual completeness as **not yet verified**, not complete.
- **Legacy Audio Clips documentation mismatch:** `docs/Voice-Clips.md` describes an older Audio-menu feature to record, name, save, play locally and transmit short voice clips, but the current Flutter branch has no Audio Clips menu item, clip model/store/dialog or microphone-clip workflow. I also checked the current upstream `Ylianst/HTCommander` main tree and found no Audio Clips implementation there either; the same legacy document is present upstream. Treat this as stale legacy documentation, not automatically as a missing current agreed feature. The current WAV recorder records radio audio (including transmitted PCM), not a named reusable microphone-clip library. This is distinct from the WAV file picker and generic YAPP/PACSAT/Torrent/Winlink file transfers.
- **Classic recorded-audio transmission:** The Comms media picker and drag/drop workflow explicitly accept only `.wav`. The WAV decoder reads RIFF/WAVE, handles PCM integer samples (8/16/24/32-bit) and IEEE-float paths (32/64-bit), mixes channels to mono, resamples to 32 kHz, and emits signed 16-bit little-endian PCM. That PCM is dispatched as `TransmitVoicePCM` to the existing RadioAudio/AudioEngine SBC/Bluetooth transmit path. The shared Comms Cancel panel can cancel an active WAV/SSTV/generated-audio transmission.
- **Recording vs transmit distinction:** When recording is enabled, the radio audio engine writes radio audio to WAV in app-support storage. Source tracing shows the recorder receives both decoded receive PCM and outgoing transmitted PCM; it does not create MP3 recordings or a named voice-clip library. The Comms history opens recordings in a local playback dialog, which supports playback and a **Save As** export. To transmit a recording as audio, the current workflow is to Save As the WAV to an accessible location, then select/drop that WAV through Comms' WAV transmit picker. The playback dialog itself has no direct RF Send action. The Plus Radio page does not expose a direct recorded-audio/file-send control; it requires switching to Classic Comms. The exported recording can also be sent as a binary file through YAPP/Torrent/PACSAT as described above.
- **Unsupported audio-playback formats:** MP3 is not accepted by the Comms audio-transmit picker or drag/drop filter. Other non-WAV audio formats (for example M4A/AAC, OGG, FLAC) are likewise not accepted by that path. No MP3-to-PCM decoder or general audio-file conversion path was found in the audited Comms transmit flow. **Separate capability:** the PACSAT file-transfer dialog accepts arbitrary file types and transmits them as binary packet data to one station, with a 64 KiB original-file limit. Therefore an MP3 can be sent as a downloadable file if it fits that limit and the packet link is available; that does not play the MP3 as voice/audio over the recipient's radio speaker.
- **Additional binary audio-file route — Torrent:** The Torrent share/import dialog also accepts arbitrary files without an extension filter. `TorrentFile.fromFileBytes` supports up to 10 MB raw input and rejects a compressed/tagged payload over 1 MB; it chooses the smallest available None/Deflate/Brotli representation and shares blocks over the app's AX.25 multicast protocol. This can distribute an MP3 or other audio file to compatible HTCommander stations, but it is a file-download workflow, not audio playback. The repository's own Torrent documentation still labels the protocol experimental and notes that timing improvements remain; treat it as experimental until its network tests and real-radio behavior are validated.
- **Additional binary audio-file route — YAPP:** The Terminal tab also has a general file picker with no extension filter and sends the selected bytes over a connected AX.25 session using the YAPP/YappC protocol. It supports send and receive, per-block checksums when negotiated, progress, retries and cancellation. No explicit sender file-size cap was found in `YappTransfer`; the UI reads the complete file into memory, so practical limits are memory, packet-link reliability, session duration and the remote station's implementation. An MP3 can therefore be sent as a file through Terminal/YAPP as well as through PACSAT (with PACSAT's 64 KiB cap), but neither path plays it as live radio audio.
- **Additional binary audio-file route — Winlink:** The Mail tab supports MIME attachments and a 10 MiB message limit; messages can be synchronized through a Winlink gateway over packet radio. An MP3 can therefore be delivered as an email attachment when the chosen gateway/link supports it. This is mail/file delivery, not real-time audio playback. The BBS file area also transfers files over YAPP, with a configurable upload limit (25 KiB default, up to 1 MiB per upload) and a 20 MiB shared file area.
- **Audio validation gap:** Existing audio-engine tests exercise PCM/SBC pacing, cancellation and prepared transmissions, but no dedicated tests were found for the private WAV parser's container/codec/bit-depth handling. Source inspection found concrete hardening needs: it does not require a valid `fmt ` chunk or validate format tags/bit depths; IEEE-float files with unsupported bit depths can call `getFloat32` using a smaller per-sample stride and over-read; unsupported PCM bit depths can silently become silence; and a tiny declared sample rate can cause an enormous resampled allocation. There is no explicit file-size or duration cap before reading/decoding. Move the parser into a testable utility, validate RIFF/chunk bounds, PCM/float combinations, channel count, sample rate and block alignment, and impose a reasonable duration/output-size cap. Automated source review does not prove successful RF audio on the physical radio.
- **Plus power labels and capability:** The Plus A/B power control cycles L/M/H and labels the nominal outputs as Low 8 W, Medium 25 W, and High 50 W VHF / 40 W UHF. Those figures match VERO's published VR-N7500 specifications; they are nominal labels, not measured RF output. The UI determines the high-power VHF/UHF label from a 300 MHz frequency split. The protocol model parses `RadioDevInfo.supportMediumPower`, but the Plus state snapshot and `setPower` handler do not use it to gate Medium on radios that report they lack that capability. The default-power selector remains disabled, as already recorded.
- **Talk Around semantics confirmed:** The existing `RadioChannelInfo.talkAround` field is decoded from and encoded into the channel's Talk Around bit; Classic's advanced channel editor reads and writes it via `WriteChannel`. VR-N7500 documentation describes Talk Around as using the channel's receive frequency and tone for both receive and transmit, removing the repeater offset. Plus still has no working native control: its former `toggleUplink()` is only a local UI simulation.
- **Talk Around product gap:** The requested Plus control is a temporary, per-A/B operating toggle that returns to the channel's normal duplex behavior when switched off. The existing flag is stored in the radio's channel record, so implementation must preserve the original channel data and reliably restore it; do not simply overwrite the channel's duplex TX frequency or tone. Define behavior for channel changes, APRS-on-B, disconnect/reconnect, and failed/unconfirmed channel writes before treating the control as complete. Hardware confirmation remains required.
- **Transmit-permission defaults:** The application settings model and main shell default missing `AllowTransmit` to false, but CommsTab and the file-transfer availability helper use a missing-key fallback of true. Combined with the missing shared PCM-ingress gate, a fresh or migrated settings store can show voice/media controls as available while the global policy says transmission should be disabled. Normalize all fallbacks to the fail-closed default and test absent-key startup.
- **Available cancellation mechanism:** `CancelDataTransmit` already fans out to the Radio TNC queue, the SoftwareModem per-radio transmit queue (disposed/cleared), and RadioAudio's active PCM queue/engine. The AllowTransmit setting-change path currently only updates UI state and stops microphone capture; it does not dispatch this cancellation event or cancel buffered voice PCM. A PTT transmission already in progress can therefore drain its buffered audio after the setting is turned off. Reuse this existing cancellation mechanism when implementing the global transmit interlock rather than inventing a second queue API.
- **Credential encryption test coverage:** `HostBridge.isSecretSetting` correctly excludes credential values from host-to-browser synchronization, but `DataBroker._secretKeys` currently encrypts only RepeaterBookToken, AgentApiToken and MailServerPassword. The seven additional AppSettings credentials listed above are stored through ordinary SharedPreferences. The existing host-bridge tests verify browser synchronization policy, not native encrypted-at-rest migration/coverage; add a DataBroker/SecretStore test for every credential key.
- **Global transmit-permission recheck:** The earlier identified voice-PCM safety gap is supported by the current source trace: `RadioAudio._onTransmitVoicePCM` checks that audio is running but does not itself enforce `AllowTransmit`; direct PCM producers include Comms media sends and background AllStar/Morse paths. The shared ingress and producer gates remain a high-priority audit/fix item. No claim of global transmit interlock correctness is made.

### Plus Messages page scope — source finding (2026-12-21)

- The Plus Messages page is a **launchpad**, not a standalone inbox: it provides actions to open the existing Classic APRS Messenger and All APRS Messages views. It does not itself show the full native message history or compose/transmit APRS messages. Recent message summaries are available on Home/APRS snapshots.
- This is a deliberate reuse of the existing messaging implementation rather than a second transport, but the page should be described as “Open APRS Messenger” rather than implying a full Plus-native messaging client.

### Plus page/widget layout editor — source finding (2026-12-21)

- The layout editor stores page/widget placement in WebView `localStorage`, supports six built-in destination pages (Home, Radio, Channels, APRS, Explore, Settings), and can create/delete custom pages. Weather and Messages are fixed pages outside that destination list.
- Two entries in the widget registry incorrectly use whole page sections as movable widgets: `explore-activities` selects `#page-explore`, and `messages-inbox` selects `#page-messages`. Moving either nests a `.page` section inside another page, while the navigation logic toggles page visibility globally; this can make the moved page unreachable/blank. Hiding either also hides the entire page while leaving its top/bottom navigation button visible.
- `messages-inbox` is additionally inconsistent because `messages` is not in the built-in `pages` map, so its page selector cannot represent its current location. The Messages page is actually a launchpad to Classic APRS Messenger, not a native live inbox.
- Treat these as layout-editor bugs. The two whole-page entries should be removed from the widget list or refactored to target movable inner cards; page hide/move actions should keep navigation in sync. No automated layout-editor test was found.

### Plus WebView legacy prototype code — source finding (2026-12-21)

- The HTML still contains unused local-simulation helpers for uplink toggling, TX state, VFO swapping, squelch, browser-local channel creation/group saving, local export/reset, and a simulated SSTV receive/gallery workspace. Their active call chains are not connected to the production native bridge; the current visible SSTV send action and received-image history hand off to Classic Comms instead.
- These helpers must not be counted as implemented radio features. The old `toggleUplink()` in particular only changed local UI state; the visible Plus Talk Around control remains missing. Remove obsolete prototype code in a later cleanup after confirming no hidden page path depends on it.

### Channel, region, and backup workflow — source trace (2026-12-21)

- **Classic channel editor:** Supports channel name, RX/TX frequencies, RX/TX CTCSS/DCS, bandwidth, TX disable, Talk Around, and High/Medium/Low power, written through the existing `WriteChannel` command.
- **Classic region/group management:** The radio stores channel banks as regions. Classic supports renaming regions, moving whole regions into/out of 32 local storage slots, exporting/importing all radio regions, importing individual channels, drag/drop and clipboard channel sharing, and staged channel assignment before writes. Region read/write workflows wait for radio region/channel readback and restore the original region on completion.
- **Classic radio backup:** The Help menu exposes full radio backup/restore when a physical radio is connected.
- **RepeaterBook write confirmation gap:** The RepeaterBook dialog correctly stages slot assignments and validates each repeater against the radio's supported frequency ranges, but its final `_onOk` dispatches all `WriteChannel` events and immediately closes. It does not wait for channel readback, report per-slot write failures, or roll back partial writes. Treat assignment as **requested**, not confirmed, until radio readback is observed. Source comparison confirms this dialog is identical in `Ylianst/HTCommander:main`; this is an inherited upstream behavior reused by Plus, not a Plus-introduced regression.
- **Plus DTMF shortcut handoff:** The Radio page's “DTMF · Classic” button is active again, but its `openComms()` handler only opens the generic Classic Comms tab. It does not request/select `VoiceTransmitMode.dtmf`; the user may land in Chat, PTT, Speak, or the last saved mode. Treat this as a partial shortcut, not a verified one-tap DTMF workflow.
- **Talk Around semantics verified:** The VR-N7500 manual describes Talk Around as bypassing the repeater shift and using the channel's RX frequency/subtone for both receive and transmit. That matches the requested “listen and transmit on the repeater input/uplink” workflow. The existing `RadioChannelInfo.talkAround` flag and Classic channel editor already expose the radio setting; Plus still lacks the requested temporary A/B-area toggle and restore behavior. Source/manual review is not a physical-radio test.
- **Plus limitation:** The Plus Channels page is a read-only channel browser with search and Load A / Load B. It does not expose channel editing, channel import/export, region renaming/storage, all-region backup/restore, or a saved repeater-group workflow. Plus RepeaterBook opens the existing Classic dialog, which searches and stages repeater assignments into radio channel slots before a final Write; it does not offer a direct “save to group” action. These workflows remain available in Classic, but are not native Plus workflows. Decide later whether that delegation is intentional or whether Plus should expose a simpler subset; do not add multi-radio selection to Plus.

### APRS OTA / FIND / JOKE conversation features — source trace (2026-12-21)

- The Classic APRS Messenger includes dedicated OTA, FIND, JOKE, WXBOT, and Winlink conversation handling, with structured message bodies/cards and contextual command menus. Plus Messages intentionally hands off to this existing Messenger.
- OTA commands are parsed/validated before sending, must fit a single APRS message, enforce local operator-wide command-family cooldowns, and require RF for HOST/QSL. The UI warns/asks for command confirmation for sensitive HOST/BLAST/DONE operations, supports beacon configuration and external handbook/activity links, and only renders structured OTA reply cards for the OTA peer when message authentication has not failed.
- HOST/QSL routing uses the existing APRS outbox and sender; the OTA flow does not create a second RF transport. The current implementation is user-initiated; it does not automatically beacon, poll, chase, or send QSLs in the background.
- The branch adds extensive `ota_test.dart` coverage for command validation, cooldowns, RF-only requests, message cards, and conversation behavior. Tests have not been run in this audit.

### Custom APRS map enhancements — source trace (2026-12-21)

- The branch adds an APRS source filter for **Both / RF only / APRS-IS only**, with separate RF and Internet station histories so stale packets from one source do not overwrite a newer position from the other. It tracks last heard time and preserves a station's RF-heard identity when it has been heard over radio.
- Station detail cards expose source, heard time, last APRS message/weather, requested AX.25 path, message-with-coordinates, copy coordinates, and open-in-maps actions.
- The map's weather emphasis is RF-specific: a weather badge is shown only for a recent RF-heard weather report, and a per-station ignore list can temporarily suppress weather emphasis without hiding the station marker. Plus APRS and Classic Map share the ignored-weather state.
- These are implemented source paths; `map_layer_updates_test.dart` includes a widget test for the APRS source filter/voice-station source behavior, but no focused test was found for the weather-ignore expiry/list behavior or stale-position merging. The tests have not been executed in this audit.

- **Classic APRS setup frequency validation:** The Classic APRS configuration dialog offers regional defaults and a Custom frequency field, but validates only fixed broad ranges (136–174 MHz or 300–550 MHz). It does not check the connected radio's reported FM TX/RX capability ranges; it can therefore offer a frequency the radio cannot transmit on, or reject a radio-supported range outside those broad bands. The Plus APRS-on-B frequency editor uses the newer `isAprsFrequencyWithinRadioCapability` helper. Reuse that helper in the Classic dialog and pass the selected radio's reported ranges, while continuing to avoid amateur-band legality restrictions.
- **Plus frequency precision defect:** The WebView `fmt()` formatter uses `toFixed(3)` for the main A/B display, mini A/B strip, and frequency-entry values. The tuning-step selector includes 6.25 kHz and 12.5 kHz, which require five/four decimal places in MHz. A frequency such as 146.00625 MHz is therefore displayed as 146.006 MHz; reusing the displayed value can retune the radio 250 Hz away from the intended frequency. Preserve at least three decimals while retaining up to five when needed (or format dynamically from the selected step) across every display/input field.
### APRS Home snapshot data-quality finding — source trace (2026-12-21)

- `AprsTab._publishPlusAprsSnapshot` is the real producer for the Plus Home/APRS activity and message summary; it publishes on `PlusAprsSnapshot`, which `VeroBasicView` consumes. The producer is wired, and the view requests cached APRS packets so the snapshot can populate after Plus opens.
- The snapshot currently treats a position as present only when **both latitude and longitude are non-zero**. The Classic APRS entry builder uses the same test when setting its position marker. Zero is a valid coordinate on the equator or prime meridian, so those stations lose their position marker/coordinates in both Classic APRS message history and Plus activity. Use the APRS position validity flag instead.
- `VeroBasicView._recordWeatherPacket` copies coordinate values without checking `packet.position.isValid()`; positionless weather reports can therefore be represented with a default 0,0 location. Apply the same validity check and publish null coordinates when absent.
- This is a source-level data correctness issue; no focused tests were found for valid zero-coordinate positions or positionless weather reports.

### License, dependency, and CI audit — source review (2026-12-21)

- The only new runtime dependency in the Plus change is `webview_flutter: ^4.13.0`, a Flutter first-party WebView package under BSD-3-Clause. That is a permissive license compatible with use alongside the upstream Apache-2.0 code; its endorsed platforms are Android, iOS and macOS, matching the Plus WebView scope.
- `PLUS-LICENSE` is a custom attribution license for original Plus-specific work, separate from the upstream Apache-2.0 license. It permits use/modification/redistribution but requires retention and visible attribution. It is not the same license as Apache-2.0 and is not an OSI-approved open-source license; this may affect upstream contribution, downstream reuse, and any claim that the whole combined app is Apache-2.0. Keep the license separation clear and decide whether the attribution restriction is intentional before public distribution or upstreaming Plus code.
- **Binary attribution gap:** `PLUS-LICENSE` requires visible credit in redistributed binaries, including an About/credits section. The Plus HTML source comment names the author, but that comment is not user-visible; the Plus “About this concept” card has no attribution, and the shared `HTAboutDialog` does not yet list the Plus contribution. Add the exact required attribution to a visible About/credits surface before distributing an APK under this license.
- `NOTICE` and README correctly distinguish upstream Apache-2.0 code from Plus-specific licensed materials. No third-party code was identified as copied into the Plus UI.
- The new Flutter CI workflow runs analysis and the full Flutter test suite on pushes to this feature branch and PRs to main. Android debug APK creation is opt-in through `workflow_dispatch` and defaults off, which matches the no-unsolicited-APK rule. The workflow has not been run during this audit.

### Upstream baseline comparison — source inventory (2026-12-21)

- Compared `STEMwithMrDuda/HTCommander.plus:feature/vero-basic-interface` against `Ylianst/HTCommander:main`. The feature branch has 583 commits ahead and is one upstream commit behind; the comparison reports 44 changed paths: 17 Dart source files, the new Plus HTML asset, one pubspec change, 17 test files, documentation/license/README changes, and CI workflow changes. This defines the custom-code audit surface; upstream code remains the baseline for the rest of the application.
- The single missing upstream commit is a data-only Winlink gateway-directory refresh (`winlink-db: update gateway directory`). Upstream's manifest is version `2026.12.21` with 1,914 records / 1,745 gateways; the feature branch still has `2026.12.17` with 1,889 records / 1,728 gateways. This is a freshness difference, not a code conflict. Consider syncing that manifest onto the feature branch before release/CI, without merging or changing `main`.

### Credential storage security finding — original audit (2026-12-21; superseded)

- The initial audit found that only three scalar credentials were in the native secure-store allowlist and identified additional AppSettings and structured AllStar credentials. This finding triggered the follow-up remediation recorded in the 2026-12-22 sections below.
- Current source now covers the scalar credential inventory, APRS-IS passcode, and per-node AllStar IAX secrets through native secure storage and migration. It also avoids plaintext persistence on platforms without a native secure store.
- Remaining work is validation: backup/migration failure-injection tests, runtime secure-store failure feedback, and platform-specific verification. See the current credential sections below; do not use this original finding as a description of current source.

### MeshCore transmit-policy boundary — source finding (2026-12-21)

- MeshCore is an independent BLE-connected LoRa radio path. Direct messages, group messages, adverts and retries are sent by `MeshCoreManager` without consulting the HTCommander `AllowTransmit` setting. It does not use the VERO radio's `RadioAudio` or TNC queue, so the global VERO transmit interlock cannot stop it.
- This is not automatically a bug: the setting may be intended only for the connected HTCommander/VERO radio. However, its wording can be read as app-wide. Before changing behavior, confirm whether `AllowTransmit` should also block MeshCore LoRa transmissions or whether MeshCore needs its own explicit transmit-enable control. Meshtastic remains a separate deferred integration with no current source implementation.

### Existing documentation drift — source comparison (2026-12-21)

- `docs/Voice-Clips.md` documents an Audio Clips workflow that is absent from the current Flutter source (see the audio audit finding above).
- `docs/Map.md` still says the application accesses the Internet only for OpenStreetMap tiles. The current app also has distinct network integrations for APRS-IS, RepeaterBook, weather/radar data, satellite TLEs, aircraft tracking, Winlink gateway data/mail, callsign databases, Firebase notifications, and optional user-configured services. The old statement is no longer an accurate description of the whole application; update it to distinguish map tile requests from other explicitly enabled network services and telemetry/privacy behavior.
- `docs/GPS.md` focuses on the radio's internal GPS and does not describe the current phone-location, serial-GPS and manual-location paths used by other features. Update the document to reflect the actual location sources and permission boundaries.
- These are documentation mismatches; they do not by themselves prove the corresponding source features are broken.

### Test-suite inventory and coverage gaps — source-only review (2026-12-21)

- The branch contains **214 Dart test files**. Coverage is broad across APRS, AX.25, radio queues, BLE generation/write queues, audio engine/codec, software modem DSP, SSTV, Morse, MeshCore, BBS, Winlink, Mail, Map, Satellite, Torrent limits, firmware simulation, and related services.
- Existing Plus-specific tests cover bridge message/command validation and a small Vero view test; they do not constitute an end-to-end WebView interaction suite or validate every page/control against the native bridge.
- No dedicated tests were found for all six Plus themes, theme persistence, the WAV file decoder, a Voice Clips workflow, the Talk Around Plus toggle, RepeaterBook dialog write/readback outcomes, the full global AllowTransmit interlock across direct PCM producers and already-queued TNC traffic, or encrypted-at-rest coverage for every credential.
- Task 2 APRS-on-B arbitration tests and Task 3 WXBOT lifecycle tests are present in source but remain **unexecuted**. No tests, analyzer, build, or CI workflow were run during this broad source audit; Task 4 remains pending explicit approval.

### WebView/native-bridge security review — source finding (2026-12-21)

- Plus enables unrestricted JavaScript and exposes the `VeroBridge` JavaScript channel. Its `NavigationDelegate` handles page-finished and resource-error events but does **not** implement `onNavigationRequest` or restrict navigation to the bundled local asset/origin. The bridge message parser validates action names and payload shape, but the channel callback has no page-origin information.
- The current bundled HTML contains no external anchors, iframes, or remote script sources, and the active APRS/Home renderers mostly use DOM `textContent`/element construction for packet-derived values. I did not find a confirmed remote APRS-to-JavaScript injection path in those active renderers.
- Legacy prototype HTML sinks remain in `renderInbox()` and the unused `stationInfo()` helper, but their active call chains are not connected to APRS snapshot data; `openFeedback()` has no active UI call site and the inbox is hidden. I found no current active APRS-to-HTML injection path in the rendered Home/APRS views. Remove these dead sinks during cleanup or rewrite with `textContent`/DOM nodes rather than relying on them staying unreachable.
- **Release hardening required:** Add a strict navigation allowlist for the bundled Plus asset (block all external main-frame navigations; open explicitly approved external URLs outside the WebView), keep the bridge unavailable on any non-local page, and eliminate dynamic `innerHTML` sinks for user- or radio-sourced strings. Add tests for blocked navigation and hostile APRS/feedback strings before public distribution. This is a defense-in-depth gap, not a demonstrated exploit from the current static page.

### Plus theme completeness — source verification (2026-12-21)

- All **six** Plus themes are defined in the CSS and exposed in the Settings selector: **Traditional Amateur Radio**, **Time Circuits**, **Modern Tactical**, **Cyberpunk Radio**, **Industrial Hardware**, and **Modern Spacecraft**.
- Each theme block defines all 12 root theme variables; no missing-variable fallback was found in the six palette blocks. The selected theme is applied through the page's `data-theme` attribute and persisted in WebView `localStorage`.
- These are six dark palettes, not separate light/dark/system variants. Classic Flutter theme modes are a separate system and are not controlled by the Plus selector.
- Source completeness is confirmed; full visual consistency, contrast/readability, and theme persistence across Android process death have not been runtime-tested. Several semantic/status colors are intentionally fixed rather than palette variables, so screenshots/accessibility review is still required.

### Plus localization and accessibility review — source finding (2026-12-21)

- **Localization:** The Plus HTML/JavaScript UI and several native bridge status/error strings are hard-coded in English; the WebView does not consume Flutter's ARB/AppLocalizations resources. Classic Flutter screens are localized. Plus therefore does not currently inherit the application's localization coverage.
- **Accessibility:** Source review has not yet verified screen-reader names/roles for every WebView control, keyboard-only navigation, focus order, contrast across all six themes, or text scaling. Do not mark Plus accessibility as complete without a control-by-control review and Android TalkBack testing in the later phone stage.

### Classic application shell and platform availability — source trace (2026-12-21)

- **Classic tab registry:** The active Classic application registers Radio, Comms, Audio, APRS, MeshCore, Map, Satellite, Mail, Terminal, Contacts, BBS, Torrent, Packets, and Debug. The Radio panel is shown as a separate panel in wide layout and becomes a tab in compact layout; it is not a second radio-selection experience in Plus.
- **Availability gates:** Mail is hidden until a Winlink password is configured and also requires Allow Transmit. Terminal, BBS, and Torrent are hidden when Allow Transmit is disabled. Satellite requires the SatelliteSupport setting; MeshCore requires MeshCoreSupport. BBS and Torrent are unavailable in the web build.
- **Plus UI platform scope:** The Plus WebView is enabled only on Android, iOS and macOS in `VeroBasicView._supportsWebView`; Windows, Linux and browser builds do not expose this Plus interface. Classic Flutter mode remains the cross-platform interface on those platforms. On iOS the Plus screen can control the BLE radio, but radio audio/PTT/file-audio features are disabled as described below.
- **Web/iOS audio restrictions:** The web build has no radio audio channel; Comms is restricted to Chat/control-channel operation, and radio voice PTT, WAV audio-file transmit, SSTV audio transmit, and radio audio receive are unavailable. iOS also has no supported second Bluetooth Classic radio-audio channel: BLE radio control can work, but Plus marks `audioChannelSupported=false`, so radio-speaker audio, microphone PTT, WAV/SSTV RF audio transmit and audio receive are unavailable there. Microphone capture can still be used for local speech/spectrogram features where permitted. Android and supported desktop native platforms use the separate radio audio channel.
- **Desktop-only services:** AGWPE, Mail Server, HTTP/Web BBS, Web Server, and Home Assistant handlers are initialized only on Windows/Linux/macOS. Serial GPS and audio receive devices are likewise platform-gated. Hosted web mode delegates host-owned radio/audio/service work to the desktop host to avoid duplicate radios, APRS beacons, digipeating, BBS and Torrent services.
- **Startup service inventory traced:** APRS observations/handler, frame deduplication and packet persistence, digipeater, software beacon, aircraft polling, satellite tracking, software modem and audio receive devices, Comms history, PACSAT file transfer, Morse Key, EchoLink, AllStarLink and AllStar node hosting, APRS-IS, MeshCore, APRS cloud notifications, serial/manual GPS, BBS stores/monitor/handler, debug logging, terminal, Torrent, Winlink mail store/client, desktop AGWPE/mail/web/BBS/Home Assistant services, Android Auto/CarPlay bridge, history pruning, update service, callsign database, Winlink gateway directory, notifications and lifecycle persistence flush are wired during application startup with platform/host guards where applicable.
- **Audit boundary:** This confirms the application shell, registered tabs, and startup service wiring from source. It does not yet certify every feature's end-to-end workflow, permission handling, reconnect/error behavior, or hardware operation. Continue the feature-by-feature trace; do not infer correctness solely from handler registration.

### Required audit method

1. Enumerate every active Plus page, visible control, modal, and JavaScript event.
2. Map each bridge action to its Dart handler and then to the existing DataBroker/service/radio command.
3. Trace every Classic handoff to the receiving tab's request subscription and actual workflow.
4. Check state publication, persistence, reconnect/disconnect behavior, selected-radio identity, capability gates, errors, and cleanup.
5. Compare each feature with upstream/Classic behavior before proposing replacement code.
6. Record tests that exist and tests that are missing, without running the full CI workflow before Task 4 is approved.
7. Mark hardware-dependent claims as unverified until tested on the target radio.

**This audit is not complete.** The table records the first source-trace pass only; it does not certify all features, all Classic workflows, or runtime behavior. Do not start Task 4 until the program-wide source audit and agreed fixes are complete and the user approves moving on.

## 10. HTCommander.plus vs. standard HTCommander — user-facing feature comparison

**Planned / agreed documentation deliverable:** Before public release, create a clear, accurate comparison explaining what HTCommander.plus adds beyond the standard upstream HTCommander experience. Its purpose is to help prospective users decide whether the Plus interface and workflows are useful to them.

Requirements for this comparison:
- Compare Plus against the standard HTCommander application/interface, not against an imagined or outdated feature set.
- Clearly separate genuinely new Plus capabilities from existing HTCommander features that Plus merely presents in a different, simpler, or more convenient way.
- Include the VERO-inspired Home dashboard, A/B radio-control interface, Plus themes, customizable pages/widgets and reset-to-default controls, and other Plus-only workflows that are actually implemented.
- Explain that Classic mode retains the original HTCommander interface and its existing capabilities; Plus is an additional experience, not a claim that every upstream feature has been replaced.
- Identify platform and radio-model availability where it differs.
- Mark planned or experimental features as such; do not advertise them as currently available.
- Be candid about limitations and dependencies, including features that still open Classic, unsupported radio capabilities, and anything not yet verified on hardware.
- Use concise, user-oriented language and practical examples rather than internal implementation details.
- Keep the comparison current as features are implemented, changed, or removed.
- Publish it in a discoverable location (for example, a dedicated `docs/PLUS-VS-HTCOMMANDER.md`) and link it from the README and project feature inventory.
- Recheck the comparison against the actual upstream HTCommander feature set before publishing so it does not misrepresent what standard HTCommander already provides.

## 11. Change log

- **2026-12-22:** Closed the global transmit-permission gaps found in the shared PCM/Comms/file-transfer audit: Comms send eligibility now checks the global permission, and file transfer fails closed when the setting is unset. The shared PCM ingress and native TNC queue protections were already present; regression coverage confirms disabled/unset permission blocks key-up and PCM while still permitting unkey.
- **2026-12-22:** Added the APRS-IS passcode to native encrypted secret storage/migration and extended host-bridge credential classification coverage so the passcode remains host-only.
- **2026-12-22:** Corrected Plus frequency formatting to preserve five-decimal MHz values (including the 6.25 kHz step) in VFO, channel, and APRS default displays; added a bundled-HTML regression assertion.
- **2026-12-22:** Re-audited two previously listed Plus issues: saved TX-follow hold restoration and free-tune power availability are already corrected in current source, so the stale findings were closed with device verification still pending.
- **2026-12-21:** Replaced the Home dashboard's decorative station-map placeholder with a live relative APRS position plot: validated station coordinates render as selectable markers, the plot centers on a current GPS fix when available or auto-fits received stations otherwise, and the nearby list sorts by actual distance only when a current fix exists. The UI explicitly labels this as a relative plot rather than a street map.
- **2026-12-21:** Added the agreed end-of-project deliverable: a user-facing, evidence-based comparison of Plus additions versus standard HTCommander, with availability and limitations clearly identified.
- **2026-12-21:** Confirmed the requested APRS position-source choices are already implemented in upstream HTCommander (radio/serial GPS, phone location, manual map position); Plus reuses them unchanged. Recorded the Android lock-screen radio display as a deferred optional upgrade.
- **2026-12-21:** Added software-modem regression tests for voice-PTT queue deferral and resume across AFSK1200, AFSK1200Dart, and XARA. Updated the arbitration audit to distinguish queued-packet protection from the unverified ability to abort PCM already handed to the radio.
- **2026-12-21:** Created canonical Plus feature inventory. Recorded the agreed dedicated APRS-on-B design, user-configurable APRS frequency, tap-to-edit and default reset, subtle radar identity, A-priority receive/transmit arbitration, voice PTT separation, APRS TX protection/override behavior, and NOAA audio-only channel-group scope.
- **2026-12-21:** Implemented APRS-on-B frequency entry, tuning-step controls, configurable default frequency in APRS settings, and the default-reset action. Frequency writes use the B-assigned APRS memory channel and wait for the radio's write/readback confirmation; input is checked only against reported FM TX/RX hardware capability, not an amateur-band legality list. Added unit tests; these were subsequently executed successfully in CI run 50861726652 (2,261 tests passed).
- **2026-12-21:** Added a source-level hardware-TNC/voice PTT interlock. APRS queue entries retain channel identity; queued packets yield to a voice hold, while a packet already handed to the radio completes before PTT is admitted. Comms PTT is disabled during that in-flight frame.
- **2026-12-21:** Added source-level A-priority receive/transmit checks for APRS-on-B. Hardware-TNC APRS waits while live status identifies A receiving, and the APRS handler suppresses B RF decode/ACK/notification side effects during A reception. Added pure arbitration predicate unit tests; execution subsequently passed in CI run 50861726652; physical hardware validation remains pending.
- **2026-12-21:** Prevented firmware-originated position beacons from bypassing APRS-on-B arbitration by deferring radio position-notification registration until A/B assignment is known and withholding it while APRS is assigned to B. Added tests for the registration policy.
- **2026-12-21:** Physical-radio PTT now explicitly selects VFO A when B/C is selected and waits for Settings readback before sending microphone PCM; the prior selection is restored after the 500 ms drain. Radio-side settings changes cannot select B/C while the voice hold is active. Missing or unconfirmed settings block PTT rather than risking transmission on B. Hardware verification remains outstanding.
- **2026-12-21:** The radio publishes a per-device voice-transmit hold, and the APRS receive handler now suppresses APRS-on-B RF side effects during PTT/audio transmission even if the radio's receive-status snapshot is stale. APRS-on-A and APRSSat remain unaffected; a pure-predicate test covers the stale-status case.
- **2026-12-21:** Initial APRS radar visual milestone added to the Plus HTML display; its visibility is driven by native B-channel state identifying the APRS memory channel. This is an initial visual step, not completion of dedicated APRS mode.


### 4.7 APRS-on-B implementation audit — radio status and transmit path (2026-12-21)

Further source tracing establishes the following constraints and opportunities:

- **Live VFO attribution is partially available:** `RadioHtStatus` reports selected dual-channel VFO, receive/transmit flags, and the currently active channel ID. The current channel ID can be compared with `Settings.channelA/channelB` to infer whether the radio's *currently reported* receive activity belongs to A or B when the assignments differ. The existing `displayedVfo()` helper already performs this inference while preserving the manually selected VFO.
- **This is not simultaneous dual-receiver telemetry:** the status packet describes one current channel/VFO at a time. Dual-watch therefore must be treated as alternating/selected receive activity, not two independently monitored receivers. A/B receive attribution can be ambiguous when both VFOs reference the same channel.
- **Receive-audio events are radio-global:** `AudioDataStart/End` and the software modem's `_radioReceiving` set track whether the radio is producing receive audio, but do not themselves identify A or B. Combine them with fresh HtStatus/channel attribution; if attribution is stale or ambiguous, the safe choice is to pause APRS.
- **Hardware TNC routing has an explicit channel ID:** `TransmitDataFrameData` supplies a channel ID and the radio serializes it into each outgoing TNC fragment. This is the likely path for APRS B; however, actual firmware behavior on the VR-N7500 still needs hardware confirmation.
- **Software AFSK is explicitly A-only:** `Radio._activeSoftwareModemModeFor()` intentionally uses the APRS software modem only when VFO A is the APRS channel, because software-modem PCM keys the radio's voice-audio transmit path on A. With APRS assigned to B, this implementation falls back to the hardware TNC. Do not change that fallback without a verified method to route PCM to B.
- **The native hardware-TNC queue is cancellable only before transmission:** tagged queued fragments can be marked deleted, but the in-flight fragment is not interrupted by the current queue-cancel mechanism. The radio command path sends fragments one at a time and waits for completion/status; no verified stop-current-packet command has been found.
- **The software-modem path likewise has no verified active-PCM abort:** queued frames can be removed and channel access pauses while receive/transmit activity is detected, but once packet PCM has been dispatched as `TransmitVoicePCM`, no source-level interrupt/abort API is evident.
- **PTT safety consequence:** do not implement the agreed “protection OFF means interrupt packet TX” as if it works. Until an actual abort mechanism is proven, active APRS packet TX must finish before microphone PTT is admitted. Protection OFF can only change whether the user is warned/queued for PTT, not create unsafe simultaneous transmission.
- **Implemented since this audit:** The radio hardware-TNC queue now retains target channel name, publishes APRS queued/transmitting/idle state, yields queued packets to voice PTT, and blocks PTT until an already-started APRS frame completes. The same queue pauses queued APRS-on-B while A is reported receiving. The APRS handler suppresses B RF decode/ACK/notification side effects during A reception.
- **Remaining:** Validate APRS mode/B assignment at producers and verify actual dual-watch/PTT behavior on the VR-N7500. The existing A-only software-modem restriction remains; its queued transmit path now observes voice PTT, but active PCM cannot be aborted.

These are source-level findings, not VR-N7500 hardware verification. No claim of actual APRS-on-B RF operation or packet interruption is made.


- 2026-12-21: Extended the APRS-on-B audit through radio status parsing, native hardware-TNC fragmentation, software-modem channel restrictions, and voice PTT integration. Documented receive-attribution limits and the absence of a verified in-flight packet abort mechanism.


### 4.7 Additional PTT and WXBOT arbitration findings (2026-12-21)
- **Investigated:** Existing Comms PTT checks that VFO A is not named APRS, and checks connected/audio/microphone/lock/transmit state. This remains a legacy AFSK-on-A safety guard; Plus now adds a separate in-flight APRS hardware-TNC PTT interlock.
- **Implemented (source-level):** Because microphone PCM carries no VFO selector, physical-radio PTT now requests selected VFO A through the existing `SwitchVfo` settings path and waits for the radio's `Settings.doubleChannel == 1` readback before forwarding audio. It restores the previously selected B/C VFO after the 500 ms drain. If selection cannot be confirmed, PTT is blocked. Hardware validation is still required to prove the firmware's actual transmit behavior.
- **Investigated:** PTT audio remains forwarded for a 500 ms drain after button release. Voice-priority ownership must last through this drain and final hold release, not just the pointer-down/up interval.
- **Investigated:** Manual and automatic Plus WXBOT requests reuse the APRS message workflow. Automatic WXBOT requests are RF-only and have no APRS-IS fallback. They must be covered by the same central RF gate as messages and ACKs.
- **Implemented (source-level, hardware TNC):** The radio queue now publishes per-radio APRS queued/transmitting/idle state. Queued APRS yields to voice PTT; a frame already handed to the radio blocks PTT until its final fragment acknowledgement. The Comms UI subscribes to this state and disables PTT during that non-interruptible interval.
- **Remaining:** This is a focused hardware-TNC arbitration path, not yet a complete mode/availability service. Software-modem queued PCM also observes voice PTT at source level; the new regression test passed in CI run 50861726652.  Hardware validation remains outstanding; A-receive suppression is implemented at both the radio queue and APRS handler boundaries.


### 4.8 Radio transmission queue boundary (2026-12-21)
- **Investigated:** Structured AX.25 `TransmitDataFrame` requests enter `Radio._onTransmitDataFrameEvent` and resolve their target in `transmitTncData`. Explicit APRS channel IDs are retained; default-channel traffic may follow the currently selected A/B channel.
- **Investigated:** APRS software AFSK remains A-only. APRS assigned to B currently falls back to the hardware TNC, avoiding the wrong-frequency AFSK path.
- **Implemented (source-level):** Hardware fragment queue entries now retain the target channel name. The final fragment handoff publishes APRS queue state and pauses all queued TNC fragments while a voice PTT hold is active; it never re-resolves the target from current VFO selection.
- **Implemented (source-level):** Voice PTT claims the radio hold before the first microphone PCM callback and releases it only after the existing 500 ms drain. APRS queued behind that hold waits until release.
- **Implemented (source-level):** If an APRS hardware-TNC fragment has already been handed to the radio, Plus blocks a new PTT start until the full fragmented frame completes. This is conservative because the current driver has no verified in-flight abort.
- **Addressed at source level:** The software-modem queue subscribes to `VoiceTransmitHeld`, pauses channel access during voice ownership, and holds PCM that finishes encoding during PTT until release. APRS-on-B itself continues to use the hardware TNC; the existing A-only software-modem path now has this queued voice-priority safeguard.


### 4.9 PCM source identification and voice ownership (2026-12-21)
- **Investigated:** Microphone PTT sends `TransmitVoicePCM` with `hold:true` for active forwarding and a final `hold:false` after the 500 ms drain. Software-modem packet PCM is explicitly marked `IsDataFrame:true`.
- **Implemented (source-level):** The radio observes the explicit voice `hold:true/false` lifecycle, distinct from software-modem PCM marked `IsDataFrame:true`. Physical-radio PTT claims the hold before VFO-A preparation (preventing a concurrent B selection), keeps it through the microphone stream and 500 ms drain, then releases it; the hardware TNC queue and APRS receive handler observe that hold.
- **Remaining:** The current latch is a per-radio boolean and assumes one active PTT owner. If additional overlapping voice producers are introduced, replace it with session/token or reference-counted ownership. Software-modem queued PCM observes this latch; PCM already handed to the radio remains non-interruptible.


### 4.10 Receive-side arbitration findings (2026-12-21)
- **Implemented (source-level):** `AprsHandler` suppresses incoming APRS RF processing before AX.25/APRS decode, history insertion, message events, automatic ACKs, and notifications when APRS is assigned to B and either a voice transmit hold is active or live `HtStatus` positively identifies voice A receiving. The explicit voice-hold state covers PTT even if radio status is briefly stale. APRS-on-A and APRSSat are preserved; unknown receive status otherwise fails open.
- **Implemented (source-level):** The hardware-TNC final handoff also pauses queued APRS-on-B packets when live radio status identifies A receiving.
- **Investigated:** Software-modem receive routing prefers the PCM stream's channel name and selects the APRS decoder only for APRS-tagged audio. It does not normally redirect A voice audio into APRS based on stale channel state.
- **Remaining:** These checks depend on the radio's reported current channel and receive flags. Add hardware tests for dual-watch transitions, stale status, and whether the firmware reports the receiving VFO consistently.


### 4.11 APRS-on-B frequency editing implementation (2026-12-21)
- **Implemented (source-level):** APRS B frequency keypad entry and tuning-step controls dispatch a dedicated Plus bridge action only while the actual B memory slot is named `APRS`.
- **Implemented (source-level):** The native handler resolves `Settings.channelB` to the channel-list record, rejects non-APRS/fixed-frequency/locked cases, and writes both RX and TX frequency on that APRS channel. It does not call the general-purpose `VfoTune` free-tune path or replace the APRS memory with a hidden VFO slot.
- **Implemented (source-level):** The displayed frequency remains radio-state driven; the radio's existing successful `WRITE_RF_CH` acknowledgement triggers a `READ_RF_CH` refresh before the new channel record is published.
- **Implemented (source-level):** `Radio` publishes a channel-write result correlated with the requested RX/TX values. Plus reports rejected writes, prevents duplicate pending edits, and times out if no acknowledgement arrives; unrelated writes to the same channel do not falsely confirm a frequency change.
- **Implemented (source-level):** Frequency input is checked against the radio's reported FM TX/RX capability ranges (`FreqRanges`, capability mode 2). This is hardware capability validation only, not a legal amateur-band restriction. Missing capability data fails closed.
- **Implemented (source-level):** The APRS page includes a configurable APRS radio setting for the default frequency. The regional locale default is prefilled; APRS channel configuration also saves the selected regional/custom frequency as the default. The B-card reset button writes that default through the same confirmed channel path.
- **Tests added:** Unit coverage for FM TX/RX range acceptance, out-of-range rejection, RX-only range rejection, unavailable capability data, and absence of an application-level amateur-band whitelist.
- **Automated validation:** Flutter analysis and the full test suite passed in CI run 50861726652. Android runtime and physical VERO radio confirmation remain outstanding.


### 4.12 Software-modem packet / voice PTT arbitration

- **Implemented (source-level):** The software-modem channel-access queue observes the radio's voice-transmit hold. Queued AFSK/PSK packets wait, and PCM that finishes encoding during PTT is held until voice releases the radio.
- XARA and VardeFM are also told that the radio is busy for the duration of voice ownership, combined with actual receive activity.
- **Limitation:** A software-modem PCM burst already handed to the radio cannot be reliably aborted or confirmed complete with the currently identified protocol events. Do not treat this as full preemption protection. APRS-on-B currently routes through the hardware TNC, not APRS software-modem PCM.
- **Tests added:** Regression coverage that AFSK1200, AFSK1200Dart, and XARA defer queued packets during `VoiceTransmitHeld` and resume after release.
- **Automated validation:** The regression tests and full Flutter suite passed in CI run 50861726652, along with static analysis. App runtime and physical-radio behavior remain unverified.

### 4.13 Map station source labeling (2026-12-21)
- **Fixed (source-level):** The selected map info card now preserves the identity of the exact tapped station marker (APRS RF, APRS-IS, or voice/BSS), including when different sources report the same callsign. The APRS RF/Internet filter cannot relabel a voice/BSS marker or substitute a same-callsign APRS record in its info card.
- **Automated validation:** Flutter analysis and widget tests passed in CI run 50861726652. App runtime behavior remains to be checked.

### 4.14 Automated Flutter validation (2026-12-21)
- Added `.github/workflows/flutter-ci.yml` on the development branch.
- Pushes to `feature/vero-basic-interface`, pull requests targeting `main`, and manual workflow dispatch run Flutter stable setup, dependency resolution, `flutter analyze`, and the complete `flutter test` suite from `src/`.
- Uses GitHub-hosted `ubuntu-latest` runners with read-only repository permissions and concurrency cancellation; no paid service or secrets are required by the workflow.
- GitHub Actions provisions Flutter stable, resolves dependencies, and runs analysis plus the full test suite. The first completed analysis found no errors or warnings, but Flutter stable reported 191 info-level deprecation notices and returned a failing status. The workflow now uses `--no-fatal-infos` so genuine warnings/errors remain blocking while existing info notices do not prevent tests. The subsequent run 50861726652 completed successfully: analysis passed and all 2,261 Flutter tests passed.

### 4.15 Plus APRS compose handoff and live channel loading (2026-12-21)
- Added a quick-compose entry point on the Plus APRS page. It collects an optional recipient and a short draft, then opens the existing HTCommander APRS Messenger with those fields prefilled. The operator reviews the actual delivery route and sends from the native Messenger; Plus does not claim to transmit or queue a message itself.
- Extended the existing `AprsMessageStation` request to accept an optional draft and an empty recipient for compose-first workflows. Existing map/contact callsign requests remain supported.
- Corrected Plus channel-library actions to call the existing native `loadChannel` bridge using the radio's actual channel ID. A tap now requests a real A/B memory selection rather than changing only the WebView's displayed frequency. Channel programming and editing remain in Classic, as the Plus page identifies.
- These changes reuse the established APRS Messenger, broker request, and radio channel-selection pathways rather than creating parallel implementations.
- Static source review completed. GitHub Actions Flutter analysis passed with zero errors and zero warnings; the full Flutter test suite subsequently passed (2,261 tests) in run 50861726652.

### 4.16 General-purpose keypad VFO B tuning (2026-12-21)
- **Implemented (source-level):** Extended the existing upstream A-only `tuneKeypadVfo` path with an explicit VFO target while preserving A as the default for existing callers.
- **Implemented (source-level):** B tuning writes its frequency/modulation/bandwidth to paired hidden slot 253, then selects `channelB=253` and `doubleChannel=2` in the same settings write. Tuning A while B is selected similarly selects A when dual-channel mode is active.
- **Implemented (source-level):** The last regular B memory is retained and restored by the B-side VFO exit path. Loading a regular channel through the Plus channel library continues to use the existing native channel-selection workflow.
- **Separated from APRS:** When APRS is assigned to B, Plus continues to use the dedicated APRS memory write/readback workflow; general free-tune does not replace the APRS memory record.
- **Tests added:** Radio transport tests cover writing slot 253, selecting B, broker event targeting, and restoring the saved B memory. The Plus tuning helper test covers B-side band validation and dispatch.
- **Validation caveat:** Slot 253 is inferred as the paired B-side slot from the reserved VFO ID range and the existing two-side settings model. These tests prove the emitted protocol writes, not that every supported radio firmware accepts slot 253. Physical VERO radio testing is required before treating B free-tune as hardware-verified.


### 4.17 RepeaterBook access from Plus (2026-12-21)
- **Implemented (source-level):** Replaced the illustrative repeater sample list and nonfunctional import controls with a direct RepeaterBook search action in the Plus channel library.
- **Reused upstream:** Plus opens the existing `RepeaterBookDialog` and `RepeaterBookClient`, preserving the API-token requirement, live search, open/on-air filtering, distance sorting, map/list views, radio frequency capability checks, and staged channel assignment. The dialog dispatches writes but closes before radio readback, so the assignments are not confirmed by this workflow. No parallel RepeaterBook client or sample database was added.
- **Location:** Search ordering uses live serial GPS when fixed, then radio position, then the configured manual station location.
- **Validation:** Source integration passed Flutter CI analysis and automated tests in run 50861726652. Live API access and actual radio channel writes still require runtime validation.

### 4.18 Plus channel library empty states and live-memory clarity (2026-12-21)
- **Implemented (source-level):** The channel library now distinguishes a disconnected radio, a connected radio with no reported memories, and a search with no matches. Each state explains the next useful action rather than showing the same generic empty message.
- **Implemented (source-level):** The header reports the live saved-memory count, and channel rows are built with safe text nodes rather than interpolating radio-provided names into HTML. A/B load actions remain connected to the existing native channel-selection bridge.
- **Validation:** Flutter CI analysis and tests passed in run 50861726652. Runtime behavior remains to be checked in the app with a connected radio and populated channel list.

### 4.19 Plus radio connection shortcut (2026-12-21)
- **Implemented (source-level):** The Plus header and Settings “Connect” actions now dispatch HTCommander's existing RadioConnect request when disconnected, opening the native radio picker. When already connected, the same action opens the existing radio controls for management or switching.
- **Rationale:** The previous Plus button always navigated to Classic, despite being labeled “Connect.” This now matches the visible action while reusing the upstream connection flow.
- **Validation:** Flutter CI analysis and all 2,261 automated tests passed in run 50861726652. Bluetooth discovery and connection still require runtime testing on a supported device.

### 4.20 Radio-first landing screen (2026-12-21) — superseded
- This interim change made the A/B radio console the default landing screen. It was reverted after review because it departed from the original VERO-inspired Home dashboard concept.


### 4.21 Restore the VERO-inspired Home dashboard as the default (2026-12-21)
- **Implemented (source-level):** Plus now opens on Home by default, with weather, nearby APRS stations, activity, recent messages, and contacts visible on the dashboard. Radio remains a separate destination for hands-on A/B tuning and controls.
- **Persistent frequencies:** The compact A/B frequency strip remains at the top across pages and can be disabled in Display preferences, matching the VERO concept.
- **Layout behavior:** The active navigation state, layout-editor fallback, page-removal return path, and reset-to-default return path now consistently use Home.
- **Rationale:** This restores the intended VERO-inspired at-a-glance dashboard rather than treating Plus as a radio-console-first interface.
- **Validation:** Source change committed and passed Flutter CI analysis plus the full automated test suite in run 50861726652. Device runtime validation remains outstanding.


### 4.22 Plus PTT and audio controls (2026-12-21)
- **Implemented (source-level):** Plus exposes the existing radio audio channel's enable/disable lifecycle, separate radio-speaker and software receive-volume controls, receive mute, and the shared microphone-gain setting.
- **Implemented (source-level):** PTT readiness and live transmit/drain status are published by the existing Comms controller. Plus disables PTT unless HTCommander's transmit permission, radio connection/audio state, microphone support, VFO-A voice-channel assignment, radio lock, and APRS hardware-TNC arbitration permit it.
- **Reused upstream:** Microphone capture, PTT VFO-A preparation/readback, voice PCM framing, audio pacing, and the post-release drain remain in HTCommander's existing Comms/RadioAudio pipeline.
- **Validation pending:** Automated analysis/tests and app/device runtime checks are required; no physical VR-N7500 PTT/audio test is claimed.

### 4.23 Plus APRS messaging and map entry points (2026-12-21)
- **Implemented (source-level):** The APRS page now leads with a live station-position preview and a direct action to open HTCommander's full interactive geographic Map tab. The preview uses received RF and APRS-IS position history, centers on a current GPS fix when available, and labels itself as a relative preview rather than pretending to be a street map.
- **Implemented (source-level):** Recent APRS activity rows offer a message action, and recent incoming/outgoing messages offer Reply or Conversation actions that open the existing APRS Messenger.
- **Implemented (source-level):** Quick compose collects recipient, message text, and delivery choice (Automatic, RF only, APRS-IS only, or RF and Internet), then passes the selected policy into the existing Messenger. RF digipeater routing continues to use the saved APRS route; no separate Plus packet sender or parallel transport was introduced.
- **Reused upstream:** Existing APRS conversation threading, message encoding, RF/APRS-IS transports, acknowledgement/rejection tracking, history, and map markers/details remain authoritative in HTCommander.
- **Tests added:** Delivery-policy bridge parsing accepts only the four supported choices and rejects malformed values.
- **Validation pending:** Flutter CI and Android runtime checks; the interactive map uses the existing native Map tab and its configured tile source.

- **2026-12-21:** Cross-referenced the original pre-hardware checklist against the current source tree, automated tests, and CI. Replaced it with a seven-step remaining pre-hardware list and moved source-implemented A/B controls, PTT/audio, NOAA, Home radio-fed behavior, APRS operation, connection/recovery, and radio-dependent handoffs into Section 9.3 for actual-radio testing. Recorded that CI analysis passed on run 50909737957 while the full test suite and Android build were still pending at audit time.

## Meshtastic integration — deferred pending legal reuse review (2026-12-21)

- **Status: Back burner / not in the near-term Plus delivery scope.** A working HTCommander.plus product takes priority.
- **Hard condition for reconsideration:** Meshtastic may be added only if an appropriate official Meshtastic implementation or library can be reused under licensing terms compatible with the project's distribution goals.
- **Explicitly prohibited:** If that reuse path is not legally available, do not write a new PhoneAPI implementation, BLE transport, protobuf/protocol stack, packet/NodeDB/ACK handling, or a clone of the official app to work around the license. Do not substitute a homegrown integration. Leave Meshtastic out of Plus.
- The official `meshtastic/meshtastic-sdk` is GPL-3.0-or-later and pre-1.0; the official Android app is GPL-3.0. Any candidate requires a documented license and compatibility review before adoption.
- Do not spend implementation time on Meshtastic monitoring automation while the feature is deferred. If a suitable official reuse path is later confirmed, revisit upstream version monitoring and reviewed updates as part of that implementation plan.
- No Meshtastic integration or monitoring automation is implemented or claimed. See [MESHTASTIC_INTEGRATION.md](MESHTASTIC_INTEGRATION.md) for the detailed stop condition.

### CI validation finding — run 50909737957 (2026-12-21)

- **Run result:** GitHub Actions run [50909737957](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50909737957) checked out commit `2986db989ac14b1770b4c389142a526c9c6d4ad7`. Dependency resolution and `flutter analyze --no-pub --no-fatal-infos` passed. The complete Flutter test suite failed one test: `src/test/xara_radio_latency_test.dart`, “a link with 750 ms radio lag and key-up loss keeps its control codes.” The failing assertion observed two non-accepted control-code verdicts where the test allows at most one. The suite otherwise progressed through 2,312 passing tests; five tests were skipped. Treat this as an unresolved test failure, not proof of a production XARA defect until reproduced and traced.
- **Build status:** Android setup/build/artifact steps were skipped because this was not a manual `workflow_dispatch` run with `build_android_apk=true`. This run does not satisfy the APK requirement in Task 4.
- **Freshness:** The development branch is 82 commits ahead of the tested commit. This run is historical evidence only and does not validate the current branch head.
- **Next action:** Reproduce the XARA timing failure on the current branch, compare the changed test harness against upstream, determine whether the cause is simulator timing or modem behavior, then fix the cause and rerun the full suite. Do not weaken the assertion merely to obtain a green run. After Tasks 1–3 and the full audit fixes are ready, dispatch CI with Android APK build enabled and retain the artifact.
- **Checklist status:** Task 4 remains **blocked / incomplete**. Static analysis passed for the tested commit; full tests failed; Android APK build and upload were not run.

### WXBOT scheduler and reply-gate audit follow-up (2026-12-21)

- **Resolved by current source:** `AprsTab.onTabVisibilityChanged(false)` cancels the Classic WXBOT timer while the APRS tab remains mounted offstage for decoding. It re-arms only when the tab becomes visible. Plus's own scheduler uses `widget.deviceId` and `selectedPlusWxBotRadioDeviceId`; it skips if that selected radio is disconnected or lacks an APRS memory, rather than searching another connected radio.
- **Resolved by current source and tests:** shared `isMatchingWxBotRfReply` accepts only exact `WXBOT` or canonical `WXBOT-0` through `WXBOT-15`; prefix collisions such as `WXBOTX`, malformed/zero-padded SSIDs, and out-of-range SSIDs are rejected. Both Classic and Plus call this shared predicate.
- **Resolved by current source:** Both `AprsTab` and `VeroBasicView` subscribe to `AprsSendError` and clear the pending gate only when the error's `requestId` matches their active WXBOT request, avoiding both stale five-minute locks and unrelated-send interference.
- **Resolved by current source:** `AprsTab._configureWxBotAuto` cancels and clears the previous timer before validating the new preference, and explicitly sets `_wxBotAutoEnabled = false` for a non-map value. A malformed/reset preference therefore cannot leave an older timer running.
- **Remaining test gap:** Pure tests cover interval normalization, pending expiry, exact RF-reply matching (including prefix-collision and SSID cases), and selected-radio helper decisions. Mounted Plus/Offstage Classic lifecycle and request-correlated send-error handling still lack dedicated widget-level tests. Source paths are corrected, but full behavior remains subject to the current CI run and later device testing.

### Global AllowTransmit ingress audit — source remediation (2026-12-22)

- **Original classification:** inherited upstream safety gap affecting shared voice-PCM producers, not a Plus-introduced regression.
- **Current Plus source:** `RadioAudio._onTransmitVoicePCM` now checks the global permission at the shared ingress, blocks new PCM/key-up when disabled, and still permits a hold-release so a producer can unkey. Disabling permission updates the ingress gate and cancels active engine TX. Native `Radio` independently blocks new TNC data, clears pending fragments on permission-off, and rechecks permission before handing off each queued fragment.
- **Producer/UI consistency:** `CommsTab._canSend`, `_canSendMedia` and `_canMorseLive` all include the permission state; AllStar and Morse producers remain protected by the shared ingress even when their own handlers do not duplicate the setting check. `FileTransferHandler._available` now uses the same fail-closed parser and treats an unset permission as disabled.
- **Regression evidence:** `transmit_permission_test.dart` covers supported true/false values, unset/null fail-closed behavior, rejection of PCM and key-down while disabled, permitted hold-release, and accepted payloads when enabled. These changes are committed but the current CI run has not yet completed; physical-radio TX validation remains pending.
- **Upstream comparison:** the same shared PCM-ingress gap was present in upstream HTCommander at the time of the audit. The Plus branch now contains a compatible local remediation; no claim is made that upstream has merged it.

### Credential storage upstream comparison — expanded native secret coverage (2026-12-22)

- **Original classification:** inherited upstream security gap in the shared DataBroker secret allowlist, not a Plus-introduced regression.
- **Current Plus source:** the native secret allowlist now includes the application credential settings for RepeaterBook, Agent, mail, EchoLink, Winlink, AllStar, web server, APRS.fi, APRS-IS, and Home Assistant. `AprsIsPasscode` was the final scalar AppSettings credential found missing and has been added. On platforms with a native secure store, startup migration reads encrypted values, migrates legacy plaintext only after a successful secure write, and removes the plaintext preference/backup copy only after success. Normal persistence likewise retains the legacy copy when secure persistence fails.
- **Platform boundary:** web or platforms without a native secret store keep credential values in memory for the current session only; DataBroker deliberately neither loads legacy plaintext browser preferences nor persists new credential values in plaintext. Do not describe those environments as encrypted at rest or as having durable credential storage.
- **Regression evidence:** HostBridge tests now assert the APRS-IS passcode is classified as a credential and is not synchronized to browsers. Secret-store migration failure injection and full cross-platform credential tests remain useful follow-up coverage. The source changes await the current CI run.

### Audio Clips parity audit — inherited Flutter-port feature gap (2026-12-21)

- `docs/Voice-Clips.md` describes the upstream HTCommander Audio Clips workflow: record short voice clips, name/save them, adjust playback level, play locally, and transmit later. The current Flutter `AudioTab` and `CommsTab` do not implement a saved clip library or record/name/replay/transmit workflow. A source comparison with `Ylianst/HTCommander:main` confirms the Flutter upstream files are also missing it. This is an **inherited Flutter-port feature gap**, not a Plus-only regression, but the documentation currently implies a capability the Flutter app does not provide.
- **Recommended remediation:** Implement a small, native clip library using the existing microphone capture/audio pipeline, persistent local file storage, and existing `TransmitVoicePCM` transport; include record, name, preview/play locally, delete, and transmit actions. Keep the same global transmit-permission and radio-lock gates as all other PCM producers. Do not create a second radio/audio transport. Add tests for persistence, playback/transmit conversion, cancellation, and permission changes. Until implemented, mark the docs as unavailable in the Flutter app rather than implying it is present.
- **WAV input limitation:** The existing Comms file picker accepts only WAV and the decoder converts it to 32 kHz mono PCM. MP3 is not accepted by this path. This is a documented capability limitation, not by itself a protocol defect; include MP3 support only if the product scope requires it and reuse a maintained decoder with a compatible license.

### Plus VFO power-control audit — free-tune behavior (re-audited 2026-12-22)

- **Current source behavior:** VFO snapshots report a null power level when the selected VFO has no loaded memory-channel record. The Plus wrapper disables the selector and displays that power requires a loaded memory channel; fixed-power memory channels are also non-editable. The native `setPower` bridge rejects a missing memory-channel record with a clear message.
- **Decision boundary:** the UI intentionally does not expose the dedicated two-bit VFO power fields for free-tune slots. The prior source finding that free-tune displayed an editable Low setting is stale and has been resolved by disabling that control. If free-tune VFO power support is reconsidered, reuse the existing settings bitfield model and prove firmware semantics before exposing it.
- **Power levels:** keep the user-facing L/M/H model. Do not infer a fourth supported level from the two-bit encoding; actual wattage and behavior remain subject to physical VR-N7500 validation.

### Dependency licensing and reproducible-resolution audit (2026-12-21)

- **High — `flutter_blue_plus` has a non-standard commercial license:** the CI-resolved dependency is `flutter_blue_plus 2.3.17` (recorded in the lockfile artifact for source commit `3afd06962272a39c34541a351491b0a26331a5af`), and `BluetoothService` uses it for BLE discovery/connection. The current package license requires a commercial license for any for-profit use by an individual or organization; personal, registered nonprofit, and educational use are exempt. The code currently passes `License.nonprofit` to `device.connect`, so this setting is only appropriate for those exempt uses and must not be treated as a blanket commercial authorization. The license also permits a limited build-time license ping. This is not GPL, but it is a distribution/commercial-use constraint and must not be treated as MIT/BSD. Sources: [2.3.17 package license](https://pub.dev/packages/flutter_blue_plus/versions/2.3.17/license), [2.3.17 changelog](https://pub.dev/packages/flutter_blue_plus/changelog), [official license terms](https://github.com/chipweinberger/flutter_blue_plus/blob/master/packages/flutter_blue_plus/LICENSE.md). Before any for-profit distribution or development, obtain the required license or evaluate a technically compatible alternative; do not blindly downgrade because the current app uses newer APIs/platform packages.
- **High — dependency resolution is not reproducible:** `src/.gitignore` ignores every `*.lock`, and no tracked `src/pubspec.lock` exists. The app's caret constraints can therefore resolve different versions and licenses on later CI/builds. This is an upstream-inherited ignore rule, but Plus should override it for the app: track `pubspec.lock`, remove the blanket lock-file ignore or add an explicit exception, and use the lockfile in CI/release builds. This also prevents silent dependency/license drift.
- **Copyleft/permissive dependency notes:** `libserialport` is a Dart FFI binding to the LGPL-3.0-or-later `libserialport` C library; confirm the native library is dynamically linked/deployed with the required LGPL text and relinking rights on every supported desktop platform. `enough_mail` and `bluez` are MPL-2.0 dependencies; keep their notices and publish any modifications to those packages under MPL. Checked vendored forks carry MIT, Apache-2.0, BSD-style, or Unlicense notices (`audioplayers_darwin`, `record_darwin`, `desktop_drop`, `flutter_tts`, `flutter_pcm_sound`, `geolocator_apple`, `firebase_messaging`). No GPL/AGPL package was identified in this focused dependency check, but the full transitive package/native-binary license inventory is still pending.
- **Attribution packaging:** root `LICENSE` is Apache-2.0 and `PLUS-LICENSE` adds attribution requirements for original Plus material. No `NOTICE` or aggregate `THIRD_PARTY_NOTICES.md` was found under `src/`; verify the generated app license page/Flutter `NOTICES` asset includes all transitive and vendored notices plus the Plus attribution before publishing. Do not claim the licensing audit complete until Android APK and desktop bundles are checked.
- **RepeaterBook application identity check:** `RepeaterBookClient.userAgent` still identifies the upstream `mprattmd/HTCommander` repository and the upstream maintainer's email. The client comments say RepeaterBook requires the User-Agent to exactly match the approved application registration. This is inherited upstream behavior and may be valid if Plus is an authorized continuation using the same registration; if Plus is distributed as a separate app, confirm that permission or register a Plus-specific identifier/contact before release. Do not silently impersonate the upstream maintainer or change the string without coordinating the API registration.
- **Resolved in current source — Plus attribution:** `src/lib/dialogs/about_dialog.dart` now includes the exact required credit, “Original HTCommander.plus Plus interface and contributions: Nick Duda, N9ASE”, as a visible entry in the scrollable About credits. This closes the source-level attribution omission. Still verify that the credit is present in packaged Android and desktop builds and remains readable at narrow/mobile widths; binary notice aggregation and full third-party license verification remain separate release gates.

### Radio lock enforcement audit — WriteChannel event bypass (2026-12-21)

- **Severity: Medium / P2; inherited upstream radio-operation integrity gap.** `Radio._onWriteChannelEvent` accepts every `WriteChannel` event and calls `setChannel` without checking `_lockState`. In the same class, channel selection, `WriteSettings`, `SetAprsPath`, region changes, VFO switching, and several other configuration paths explicitly reject changes while locked. The lock is used during active operations such as APRS/Winlink and satellite tracking; a channel edit, RepeaterBook assignment, or Plus power write can still reach the radio while that lock is active. Source comparison confirms the same missing guard in `Ylianst/HTCommander:main`.
- **Required fix:** Audit all `WriteChannel` producers and their lock expectations, then reject UI-originated `WriteChannel` events centrally while a conflicting lock is active. Preserve internal lock setup/tuning operations that call `setChannel` directly; do not put a blanket lock check inside `setChannel`, because `_onSetLockEvent` uses it before publishing its new lock. Add tests showing UI writes are rejected during APRS/Winlink/satellite locks, accepted when unlocked, and internal lock setup still works. If a specific lock usage legitimately permits a channel write, document and narrowly allowlist it.

### Transmit permission enforcement remediation — implementation in progress (2026-12-21)

- **Code changes committed, validation pending:** the shared `RadioAudio._onTransmitVoicePCM` ingress now reads the global `AllowTransmit` setting fail-closed and rejects late PCM/key-up requests while disabled, while still forwarding an explicit hold-release (`hold: false`) so an already-keyed transmitter can unkey. Disabling permission sends `cancelTx` to the audio engine.
- `Radio` now observes global `AllowTransmit`, cancels its hardware-TNC fragment queue when disabled, rejects any attempt to start the next fragment while disabled, and ignores late voice-hold assertions while still accepting hold release. This prevents an already queued frame from starting its next fragment after an ACK once permission is revoked; a fragment already handed to the radio cannot be recalled.
- `CommsTab` now defaults to transmit-disabled when the setting is absent/malformed and includes the permission in media-send and live-Morse eligibility. Existing PTT UI gates already read the same state.
- Added regression tests for revoking permission while a TNC frame is queued and while a multi-fragment frame is in flight. GitHub Actions run [50924416266](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50924416266) was triggered for the test change and was still running at the time of this note. Do not mark the Critical finding resolved until CI passes, the complete PCM-ingress behavior is tested, and code review confirms all transmission paths remain covered. Physical RF testing is still required for end-to-end confirmation.

### WXBOT scheduler ownership and exact reply matching remediation (2026-12-21)

- **Code changes committed; validation pending:** `AprsTab` now stops its Classic automatic WXBOT timer whenever `TabVisibilityStateMixin` reports that the APRS tab is offstage, and re-reads the saved preference/restarts the timer when the tab becomes visible. The timer callback also checks visibility to close the cancellation race. This keeps the hidden APRS decoder/snapshot active while ensuring the visible Plus screen is the only automatic scheduler in the Plus layout. Malformed/missing preferences now cancel and disable an existing timer instead of returning early.
- Both Classic and Plus now use the shared `isMatchingWxBotRfReply` predicate. It accepts only exact `WXBOT` or `WXBOT-0` through `WXBOT-15` callsigns and rejects prefix collisions such as `WXBOTX`. Added tests for valid and invalid callsigns/SSIDs.
- The shared `AprsSendError` event still lacks request correlation, so a failed automatic request can continue to hold the WXBOT pending gate until timeout. That remains open and is not covered by these changes.
- CI run [50924789231](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50924789231) was running for the exact-callsign test commit when recorded. Keep these items open until the current branch's CI passes and the dual-scheduler lifecycle is covered by a widget/integration test.

### WXBOT request-failure correlation remediation (2026-12-21)

- Added optional `requestId` to `AprsSendMessageData` and its JSON serialization so the identifier survives DataBroker/host-bridge transport. The APRS handler now includes that identifier on `AprsSendError` when validation or outbox persistence fails.
- Classic APRS and Plus automatic/manual RF WXBOT requests now assign a unique per-request ID. Each view releases the shared five-minute pending gate only when an error carries the ID of its own outstanding WXBOT request; unrelated APRS send failures do not clear it. APRS-IS-only manual requests do not create an RF pending gate.
- Added serialization tests for new and legacy payloads. These changes are committed but not yet validated by a completed CI run; the earlier CI attempts were cancelled by subsequent commits. Keep the WXBOT pending-gate finding open until the latest branch passes the complete suite and the event flow is verified.

### Transmit permission policy centralization (2026-12-21)

- Consolidated the permission parser and shared-PCM ingress decision into `src/lib/radio/transmit_permission.dart`. Missing, malformed, and unsupported values fail closed. The only exception while disabled is an explicit `hold: false` payload, which is required to release PTT/key-up safely; PCM and hold assertions remain blocked.
- Applied the same parser/default to `Radio`, `RadioAudio`, `CommsTab`, `AprsTab`, and the Plus automatic WXBOT sender. This removes the prior mismatch where Radio defaulted to disabled but Comms/APRS UI paths defaulted to enabled.
- Added unit tests for explicit permission values, PCM rejection, key-up exception, and enabled transmission; added a TNC regression case for disabled permission in addition to queue/in-flight cancellation tests.
- **Still pending:** CI has not completed against the latest code. No physical radio test has yet confirmed key-up, queued PCM cancellation, or the boundary between a frame already handed to the radio and fragments not yet sent.

### BluetoothService shutdown resource audit (2026-12-21)

- **Severity: Medium / P2; inherited upstream lifecycle leak.** `BluetoothService.dispose()` previously disposed the `Radio` instances and control transports but did not dispose the `_radioAudioInstances` map. Each `RadioAudio` owns audio data/connection stream subscriptions, a background audio-engine isolate, and an RFCOMM audio channel. On service/app shutdown, those resources could outlive the service until the transport or process happened to close them. The same omission exists in `Ylianst/HTCommander:main`.
- **Fix committed:** `BluetoothService.dispose()` now awaits every `RadioAudio.dispose()` and clears the map before disposing the Radio instances and control transports. This follows the same ordering already used by explicit disconnect and unexpected-disconnect cleanup. Automated lifecycle validation is still pending; physical/audio shutdown verification remains part of the integration test milestone.

### Bluetooth Classic partial-connect cleanup audit (2026-12-21)

- **Severity: Medium / P2; inherited upstream connection-recovery defect.** `BluetoothClassicTransport.connect()` sets `_connectedDevice` and publishes `connected` before opening the native RX stream. If `getDataStream(...).listen(...)` or another later step throws, the catch previously changed Dart state to disconnected but did not close the native socket or clear `_connectedDevice`/the stream subscription. The `finally` block then cleared `_connectingAddress`; subsequent `dispose()` calls `disconnect()`, which sees neither address and returns without native cleanup. The same code existed in upstream `Ylianst/HTCommander:main`.
- **Fix committed:** the catch now cancels any partial RX subscription, clears Dart connection state, and attempts a bounded native disconnect before reporting failure. Cleanup errors are logged without masking the original connect failure. Hardware/plugin failure-injection testing is still needed; do not mark the connection lifecycle audit complete yet.

### Secure credential migration/write-failure remediation (2026-12-21)

- **Code changes committed; validation pending:** `SecretStore.write` now returns a success boolean instead of swallowing plugin/keychain exceptions as if the write succeeded. `DataBroker.loadSecrets` removes a legacy plaintext preference only after a successful encrypted migration. Normal secret persistence now awaits the secure-store result and removes the legacy copy only after success; on failure it retains the recoverable legacy value and logs the failure.
- This prevents a transient Keychain/Keystore/plugin write failure from deleting the only recoverable credential during migration or update. A newly entered credential with no legacy copy still requires visible UI error reporting if secure persistence fails; that behavior remains to be completed/verified. Failed secure deletion also needs explicit user-facing handling so a credential is not falsely reported as deleted.
- The secret allowlist remains limited to `RepeaterBookToken`, `AgentApiToken`, and `MailServerPassword`; a full inventory of all credential-bearing settings and supported-platform fallback policy is still required. Do not mark the credential security finding resolved until those gaps and tests are addressed.

### CI validation correction — WXBOT matcher (2026-12-21)

- The first current-branch analyzer run found a malformed WXBOT matcher edit. The matcher was rewritten using explicit callsign/SSID parsing instead of a regex expression. The next analyzer run found stale trailing text left from the earlier edit; that duplicate tail was removed. These are implementation defects introduced during this remediation, not upstream findings. The latest commit is queued in CI run [50926996407](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50926996407); do not count the WXBOT work as validated until that run completes and the full suite passes.

### Static analysis cleanup (2026-12-21)

- After repairing the WXBOT matcher, CI analysis found one warning treated as a failure: an unused `aprs_conversation.dart` import in `VeroBasicView`. Removed it. Also made the APRS tab's initial permission read use the same shared fail-closed parser as the other paths, including bool/string values. Latest branch validation is queued in [CI run 50927237630](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50927237630).

### Expanded credential inventory — additional secrets outside secure-store allowlist (2026-12-21)

- Further source tracing found additional persisted credentials that are **not** in `DataBroker._secretKeys`: `WinlinkPassword` (used by `WinlinkClient` for password challenges), `AllStarWtToken`, `AllStarPassword`, and `AllStarNodePassword`. These should be migrated to the secure store with backward-compatible migration. They are simple string values and can use the current string secret path.
- A more complex case exists in the persisted `AllStarNodes` collection: `AllStarNode.iaxSecret` is serialized into each node's JSON (`Secret` field). Do not add the whole list to the current secret allowlist yet: `_persistSecret` currently converts non-strings with `toString()`, and `loadSecrets` currently restores secrets as strings, which would break the list's runtime type. A typed JSON-secret encoding/decoding migration or a separate per-node secret store is needed.
- `EchoLinkClient` accepts a `localPassword`, but the persisted source/key was not yet identified; continue tracing before deciding whether it is a stored credential.


### Radio lock enforcement remediation — WriteChannel event bypass (2026-12-21)

- **Fix committed; validation pending:** the central `Radio._onWriteChannelEvent` handler now rejects channel-write broker events while any radio lock is active. Internal lock setup remains valid because it calls `setChannel` directly; the guard is intentionally at the UI/event boundary rather than inside the shared low-level method.
- Added a regression test that acquires an APRS lock, verifies a `WriteChannel` event produces no transport write, unlocks, then verifies the same event is accepted. This is an **inherited upstream defect** fixed in the Plus branch.
- Keep the finding open until the full Flutter suite and Android debug build pass. Also audit other broker-level mutation events for equivalent lock bypasses; this targeted fix does not claim the entire lock surface is complete.


### Follow-up lock-surface review — adjacent radio controls (2026-12-21)

- The WriteChannel bypass has been guarded, but a first-pass scan of the other event handlers found adjacent operations that deserve explicit policy review before calling lock enforcement complete:
  - FM broadcast mode/frequency/seek and SetBssSettings were subsequently guarded while a radio operation lock is active, with a regression test covering rejection and post-unlock operation. This is an inherited upstream lock-bypass defect fixed in Plus; validation remains pending.
  - SetRadioPower remains intentionally available during a lock so the operator can always power the radio down; power-off safety should take precedence over the operation lock.
  - SendRawCommand deliberately forwards raw framed commands and can bypass high-level lock checks. It is used by the hosted web/diagnostic bridge, so any restriction must preserve legitimate firmware and diagnostic workflows.
- VFO switching itself is already guarded inside switchVfo / selectVfo; the event handler delegates to those methods. ChannelChangeVfoA/B, SetRegionName, and SetAprsPath also already have lock checks.
- **Status:** FM/BSS lock enforcement implemented with tests; validation pending. Raw-command forwarding remains an unresolved policy review because it supports hosted/diagnostic workflows. Audit every raw-command producer and constrain only unsafe high-level entry points without breaking legitimate firmware and diagnostics.


### Credential inventory update — EchoLink password source identified (2026-12-21)

- The EchoLink credential source is now confirmed: `EchoLinkManager` reads device-0 `EchoLinkPassword` from the DataBroker and passes it as `EchoLinkClient.localPassword`. It is a persisted credential and belongs in the secure-store allowlist alongside `WinlinkPassword`, `AllStarWtToken`, `AllStarPassword`, and `AllStarNodePassword`.
- The four AllStar/Winlink string keys and EchoLinkPassword are suitable for the existing string-secret migration path. `AllStarNodes` remains a separate typed-data problem because each saved node can embed its own IAX secret in serialized JSON.
- **Status:** inventory confirmed; secure-store allowlist expansion and migration tests remain pending. Do not mark the credential audit complete yet.


### Hosted WebSocket radio partial-connect cleanup (2026-12-21)

- **Severity: Low / P3; Plus-specific cleanup risk, not yet a confirmed runtime defect.** `BluetoothService.connectToHostRadio()` assigns `_hostRadioDeviceId` and `_hostTransport` before completing setup, then creates/registers the `Radio` and awaits `radio.connect()`. Its catch returns null without clearing partially assigned fields or disposing partially created objects. However, `WebSocketRadioTransport.connect()` intentionally treats an ordinary socket-handshake failure as a persistent session and schedules reconnect, so a network outage alone does not enter this catch and the retained transport may be correct. The remaining risk is an exception during setup or `radio.connect()` after fields/subscriptions have been installed; in that case a later call can reuse a partially initialized session. The settings-forwarding callback and mail-forwarding subscriptions may also remain installed after such an exception.
- **Required next step:** inspect the full `Radio.connect()` failure contract and add a focused test that forces an exception after transport/session initialization. Only then decide whether to roll back the session or preserve a reconnecting transport. Any cleanup must remove partially registered radio state and cancel host-only subscriptions without breaking the intentional persistent reconnect behavior. Do not tear down the transport merely because its first socket handshake failed.
- **Validation:** add a test that forces an exception after transport/session initialization and verifies subsequent calls behave correctly. Also verify an ordinary WebSocket handshake failure remains in the intended reconnect loop. Keep open until tested.


### Bluetooth stream failure-state handling (2026-12-21)

- **Severity: Medium / P2; inherited upstream reliability gap.** `BluetoothClassicTransport.connect()` subscribes to the native RX stream with an `onError` callback that only logs. It does not mark the transport disconnected, cancel/replace the subscription, or provide a recovery signal to `Radio`. `Radio.connect()` subscribes to `transport.dataStream` without `onError` or `onDone`, so a transport stream failure/closure can leave the UI showing a connected radio while inbound control/status data has stopped. Verify the native plugin's error and completion semantics before deciding whether to close the socket immediately or allow a recoverable stream restart.
- `RadioAudio` has the analogous behavior for its audio data stream: `onError` only logs, and `_running` can remain true although audio reception has stopped. This is also present in the inherited architecture and needs an explicit state transition/restart policy.
- **Required validation:** add injectable stream-error and stream-done tests for Classic control RX and audio RX. Verify the UI state becomes truthful, subscriptions/resources are released, reconnect is possible, and a transient recoverable error does not unnecessarily tear down a healthy control connection. Keep open until plugin behavior is confirmed and tests pass.


### Secure-storage fallback policy by platform — current source behavior (2026-12-22)

- `SecretStore.isSupported` treats native platforms as supported and web as unsupported. When unsupported, DataBroker keeps allowlisted credentials in memory for the current session only; it does not load legacy plaintext browser preferences or persist new credentials to plaintext SharedPreferences.
- On a platform where secure storage is nominally supported but a runtime write fails, DataBroker retains any legacy plaintext value for recovery and does not claim the new value was durably stored. The new value remains in memory for the current session; user-visible save-failure feedback is not yet established.
- **Remaining validation:** test Android Keystore, iOS/macOS Keychain, Windows DPAPI, Linux Secret Service, hosted-web forwarding, and runtime plugin failure. Add clear user-visible feedback when a credential cannot be durably saved.

### Android distribution identity and signing audit (2026-12-21)

- **Release decision required before distribution:** Android `applicationId` remains `com.meshcentral.htcommander`, the upstream identity. If Plus is intended to install alongside the upstream app or be distributed as a distinct product, it needs a distinct application ID and matching Firebase/app-link configuration. If Plus is intended as a replacement/updater, package identity and signing-key compatibility must be explicitly resolved; changing the ID casually would break upgrades and Firebase registration. Do not change this without the user's distribution intent.
- **Release signing risk:** `src/android/app/build.gradle.kts` falls back to the debug signing config when `android/key.properties` is absent. This is convenient for local builds, but a release APK built without a production keystore is not a distributable production artifact. CI currently only builds a debug APK on explicit manual dispatch; a release pipeline must fail closed when production signing material is missing and must never expose signing secrets in logs/artifacts.
- Manifest declares BLE scan/connect, legacy Bluetooth, coarse/fine location, internet, microphone, and notifications permissions. Audit runtime request flows and Android 12+/13+ behavior on physical devices; declarations alone do not establish correct user consent or runtime handling.
- **Status:** package identity is a product decision; production signing and runtime-permission validation remain release gates.


### Secure credential allowlist expansion (2026-12-21)

- Added `EchoLinkPassword`, `EchoLinkProxyPassword`, `WinlinkPassword`, `AllStarWtToken`, `AllStarPassword`, and `AllStarNodePassword` to the OS-secure-storage allowlist. These are simple string credentials and fit the existing SecretStore migration mechanism.
- Confirmed the EchoLink proxy password is separately persisted and must be protected; it was missing from the first credential inventory and has now been included.
- `AllStarNodes` still contains per-node IAX secrets inside structured serialized node records. It is intentionally not added to the string allowlist; a typed secure-record migration is required to protect those secrets without breaking node metadata or legacy migration.
- **Validation pending:** full Flutter tests currently fail in unrelated existing widget tests and one existing radio-status fixture. Static analysis passed. Add dedicated migration/read/write/failure tests for the newly allowlisted keys before closing this finding.


### CI failure triage — fail-closed transmit defaults and APRS-on-B fixture (2026-12-22)

- The failed full-suite run exposed a test-fixture mismatch caused by the intentional fail-closed `AllowTransmit` default: several widget tests expected an active message composer without explicitly granting transmit permission. APRS composer visibility is correctly gated by that permission. Updated the APRS/Comms widget test setup in `chat_retention_test.dart`, `message_composer_layout_test.dart`, `winlink_aprs_test.dart`, and the OTA conversation group to opt in explicitly; tests that exercise the disabled state still set permission to 0.
- The existing APRS-on-B queue test used status frames ending in `B5EB` / `85EB`, which decode as channel A (14), despite asserting channel B (15). Corrected the B-receive and B-idle fixtures to the established B-channel frames `B4FB` / `84FB`, consistent with `radio_dual_watch_test.dart`. This was a test-fixture defect, not a radio runtime regression.
- The first failed run had 30 test failures, including unrelated widget tests and the bad B-channel fixture. Static analysis passed. A new full CI run is in progress for the explicit-permission test setup and corrected frame fixtures; do not close any validation gate until it finishes.


### Radio lock-surface follow-up — FM and BSS controls (2026-12-22)

- Added lock checks to FM broadcast mode, frequency, seek-up, seek-down, and BSS settings broker handlers. These are configuration/control mutations that can interrupt or alter the radio operation protected by an APRS/Winlink/satellite lock.
- Added regression coverage verifying all five operations produce no transport writes while locked and that FM mode plus BSS writes work again after unlock. `SetRadioPower` remains intentionally exempt so the operator can always power down; status queries remain allowed.
- This is an inherited upstream defect fixed in Plus. Keep validation pending until CI completes.


### Raw GATT bridge safety enforcement (2026-12-22)

- **Severity: High / P1; inherited upstream/common integration gap.** The hosted WebSocket bridge accepts authenticated raw GATT command frames and dispatches them as `SendRawCommand`. The host handler already blocked raw `HT_SEND_DATA` when `AllowTransmit` was disabled, but the central `Radio` raw-command handler previously forwarded every valid frame without independently checking permission or the active operation lock. This meant other broker producers could bypass the host-side TX gate, and raw write commands could bypass channel/configuration locks.
- Added defense in depth in `Radio`: raw `HT_SEND_DATA` and `DO_PROG_FUNC` (which can trigger a programmable PTT action) are rejected unless the shared fail-closed transmit permission is enabled; while a radio lock is active, only an explicit allowlist of basic read-only commands may pass. Mutating, unknown, and extended commands are rejected during the lock. Read-only status and configuration queries remain available.
- Added regression coverage for raw data transmission denied/allowed by permission, status reads allowed during a lock, and raw settings writes blocked during a lock.
- **Validation pending:** verify the allowlist against actual web bridge traffic and the radio firmware's command behavior, then require CI and hosted-WebSocket regression tests. This guard intentionally favors fail-closed behavior for unknown commands during an active lock.


### Web secure-storage fallback hardening (2026-12-22)

- Updated DataBroker so allowlisted secrets are never newly persisted to plaintext SharedPreferences when `SecretStore` is unsupported (currently web). They remain available in memory for the current session only. Persisted-value reads also skip legacy plaintext secret keys on unsupported platforms, preventing old browser-local values from being silently loaded back into the app.
- Hosted web mode continues forwarding device-0 secret settings to the desktop host; this change affects standalone web/other unsupported secure-store use.
- Existing legacy plaintext values already present in browser preferences are not automatically deleted by this change. A user-visible migration/cleanup policy remains open; do not claim old browser copies are erased.
- **Validation pending:** add a web-targeted test proving secrets are not read or written through SharedPreferences, and verify hosted-web forwarding still works.


### Raw programmable-function PTT follow-up (2026-12-22)

- Extended the central raw-command transmit gate to include `DO_PROG_FUNC` in addition to `HT_SEND_DATA`. `DO_PROG_FUNC` can invoke the radio's programmable main-PTT action, so guarding only data packets would leave a voice-PTT transmit bypass.
- Added a regression assertion that raw `DO_PROG_FUNC` is rejected while transmit permission is disabled. CI validation pending.


### WXBOT test timezone determinism (2026-12-22)

- The prior full-suite run also found one independent test-only timezone mismatch: the WXBOT pending-deadline test compared a UTC `DateTime` with a local-time `DateTime` created from epoch milliseconds. Updated the fixture to construct the expected timestamp with `isUtc: true`, making the assertion deterministic across runner timezones. No runtime behavior change.


### CI dependency reproducibility improvement (2026-12-22)

- Pinned Flutter CI to the exact stable toolchain already observed in the passing-analysis environment: Flutter 3.50.4 / Dart 3.14.4, rather than floating `stable` on every run.
- Added a CI artifact containing the resolved `src/pubspec.lock` after `flutter pub get`, and updated `.gitignore` to permit committing the lockfile. Next step is to retrieve the artifact from a completed run, review the dependency graph, and commit the lockfile so dependency versions are reproducible across CI and developer machines.
- **Status:** workflow change committed; lockfile artifact and lockfile commit pending. This does not by itself resolve the prior widget-test fixture failures.


### Android debug build as a continuous CI gate (2026-12-22)

- Changed Flutter CI to compile and upload an Android debug APK on every push/PR validation run, rather than only on manual workflow dispatch. This catches Gradle, plugin, manifest, and native packaging regressions continuously. The artifact is a debug build for validation, not a production-signed release.
- **Status:** workflow updated; validation pending in the next run.


### Web-server authentication credential inventory (2026-12-22)

- Found one additional persisted credential during the follow-up scan: device-0 `webServerPassword`, used by `WebServerHandler` to authenticate browser/WebSocket clients. Added it to the secure-store allowlist so it no longer persists as plaintext on supported platforms and follows the same migration path.
- Continue the key inventory against all settings and service consumers before closing the credential audit. `AllStarNodes` embedded IAX secrets remain the outstanding structured-data case.


### Additional API and integration credential inventory (2026-12-22)

- Follow-up settings/handler scan identified two more simple-string credentials: `AprsFiApiKey` (APRS.fi integration) and `homeAssistantPassword` (Home Assistant integration). Both have been added to the secure-store allowlist.
- The current simple-string credential inventory now includes RepeaterBook, Agent API, mail server, EchoLink local/proxy, Winlink, AllStar portal/node, hosted web server, APRS.fi, and Home Assistant credentials.
- Structured credentials remain outside the string allowlist: AllStar per-node `iaxSecret` values embedded in the persisted `AllStarNodes` record require typed secure-record storage/migration and compatibility tests. MeshCore channel secrets are held by the connected manager and are returned only through the explicit channel-details operation; the manager's persisted snapshot stores channel index/name/key/kind, not the secret. Keep that non-persistence property intact and verify it with a regression test if snapshot serialization changes.


### MeshCore channel secret persistence verification (2026-12-22)

- Inspected `MeshCoreManager` snapshot load/save and channel publishing. Persisted `MeshCoreChannels` snapshots contain only index, name, key, and kind; they do not contain the channel `secret`. The secret is returned only by an explicit `MeshCoreChannelDetails` request. Removed MeshCore from the outstanding persisted-secret migration list; keep the current non-persistence behavior as a security invariant.


### GPS position-update transmit gate — newly identified (2026-12-22)

- **Severity: High / P1 candidate; inherited upstream behavior.** `Radio._onGpsDataReceived` forwards enabled serial/manual/phone GPS fixes to the radio with `setPosition()` but does not check the global `AllowTransmit` permission or an active radio operation lock. The firmware BSS settings include automatic location-sharing/beacon controls, so updating the radio's position may lead to an RF beacon even while app-level transmission is disabled or another operation owns the radio.
- The raw GATT bridge guard now treats `SET_POSITION` as transmit-capable. Added central permission/lock guards to `Radio.setPosition()` and `_onGpsDataReceived`, plus regression tests for disabled permission and active lock. Keep open until CI and the firmware behavior are validated.


### AllStar credential synchronization and secure migration — source remediation (2026-12-22)

- **Original severity:** Critical / P1 host-bridge security defect. `AllStarNodes` contains per-node IAX credentials and was previously synchronized to hosted browsers.
- **Current source:** `HostBridge.isSecretSetting` explicitly classifies `AllStarNodes` as host-only. `AllStarNodeSecretStore` now migrates each per-node IAX secret to the native `SecretStore` under a stable opaque key. `AllStarManager` hydrates credentials in memory, persists node metadata without embedded secrets, and handles both `AllStarNodes` and `LastAllStarNode`.
- **Failure safety:** if any node credential migration fails, the original legacy node list is retained rather than partially scrubbed. Backup secret fields are scrubbed only after successful migration. This preserves recoverability while preventing successful migrations from leaving embedded secrets in ordinary broker state.
- **Validation gap:** current tests cover secret-free node serialization and legacy deserialization, but do not exercise the complete secure-store migration, failure-injection, backup scrub, and hosted-browser snapshot paths. Keep end-to-end security validation open until those tests execute; do not describe this as penetration-tested.

### Legacy preferences backup credential retention — source remediation (2026-12-22)

- **Simple credentials:** after successful migration into native secure storage, `DataBroker.loadSecrets()` scrubs migrated names from the desktop hourly `shared_preferences.backup.json` using a temporary file and preserves unrelated settings. Failed secure writes leave the recoverable legacy value in place.
- **Structured AllStar credentials:** `AllStarManager` calls `DataBroker.scrubAllStarNodeSecretsFromBackup` after successful migration of `AllStarNodes` and `LastAllStarNode`; partial/failed migration does not scrub the legacy backup.
- **Remaining validation:** add backup-file failure-injection and recovery tests proving no migrated plaintext credential is restored, while unrelated preferences remain intact.

### GPS position beacon permission and lock enforcement (2026-12-22)

- Added fail-closed checks before forwarding serial/manual/phone GPS fixes to the radio. Position updates are now dropped when `AllowTransmit` is disabled or a radio operation lock is active; the public `Radio.setPosition()` method independently enforces the same policy.
- Added `SET_POSITION` to the raw GATT transmit-permission gate and regression coverage for raw command rejection, direct position writes, and GPS-event forwarding under disabled permission/active lock.
- **Validation pending:** full Flutter tests and Android build must pass. Confirm the radio firmware's BSS location-sharing behavior on hardware before closing the finding.


### Android build toolchain mismatch (2026-12-22)

- **Classification: inherited upstream configuration; release-blocking build issue.** Upstream `Ylianst/HTCommander:main` and Plus both still used Gradle 8.14, AGP 8.11.1, and Kotlin Gradle Plugin 2.2.20. The pinned Flutter 3.50.4 CI SDK requires at least Gradle 9.3.1, AGP 9.1.1, and KGP 2.4.10 when applied. CI confirmed that all 2,334+ Flutter tests pass but the Android APK build failed at the Gradle minimum-version validation before compiling the app.
- **Fix committed:** upgraded the Gradle wrapper to 9.3.1, AGP to 9.1.1, and KGP to 2.4.10. Kept Java 17 and the Flutter-generated compatibility flags `android.builtInKotlin=false` and `android.newDsl=false` so existing Kotlin and legacy Android DSL/plugin integrations remain in compatibility mode during this first migration.
- **Validation pending:** rerun the complete CI workflow. If Gradle progresses beyond version validation but plugin compilation fails, resolve concrete incompatibilities rather than bypassing Flutter's dependency validation. The original issue is inherited from upstream; this upgrade is a Plus branch compatibility fix.


### Hosted WebSocket radio session cleanup (2026-12-22)

- **Classification: inherited upstream lifecycle defect; P2.** `connectToHostRadio()` assigned `_hostTransport` and `_hostRadioDeviceId` before awaiting `transport.connect()`, but its catch returned null without disposing the partially-created socket or clearing the fields. A retry could then return the stale device ID and never attempt a fresh connection. Service disposal also only disposed transports found in `_connectedRadios`; the hosted WebSocket can remain absent from that map when the host has no radio, leaving the persistent session alive.
- **Fix committed:** failed host connection now disposes the partial `Radio`/WebSocket transport, removes stale map entries, clears the hosted device ID and host setting-forwarding callback, and logs cleanup failures. Service shutdown now explicitly disconnects/disposes the host WebSocket even if it was never inserted into `_connectedRadios`, avoiding double disposal if it was.
- **Validation pending:** run static analysis/tests and verify hosted-web connect failure/retry and shutdown in a browser session. This behavior is shared with upstream; the fix is on the Plus branch.


### Plaintext backup credential retention — current source status (2026-12-22)

- Simple-string credential backup scrubbing is implemented after confirmed secure migration.
- Structured AllStar node secrets are also scrubbed from backup after all required node secrets have migrated successfully. If a migration fails, the original structured record and backup are retained for recovery.
- **Remaining test gap:** no dedicated backup-file sanitization/recovery test currently proves atomicity, preservation of unrelated settings, or failure behavior. Keep the verification task open, but the previous claim that the backup is never scrubbed is stale.

### Bluetooth EventChannel/data-stream failure handling (2026-12-22)

- **Classification: inherited upstream lifecycle gap; P2.** `BluetoothClassicMacOS` logs control/audio EventChannel errors but does not transition affected per-device streams or connection state. `BluetoothClassicTransport` logs RX stream errors without closing/disconnecting the transport, and `Radio.connect()` subscribes to transport state/data streams without `onError`/`onDone` handling. `RadioAudio` likewise logs audio data-stream errors while leaving `_running` true and the UI reporting audio active. A native event-channel failure can therefore leave stale connected/audio state with no useful RX data.
- **Remediation direction:** distinguish recoverable per-device stream errors from fatal EventChannel termination; for fatal control-channel failure, close the affected data streams and emit a disconnected state. For audio-channel failure, mark audio stopped and notify the service/UI; do not automatically disconnect the control radio unless the native channel reports the control transport itself is broken. Add injected error/done tests for control and audio paths.
- No code change yet; keep open pending a testable failure-propagation design. This is inherited from upstream, not introduced by Plus.


### Hosted browser audio context shutdown (2026-12-22)

- **Classification: inherited hosted-web lifecycle leak; P2.** `BluetoothService` owns a `HostAudioPlayer` backed by the browser Web Audio `AudioContext`, which exposes an asynchronous `dispose()` that closes the context. `BluetoothService.dispose()` did not call it, so the browser audio context could outlive the service/session and retain native/browser resources.
- **Fix planned:** await `_hostAudio.dispose()` during service shutdown and reset the host-audio-enabled state. Validate browser teardown and service recreation. No code change yet.


### Vendored Flutter plugin license presence review (2026-12-22)

- Inspected all eight packages under `src/third_party/` used by local dependency overrides: `audioplayers_darwin`, `audioplayers_windows`, `desktop_drop`, `firebase_messaging`, `flutter_pcm_sound`, `flutter_tts`, `geolocator_apple`, and `record_darwin`.
- Each vendored package contains its own `LICENSE` file. The observed licenses are permissive: MIT, Apache-2.0, BSD-style Chromium/Firebase notices, and public-domain/Unlicense-style terms. No GPL/AGPL package was found among these eight local overrides.
- This is a license-file presence check, not yet a complete distribution audit. Verify that release packaging retains these license files and reconcile the root `NOTICE`/third-party attribution inventory with every bundled dependency before release.


### Plus-specific license scope and distribution review (2026-12-22)

- The root `NOTICE` distinguishes upstream Apache-2.0 material from original Plus-specific interface/design material covered by `PLUS-LICENSE`; it correctly identifies Nick Duda, N9ASE as the required attribution. The `PLUS-LICENSE` attribution text is exact and requires a reasonably visible credit in redistributed derivatives.
- **Distribution consideration:** `PLUS-LICENSE` is a custom attribution license, not one of the standard OSI-approved open-source licenses. This may be intentional, but the project should describe itself as source-available rather than OSI open source unless the licensing strategy is changed. Do not relicense upstream or third-party code under it. Before public distribution, consider a legal review of the scope/wording and ensure the About dialog includes the exact required credit.


### Validation status update (2026-12-22)

- Latest CI run `50937853256` passed Flutter/Dart static analysis and the full Flutter test suite on the updated Android toolchain and the current stabilization fixes. Android debug APK compilation is still running; do not mark the Android build/release validation complete until the APK upload step succeeds.
- Automated tests still do not replace physical VR-N7500/VERO radio checks or browser-hosted lifecycle verification.


### Android debug build failure: file_picker 11.x plugin registration (2026-12-22)

- **Classification: inherited third-party plugin defect exposed by the Android toolchain upgrade; P1 build blocker.** CI run `50937853256` passed static analysis and all tests, then failed `:app:compileDebugJavaWithJavac` because Flutter's generated registrant referenced `com.mr.flutter.plugin.filepicker.FilePickerPlugin`, but the class was absent. Resolved dependencies show `file_picker 11.0.3`. Upstream documents this exact AGP 9 + `android.builtInKotlin=false` registration failure in the frozen 11.x line; the fix is in 12.x. See the upstream changelog and issue. 
- **Fix committed:** upgrade to `file_picker ^12.3.0` and adapt the app's four call sites to the federated API (`pickFile`/list return type and required `saveFile` bytes). Desktop save flows retain their existing copy/write behavior by creating an empty destination first, then writing the selected content. 
- **Validation pending:** rerun analysis, full tests and Android debug APK build. Pay special attention to file selection and save behavior on Android, Windows/Linux/macOS and web. Sources: upstream changelog https://pub.dev/packages/file_picker/changelog and upstream issue https://github.com/vicajilau/flutter_file_picker/issues/2200.


### file_picker 12.x dependency solver follow-up (2026-12-22)

- First upgrade attempt to `file_picker ^12.3.0` was blocked at dependency resolution: `windows_file_picker` 1.3 requires `win32 ^6.3`, while `package_info_plus 9.x` and `flutter_secure_storage 10.x`'s Windows implementation pinned `win32` 5.x.
- **Fix committed:** align `package_info_plus` to 10.2.2 and `flutter_secure_storage` to 11.2.0, which use the compatible win32 6.x dependency line. The app had already moved through secure-storage 10.x; v11's documented removal of legacy cipher paths is therefore not skipping the required v10 migration. Android minSdk is explicitly 24, consistent with secure-storage 11 and Flutter 3.35+.
- **Validation pending:** dependency resolution, analyzer, tests, Android build, and cross-platform builds. Verify Windows secure-store behavior and existing Android secret migration on upgrade.


### Plus attribution and hosted audio disposal (2026-12-22)

- Added the exact attribution required by `PLUS-LICENSE` to the About dialog: `Original HTCommander.plus Plus interface and contributions: Nick Duda, N9ASE`.
- `BluetoothService.dispose()` now closes the browser `AudioContext` through `HostAudioPlayer.dispose()` and resets the enabled flag. This addresses the previously documented hosted-browser lifecycle leak.
- **Validation pending:** CI plus a browser-hosted session teardown/recreate test. The attribution text should also be checked in the final packaged UI before distribution.


### Embedded AllStar IAX secrets in persisted node snapshots — source remediation (2026-12-22)

- **Original classification:** Plus-specific P1 credential persistence gap. `AllStarNode.toMap()` can still serialize `Secret` when explicitly requested for legacy compatibility, but current persistence paths use secret-free node maps after migration.
- **Current source:** `AllStarNodeSecretStore` stores each node secret under a stable opaque native secure-store key. `AllStarManager` migrates and hydrates both the configured `AllStarNodes` list and `LastAllStarNode`, persists metadata with `includeSecret: false`, and scrubs backup copies only after successful migration.
- **Remaining validation:** add migration tests for success/failure, restart hydration, account-auth nodes, partial-list migration, and backup recovery. Do not mark the AllStar credential audit fully verified until these tests pass.

### Radio connection watcher registration race (2026-12-22)

- **Classification: inherited upstream connection lifecycle race; P2.** Both Bluetooth Classic and BLE connection paths install `_watchTransportDisconnect()` only after awaiting `radio.connect(transport)`. A transport that drops while `Radio.connect()` is still performing its initial protocol handshake can emit its terminal state before the service subscribes, leaving the service to create/store `RadioAudio` for a dead transport. The Classic path also has a catch that logs and returns without a unified partial-connection cleanup if an exception occurs after the transport was registered.
- **Remediation:** register the state watcher immediately after adding the transport to `_connectedRadios`, before awaiting `Radio.connect`; after the handshake, verify the transport is still connected and still owned by the service before constructing `RadioAudio`. Ensure exceptions unwind radio/audio/transport registrations and state consistently. Add mock transport tests for disconnect-during-handshake and handshake exception.
- Not fixed yet; do not mark lifecycle audit complete.


### file_picker 12.x compatibility adapter implementation (2026-12-22)

- Added `src/lib/utils/file_picker_compat.dart` and routed the app's existing file-picker imports through it. The adapter uses upstream `file_picker 12.3.0`'s federated `pickFile`/`pickFiles` APIs, reads bytes on demand, restores the legacy nullable result shape and size access for existing screens, and converts the new `Uri` save result to the legacy path/string contract.
- This keeps the dependency's AGP 9 plugin-registration fix while containing its API migration to one adapter rather than duplicating conversion logic across screens. Analyzer now passes with the adapter. Full tests and Android debug APK build are still pending.


### file_picker adapter test failures and mock compatibility (2026-12-22)

- Latest validation run `50944381465` passed analysis but two widget tests failed because their legacy MethodChannel test doubles do not implement the new federated `pickFile()` / `saveFile()` platform-interface methods. The production Android/desktop platform implementations provide those methods; the test harness was still using the older channel contract.
- **Fix committed:** the compatibility adapter now routes single selection through the still-supported `pickFiles(allowMultiple: false)` method, matching the existing mocked platform path. Added a `@visibleForTesting` save callback so the backup export test can inject a deterministic saved file without relying on native plugin registration. The file-transfer widget test continues using its existing method-channel picker mock.
- **Validation pending:** rerun full test suite and Android debug APK build. Do not mark the plugin migration complete until both pass.


### File picker adapter test seam (2026-12-22)

- The failure in CI run `50946149361` was specifically due to two old MethodChannel mocks: the federated `file_picker 12.x` implementation routes through its platform interface, so those mocks never intercepted selection. This was a test harness mismatch, not evidence that production picker selection itself failed.
- Added `FilePicker.pickFilesOverride` and `PlatformFile.forTesting` to the compatibility adapter. This keeps widget tests deterministic and independent of plugin registration while preserving the real platform-interface path whenever no override is installed.
- Updated the file-transfer 64 KiB boundary test and the radio-backup restore compatibility test to inject in-memory files through the adapter. The backup export test already uses the adapter's save override.
- CI run `50948996947` is the first full validation of this correction, targeting commit `5fce8d34807ee5e6187f2c785695da19f1359f96`. At documentation time it was still running; no pass is claimed.
- Keep the adapter migration open until analyzer, full tests, Android debug APK compilation, and artifact upload pass. Cross-platform picker behavior still requires platform smoke tests.

### Additional audit precision (2026-12-22)

- AllStar credential migration must cover both `AllStarNodes` and `LastAllStarNode`; both currently serialize the same node secret through `AllStarNode.toMap()`. A migration that secures only the editable list would leave the auto-reconnect snapshot exposed.
- The connection-watcher race is present in both Classic and BLE connect paths: the watcher is installed only after `await radio.connect(transport)`. Registering earlier must be paired with post-handshake ownership/state checks and deterministic unwind to avoid constructing audio for a connection already torn down.


## 2026-12-22 — Bluetooth lifecycle and AllStar secret follow-up

- **Bluetooth disconnect race — remediation in source, CI pending:** Classic and BLE disconnect watchers now attach before the radio initialization handshake; initialization verifies the transport is still connected and still owned by the service before proceeding. Dedicated deterministic race tests and physical-device validation remain open.
- **AllStar per-node IAX secret — closed at source level after reinspection:** `AllStarNode.toMap()` omits the secret by default, and production call sites explicitly use `includeSecret: false`. The Radio Panel writes credentials to `AllStarNodeSecretStore` before persisting sanitized `AllStarNodes` maps; edit failure rolls back secure storage, and removal deletes the secure credential after the sanitized list is saved. `AllStarManager` migrates the full node list and `LastAllStarNode` independently, refuses auto-reconnect when a required secure write/read fails, hydrates credentials before connecting, and scrubs legacy backup copies only after successful migration. The secure-store tests cover legacy/current key migration, restart hydration, account-auth isolation, secure read/write failures, partial-list failures, and complete-list success. No production `toMap(includeSecret: true)` call was found in the inspected persistence paths. This closes the stale source finding; keep backup/release artifact inspection and platform secure-store behavior in the separate validation checklist.


## 2026-12-22 — Bluetooth failure-state cleanup

- Classic initialization catch path now removes stale registrations and disposes partially initialized resources.
- Radio transport state/data subscriptions are retained, stream failures and closure transition the Radio to disconnected, and disposal cancels the subscriptions.
- RadioAudio tears down after audio stream errors/closure; macOS Classic native EventChannel errors/closure emit disconnects and close per-address streams.
- Validation pending: recent workflows were cancelled by newer pushes before test completion. The latest combined changes require a fresh completed CI run. Do not mark Bluetooth lifecycle remediation complete until analyzer/tests pass and targeted failure-injection tests are added.


## 2026-12-22 — Transport lifecycle regression coverage

- Added a deterministic Radio transport test covering data-stream failure handling and subscription cancellation during dispose. CI is pending; keep lifecycle status open until the full suite passes.

## 2026-12-22 — Plus Android blank-screen blocker

- User confirmed on a physical Android phone that the app starts in Plus and the Classic switch is visible, but the Plus content area is blank. This is a release-blocking failure; further feature development must not be treated as progress until Plus visibly renders on the target phone.
- **First corrective attempt committed:** `1bbe2f35e9797149642921ac68f68cbe74b42e75` switches Android WebView from Texture Layer Hybrid Composition to regular Hybrid Composition, keeps the WebView as a direct flex child, and declares `webview_flutter_android` directly. This addresses a documented Android WebView rendering limitation but remains a hypothesis until physical-device retest.
- Android debug build and artifact upload succeeded for that exact SHA in run `51068565019`. Artifact ID `17550658349`, SHA-256 `d10b4cfe481a829f0514732d8b9e2e6f0f2c082aead1db212d253b13d0982d8a`.
- Flutter analysis passed on the same SHA. The full suite had one failure in the unrelated timing-sensitive XARA test `xara_radio_latency_test.dart` (expected at most one retry, observed two); this is not evidence about WebView rendering. Run `51068564980`.
- **Status remains OPEN / release-blocking:** the APK build is confirmed, but Plus rendering is not confirmed. User must retest the new APK. If it remains blank, capture the visible diagnostic or Android WebView/Logcat error before selecting another rendering or HTML fix. Do not resume unrelated Plus feature expansion until this blocker is closed.

## 2026-12-22 — Plus mobile navigation and settings discoverability

- User confirmed the Plus WebView now renders on the Android phone after manually selecting Plus. The phone currently defaults to Classic; this is an observed UX regression from the intended Plus-first experience.
- **Implemented:** new installations now default to Plus (`InterfaceMode=modern`) when no saved mode preference exists. Explicitly saved user choices remain respected.
- **Implemented:** mobile page navigation is now a horizontally scrollable bottom bar in both portrait and landscape. The former landscape-only left rail consumed screen width and could hide later pages; it has been removed. Home, Radio, Channels, FM Radio (when supported), APRS, Messages, Explore, and Settings remain in the same navigation.
- **Implemented:** added a persistent Settings shortcut to the Plus header. The existing Settings page includes the Appearance section and six theme choices under **Settings → Appearance → Plus interface theme**.
- Added regression assertions for the Settings page, theme selector, and horizontally scrollable mobile navigation.
- Latest changes are on commit `131c710d689bcd7f15061a4aab81a1f015f06687`. Flutter CI run `51083087592` and Android debug APK run `51083087599` were queued at documentation time. Do not call these changes verified until both relevant checks complete; no new APK is available yet.
- The user's report of excessive content scrolling in portrait remains a UX item for the next physical-device review. First confirm that the page bar is reachable and all pages open in both orientations before making broader page-layout changes.


## 2026-12-22 — Current implementation and validation follow-up

- **AllStar credential migration:** the secure-store implementation and regression suite now cover embedded-secret migration, restart hydration, old-key migration, account-auth isolation, failed secure writes/reads, partial-list failure, and complete-list success. Unknown non-map list entries now fail the migration closed instead of being silently omitted. An empty current list no longer authorizes backup scrubbing; when the user intentionally deletes the final node, the UI scrubs the backup only after secure-store deletion succeeds.
- **Preferences backup recovery:** backup replacement now retains a .previous copy and restores from it if replacement is interrupted or the primary backup is unreadable/invalid. The ordinary backup is not deleted until the staged replacement is ready, and failed replacement attempts attempt to restore the previous copy.
- **Plus DTMF handoff:** the Radio shortcut explicitly requests DTMF mode through the native broker bridge; Classic Comms switches to DTMF. The navigation regression test verifies the resulting broker mode.
- **Plus WebView trust boundary:** main-frame navigation is restricted to the bundled Plus asset, the bridge is removed on untrusted-page completion, and the initial about:blank document is allowed only as the WebView's startup placeholder. Inbox/station content uses text nodes and SSTV image data is validated before display/download/storage.
- **Physical validation remains outstanding:** the latest Android APK still needs the user's device check for portrait/landscape navigation and radio-specific workflows. Source tests do not establish physical VERO/VR-N7500 protocol behavior.
- **Latest validation target:** commit pending for this update. Do not associate the prior CI result with this newer source until CI completes against its exact SHA.


- **Backup mutation concurrency:** scalar-secret scrubbing, structured AllStar scrubbing, and hourly backup rotation now share a serialized backup-file lock. This prevents concurrent startup/UI/periodic operations from racing over the same temporary and previous files. A regression test runs two AllStar scrubs concurrently and verifies both credentials are removed while unrelated settings survive.


### WAV reader hardening (2026-12-22)

- Hardened the inherited HamLib WAV reader without changing its public read result: RIFF and chunk extents are checked, odd-chunk padding is honored, fmt/data ordering is handled, and PCM format/channel/sample-rate/bit-depth/byte-rate/block-align metadata is validated before decoding.
- Added 64 MiB input and 16 Mi-frame output limits, retained PCM8/PCM16 support and multichannel-to-mono down-mixing, and added malformed-file, compatibility, conversion and size-limit regression tests.
- This is source-level hardening; analyzer, test-suite and Android build verification must complete against the commit containing this change.


## 2026-12-22 — Plus compact navigation follow-up

- Reduced the phone header, persistent VFO strip, horizontal page gutters, and bottom navigation height; the Settings cog remains in the header and was removed from the bottom destinations.
- Centered the persistent PTT button in the bottom bar. A follow-up reserves horizontal space beside the center button so the adjacent Channels/APRS navigation targets do not sit underneath it.
- Updated the bundled-HTML regression test to assert the current compact layout, centered PTT, retained header Settings action, and absence of Settings from the bottom navigation. The earlier Flutter CI failure on source commit `23db75496a4ec0af176dcfe163a83fe6eb49084c` was this stale test still requiring Settings in the bottom bar; analyzer passed and Android APK build passed on that SHA.
- Follow-up source commits: layout `23db75496a4ec0af176dcfe163a83fe6eb49084c`, PTT navigation spacing `8eaed3b829eb4a50dce1a32efe00599749dda922`, regression assertions `a0aefeca752d43798a7da9d941ded0609ce09350`, escaped-string correction `f5e2c4fabe79bab614e7bb6a23a3ab4ffb83058f`.
- CI is now running against exact source/test commit `f5e2c4fabe79bab614e7bb6a23a3ab4ffb83058f`: Flutter CI run `51128907159`; Android Debug APK run `51128906997`. Results pending.
- Physical-device visual review remains open; CSS/source assertions cannot confirm actual layout across Android screen sizes or touch targets.


- **EMAIL-2 routing correction:** the Plus email composer now explicitly selects Internet/APRS-IS delivery instead of Automatic. Automatic can resolve to RF + Internet when a radio is connected, but EMAIL-2 is an APRS-IS gateway service; sending that command over RF is not the intended transport. Added a bundled-HTML regression assertion. Source/test commits: `a5b65c446a9b9fcee03f7dcb502f5e92cac6bddf` and `327d168505695f45a585c811872b5c773ba29af6`. CI for this later change is pending.

- Added explicit regression checks that PTT still stops on both pointer cancellation and lost pointer capture. Latest source/test commit: `bc60f4e03553c9924e29b11ec1a697e4fb6b18f9`. The earlier CI pair for `f5e2c4fabe79bab614e7bb6a23a3ab4ffb83058f` was cancelled by subsequent pushes before completion; the later source/test commits have not yet produced a completed run. Keep validation open.


## 2026-12-22 — APRS-IS delivery gating correction

- Review of the native Messenger handoff found that an Internet-only message could remain enabled when APRS-IS was disabled, because the send predicate checked only for a callsign. That could queue EMAIL-2 or another Internet-only message without an available APRS-IS transport.
- Added a shared pure predicate requiring APRS-IS enabled, transmit permission, and a non-empty callsign; Internet-only Messenger sends now use that same predicate. Added unit coverage for all three prerequisites.
- Source/test commits: `4f24638b80b3b65e2b66ac93c2414472fcd13a59`, `950444978c4e85614cc1f1322ec4acf03249815c`, `37ec465ce6e5d2608273cb9c0d02b841f65f0ab2`, and test structure correction `3afd06962272a39c34541a351491b0a26331a5af`.
- CI for this exact state is still pending; prior Flutter and Android runs were cancelled by subsequent pushes. No source-level or test result is claimed until a fresh run completes.


### About attribution audit correction (2026-12-22)

- Rechecked the current About dialog while preparing the next distribution milestone. The required Plus attribution is already present in the visible scrollable credits list; the earlier open finding was stale and is now closed at source level. Package-level attribution and third-party notices still need release-artifact inspection.


### Current CI correction — explicit APRS-IS test configuration (2026-12-22)

- CI against source commit `3afd06962272a39c34541a351491b0a26331a5af` completed static analysis successfully, then found one failing test: `chat_retention_test.dart — narrow composer offers explicit internet-only without an RF radio`. The test configured a callsign but did not enable APRS-IS, so the new fail-closed availability predicate correctly disabled sending and the test's `sent.single` assertion had no event.
- Corrected the test fixture to explicitly enable `AprsIsEnabled`; the production availability rule is unchanged. Updated source/test commit: `05f0396ee288d74979605df784f8803f3eac1ee2`.
- Fresh validation is running against that exact SHA: Flutter CI run `51131004914` and Android Debug APK run `51131004878`. Results pending. The previous Android run `51129426133` was still building when the corrected test commit was pushed; its result will not be used to validate the newer SHA.


### Source audit corrections — WXBOT ownership and DTMF handoff (2026-12-22)

- Rechecked the active widget tree rather than relying on an older audit note. Plus mode replaces the Classic tab tree; `AprsTab` is not mounted offstage in the current `main.dart`. The Classic APRS WXBOT timer therefore does not run alongside the Plus scheduler. The Plus scheduler uses only the selected Plus radio. The earlier duplicate-scheduler finding is closed for the current tree.
- **Home APRS snapshot producer — closed after reinspection:** although `main.dart` replaces the Classic tab tree while Plus is active, `VeroBasicView` deliberately mounts `AprsTab` offstage inside `TabVisibility(visible: false)`. The tab continues receiving APRS broker events and publishes `PlusAprsSnapshot` from its message-rebuild and packet-update paths. Its visibility hook cancels the Classic WXBOT scheduler while hidden, so Plus does not run a duplicate scheduler. The earlier statement that no producer was mounted in Plus was incorrect; retain the offstage APRS producer unless a replacement preserves the shared history/snapshot responsibilities.
- Confirmed the DTMF handoff is now explicit: the Plus bridge dispatches `RequestDtmfModeFromPlus`, and `CommsTab` selects `VoiceTransmitMode.dtmf`. The previous generic-Comms-mode finding is stale and closed at source level.


### FlutterBluePlus license version check (2026-12-22)

- Inspected the CI-resolved dependency artifact: `flutter_blue_plus` is locked at 2.3.17. Its current published license still requires a commercial license for for-profit use and permits limited build-time license telemetry. The transport currently passes `License.nonprofit` at BLE connect time; that is suitable only for the license's exempt personal/nonprofit/educational use, not a substitute for a commercial license. No dependency downgrade or license-mode change was made because that would materially affect distribution rights and compatibility.


## 2026-12-22 — Plus navigation and PTT layout refinement

- Removed the redundant Flutter-level HTCommander Plus / Classic header strip; the Plus WebView now owns the compact app chrome and keeps its top-right Settings and radio-connect controls.
- Moved the Classic-mode switch into the persistent bottom navigation.
- Replaced the absolutely centered, overlapping PTT overlay with a dedicated navigation slot between Channels/FM and APRS. The PTT control remains a large, reachable touch target without covering a page destination.
- Increased page-navigation icon size and tightened the bottom bar's vertical footprint. The bar remains horizontally scrollable when optional FM navigation or the Classic destination needs additional width.
- Source-level layout changes only; visual/touch validation on physical Android devices remains required.


- **Responsive PTT placement correction:** the same PTT control now moves into the dedicated bottom-bar slot only when the mobile navigation is active. On wide/fine-pointer layouts it returns to the Radio controls card, so hiding the mobile navigation cannot also hide PTT.

## 2026-12-22 — App icon decision

- The user approved the generated HTCommander.plus artwork as the Android home-screen icon direction.
- Launcher generation is already configured through `flutter_launcher_icons` to use `src/assets/images/AppIcon.png` for Android, iOS, web, Windows, and macOS.
- **Not yet integrated:** the approved generated image is visible in the earlier conversation but its image bytes are not available to the repository editing tools in this session. Do not replace the current launcher asset with an approximation; obtain the exact approved image file before regenerating launcher assets.


## 2026-12-22 — TX-follow preference display correction

- Fixed a startup-only UI mismatch where the saved receive-follow hold duration was loaded into the internal value and selector, then a later initialization block reset the visible selector to 0.5 seconds.
- Startup now preserves the saved selector value; the default remains 0.5 seconds for users without a saved preference.
- Added a bundled-HTML regression assertion for restoration of the saved hold duration.

## 2026-12-22 — Reliable Plus-to-Classic tab handoffs

- An explicit `RequestSelectTab` now unhides a user-hidden destination before selecting it. This prevents Plus actions (APRS compose, DTMF, map, SSTV, and other Classic handoffs) from selecting a tab that is absent and then dispatching a one-shot request to a lazy widget that never mounted.
- Requests for tabs unavailable under the current platform, setup, or transmit permissions now show a clear explanation instead of silently queuing an impossible selection.
- Added a navigation regression test covering a hidden APRS destination, selection, and the persisted visibility preference.


## 2026-12-22 — Current navigation milestone verified

- Flutter CI run `51158186292` and Android Debug APK run `51158186279` both completed successfully against exact commit `fc566ee982e0160a63074ee03d4684a0fdbfeb39`.
- Retrieved the Android debug artifact and extracted the APK. SHA-256: `f577e2596e2238e38b2a1c63dd7c25515711621b692c3631680c1df2e2a41b9d`.
- This verifies automated analysis/tests and APK compilation only. Android WebView rendering, screen layout, touch targets, and physical radio behavior still require device testing.

## 2026-12-22 — Respect radio-reported medium-power capability

- Plus now reads `supportMediumPower` from the connected radio's existing `Info` capability snapshot. Unknown or absent capability fails closed.
- Power cycling offers Low/High only unless the radio explicitly reports Medium support; radios that report support retain Low/Medium/High. Existing per-channel power storage and native `WriteChannel` path are reused.
- Added capability-helper tests and bundled-HTML assertions. Nominal wattage labels remain based on the VR-N7500 published output ratings, not live RF power measurements.


## 2026-12-22 — Talk Around exposed in Plus VFO controls

- Added per-VFO Talk Around controls for loaded memory channels, reusing the existing `RadioChannelInfo.talkAround` model field and Classic `WriteChannel` event path. No duplicate protocol implementation was introduced.
- The control is disabled for temporary keypad VFO slots and the APRS channel. The native bridge revalidates the channel before writing, so the HTML cannot bypass those constraints.
- Added availability-helper tests and bundled-HTML bridge assertions. Hardware behavior still requires confirmation on a connected VR-N7500.


## 2026-12-22 — Power control also supports keypad VFO slots

- Extended Plus power changes to resolve both ordinary memory channels and the radio's hidden keypad VFO channel records (A/B IDs outside the normal channel table).
- This reuses HTCommander's existing `WriteChannel` and VFO readback flow; the power control is no longer unavailable merely because a user is free-tuning a VFO.
- Added resolver tests for regular memories, both VFO slots, and an unloaded VFO record. Hardware confirmation remains pending.


- Follow-up radio-level regression test dispatches `WriteChannel` for keypad VFO slot 252 and verifies the serialized frame carries both the updated power flag and Talk Around flag. This confirms the existing native write/read protocol path accepts VFO channel IDs; it does not replace physical-radio testing.


## 2026-12-22 — Keep nominal wattage labels model-specific

- L/M/H controls remain available across supported radios, but numeric wattage labels are now shown only when the radio identifies itself as product ID `0x0001` (VERO VR-N7500).
- This avoids presenting the VR-N7500's published nominal 8/25/50 W power levels as if they applied to every HTCommander-compatible radio. VERO separately rates maximum output at 50 W VHF / 40 W UHF. Other models show the power level without an unverified wattage.
- Added product-ID helper tests and bundled-HTML assertions.

- Wattage source cross-check: VERO's product specification lists Low/Medium/High as 8/25/50 W and separately specifies maximum output as 50 W VHF / 40 W UHF. UI labels are explicitly marked nominal; they are not live power measurements. Independent bench measurements can differ by unit, frequency, supply voltage, and test conditions.


- Wattage band selection now uses the channel's transmit frequency, not its receive/display frequency. This keeps the nominal VHF/UHF rating correct when RX and TX frequencies differ.


## 2026-12-22 — Current source reinspection corrections

These entries supersede older open-status notes above where the implementation has since changed:

- **Scalar credential allowlist:** the current `DataBroker._secretKeys` contains 13 scalar credential settings, not the three named in the older audit note: RepeaterBookToken, AgentApiToken, MailServerPassword, EchoLinkPassword, EchoLinkProxyPassword, WinlinkPassword, AllStarWtToken, AllStarPassword, AllStarNodePassword, webServerPassword, AprsFiApiKey, AprsIsPasscode, and homeAssistantPassword. AllStar node-specific IAX secrets use the separate typed secure-store migration. This corrects the old inventory snapshot; continued review of newly added settings and platform-specific secure-store behavior remains necessary.
- **AllStar node secrets:** secure migration, restart hydration, account-auth isolation, secure read/write failures, partial-list migration, and backup scrubbing are covered by the current AllStar secret-store tests. The earlier generic statement that no complete migration tests existed is stale. Backup recovery/atomicity and real platform keychain behavior remain separate validation items.
- **Hosted WebSocket partial connect:** `connectToHostRadio()` now removes the partial Radio, connected-map entry, host-only volume subscription, settings-forwarding callback, host device ID, and partial transport on setup/Radio-connect exceptions. Service disposal also explicitly disconnects/disposes the host WebSocket even when the host reports no active radio. The old note describing an uncleaned catch path is stale; a focused injected-exception/retry test and hosted-browser shutdown test remain open.
- **BLE/Classic disconnect race:** the shared `radio_bluetooth_common.dart` path installs the transport disconnect watcher before awaiting `Radio.connect()`, then verifies the transport is still connected and owned before publishing the completed connection. The old note saying the watcher is installed only after the handshake is stale. Adapter-level failure-injection and physical-device coverage remain open.
- **WXBOT request ownership:** Classic APRS and Plus use request IDs to release only their own RF pending gate; APRS-IS-only sends do not create that gate. The timezone-dependent deadline fixture was also corrected. The current full Flutter CI run is the validation gate for these changes.
- **Approved launcher artwork:** the approved HTCommander.plus icon image is not present as a repository asset or available file in this session. The existing launcher configuration already points to `src/assets/images/AppIcon.png`; do not substitute a different image. Replace that asset and regenerate platform launcher icons once the exact approved image file is available.

- **Latest code validation target:** Flutter CI run `51163844127` and Android Debug APK run `51163844142` are running against source commit `9a80d49927dfacb16f3cf9829f9002e54286d4a1`. Do not mark this source revision verified until both runs complete successfully.


## Android field-test follow-up — VFO state and selection

- A real-radio Android test reported that Classic connected and controlled the VR-N7500, while Plus displayed zero/blank A/B frequencies and appeared unable to tune or receive. Treat this as a confirmed field-test regression; do not describe Plus radio controls as hardware-verified.
- The Plus state snapshot resolves keypad VFO slots using the regular channel-table length. The fixed A/B keypad slots (252/253) are now recognized even before that table is populated, allowing the existing settings-frequency fallback to populate the display.
- Tapping an inactive A/B panel now dispatches the native `SwitchVfo` path through the existing bridge rather than changing only the WebView's local selection.
- The Radio page now reports VFO vs memory mode from native settings and offers a direct Radio memories shortcut to the existing channel library, where saved channels can be loaded into A or B.
- Added regression coverage for recognizing fixed keypad VFO slots before channel-table hydration and for the UI bridge/mode affordances. Android device/radio retest remains required; the report is the first real-device evidence of the integration issue.


## 2026-12-22 — Keep SSTV in the existing Comms workflow

- Removed the redundant Plus-only SSTV page and its simulated receive/gallery workspace. Plus navigation now opens HTCommander's existing **Comms** tab directly; native Comms remains responsible for automatic SSTV detection, reception, image viewing, and signal details.
- Removed the obsolete band-plan renderer and its customization entry, including the stale ISS frequency presets. The curated channel presets and RepeaterBook workflow remain.
- Added bundled-HTML regression assertions for the native Comms handoff and absence of the duplicate SSTV/band-plan UI.
- Validation required against the exact commit: Flutter analysis, full configured tests, and Android debug APK build. Hardware radio behavior remains a separate field test.


## 2026-12-22 — Consolidated Plus feature pass

The release-candidate branch keeps the existing VERO-style Plus Home and navigation, and ports the previously reviewed Classic improvements into the current source rather than adding duplicate Home or WXBOT implementations.

- APRS message details now prepend a concise plain-language interpretation while retaining the raw packet and all existing decoded detail rows.
- The combined All APRS Messages feed has category filters (All, Direct Messages, Weather, Position Reports, Telemetry, Status, Other) and RF/Internet source filters. Focused conversations and Bulletins remain unchanged. The legacy Show All/Show Telemetry and APRS-IS visibility settings remain authoritative; selecting a category may reveal that category without globally enabling all telemetry.
- Guided APRS composition is available from the Plus Messages launcher and the existing APRS menu. It reuses the existing send pipeline, exposes only available station data, previews the outgoing message, and leaves Winlink in its existing workflow.
- The existing Plus Home WXBOT scheduler remains the only scheduler; the Classic APRS tab does not create a second timer.
- Comms accepts WAV and MP3 for radio transmit, with a finite repeat count, continuous Loop, adjustable volume, peak normalization with headroom, and cancellation. Existing WAV decoding, local playback, SSTV receive/transmit, and other Comms workflows remain intact.
- No separate Plus SSTV page or simulated SSTV workspace remains. Plus navigation opens the existing native Comms tab for SSTV. Obsolete band-plan UI code and stale ISS frequency presets were removed.
- The FM Radio page, existing full-featured map handoff, radio A/B tuning, channel preset A/B/Save actions, and persistent PTT remain in the existing Plus implementation.

### Verification still required

- Run Flutter analysis and the full configured Flutter test suite against the exact consolidated commit.
- Build the Android debug APK against the same commit and confirm the artifact is available.
- Physical-radio checks remain necessary for WAV/MP3 audio quality, repeat/Loop/Cancel sequencing, PTT, VFO tuning/receive, FM controls, and APRS transmit behavior. Software CI does not establish hardware correctness.
- The approved custom launcher artwork is not present as a retrievable source asset in this repository or the available Library files. Do not substitute a different or approximated icon; the existing icon remains until the exact approved asset can be supplied.
