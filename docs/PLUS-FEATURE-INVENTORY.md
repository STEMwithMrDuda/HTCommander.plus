# HTCommander.plus — Plus Feature Inventory & Product Requirements

**Purpose:** This is the canonical running record of the Plus interface's agreed product direction, requested features, implementation status, and safety/compatibility constraints. Update this file whenever a feature is agreed, materially changed, implemented, deferred, or explicitly rejected.

**Last updated:** 2026-12-21  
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
  - **Plus:** VERO-inspired, radio-first interface.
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

### 2.1 Radio-first UI
- **Implemented (source-level):** Approved VERO-inspired radio UI is the Plus foundation.
- **Implemented (source-level):** Stacked A/B radio display, live radio state, selected-VFO indication, and native bridge.
- **Implemented (source-level):** Direct VFO A tuning through the existing validated HTCommander workflow.
- **Implemented (source-level):** When APRS is assigned to B, its displayed frequency opens the keypad and can be changed by writing the actual APRS memory-channel record; the UI waits for the radio's channel-write acknowledgement/readback before the display changes.
- **Partial:** General-purpose direct keypad tuning of an ordinary VFO B/free-tune slot remains unavailable. Saved channels can be loaded into B.
- **Implemented (source-level):** Top A/B frequency visibility and channel selection behavior from the approved design.

### 2.2 Themes
All themes are CSS-only; Traditional Amateur Radio is the default.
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
- **Partial:** General-purpose free-tune VFO B editing remains unavailable; this APRS-only path does not claim to tune an ordinary B VFO.

### 3.2 Receive-follow / transmit selection
- **Implemented (source-level):** Optional TX-follows-last-received behavior, default hold time 0.5 seconds, configurable from 250 ms to 10 seconds.
- Manual A/B selection overrides receive-follow until the current reception ends.
- New reception during the hold period cancels restoration and follows the new receiving channel.
- Device switching/disposal must cancel timers and restore manual selection where possible.
- This behavior must never override the dedicated APRS/voice separation requirements in Section 4.

### 3.3 Power, scan, dual-watch, squelch
- **Implemented (source-level):** Per-VFO L/M/H selector based on verified channel power flags and existing WriteChannel workflow.
- Nominal VERO labels: Low 8 W, Medium 25 W, High 50 W VHF / 40 W UHF.
- Power control is unavailable for free-tune slots without a loaded memory channel or fixed-power channels.
- **Implemented (source-level):** Dual-watch, scan, and squelch controls use existing WriteSettings serialization.
- Squelch range is 0–15.
- Existing dual-channel encodings are 0=off, 1=A, 2=B, 3=C; Plus exposes A/B only.

### 3.4 PTT and audio
- **Implemented (source-level):** Plus PTT uses pointer down/up/cancel/lost-pointer-capture and reuses the existing HTCommander microphone/audio pipeline.
- PTT is gated by connection and platform audio capability.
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
- **Planned / agreed:** APRS is enabled on B by default.
- B becomes a distinct APRS operating mode, not an ordinary VFO or memory presentation.
- A remains the user's normal voice/operating channel.
- B's APRS presentation is visually distinct and remains identified as APRS.
- Add a small APRS ON/OFF control in the Channel B radio-menu area.
- When APRS is disabled, B returns to ordinary VFO/memory operation.
- Do not destroy or overwrite the user's previous B VFO/memory configuration when enabling APRS; preserve and restore it where the radio API permits.
- The UI must reflect actual accepted radio state, not merely a local preference.

### 4.2 APRS radar appearance
- **Implemented (source-level, initial visual milestone):** Channel B has a restrained green radar treatment with concentric rings and a slow sweep animation when native state identifies the B memory as APRS.
- **Implemented (source-level):** Persistent APRS · B indicator at the top of the radio display.
- Reduced-motion preference disables the animation.
- **Partial:** The current detection is based on B's actual channel name being APRS. The future dedicated mode must use authoritative APRS-mode state, not depend solely on a memory name.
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
- **Planned / agreed:** With APRS enabled on B, use the VERO's supported dual-watch functionality to monitor A and B.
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
- **Planned / agreed:** APRS must neither transmit nor receive while the user is transmitting via PTT or while A is actively receiving.
- Packet pause/resume, queue handling, and interruption behavior must be verified with the actual radio and existing APRS send pipeline before implementation.

### 4.6 APRS packet workflow
- APRS packets are transmitted only by the APRS packet workflow, never by microphone PTT.
- APRS send path uses the saved APRS memory-channel ID. APRS-on-B frequency editing writes the B-assigned memory channel, but the current outbox still discovers a channel named `APRS` rather than verifying the live B assignment at every producer.
- **Implemented (source-level):** User messages, automatic ACKs, software beacons, and WXBOT requests that resolve to the APRS memory channel enter the shared `TransmitDataFrame` / radio TNC queue. The hardware queue retains channel identity and applies the voice-hold and A-receive gates at the final fragment handoff.
- **Investigated:** Automatic message ACKs independently dispatch `TransmitDataFrame` using the APRS channel ID. The same final radio queue gate therefore covers them without relying on the message composer.
- **Investigated:** The software beacon handler is a separate direct RF producer and also dispatches `TransmitDataFrame` using the APRS channel ID; it is covered by the same hardware queue gate.
- **Investigated:** Manual and automatic WXBOT requests reuse the APRS message workflow. Automatic WXBOT requests are RF-only and have no APRS-IS fallback; they inherit the radio queue gate when routed through the APRS channel.
- **Investigated:** Software-modem packet transmission uses a separate radio-global clear-channel queue. APRS software AFSK is A-only; APRS assigned to B falls back to the hardware TNC. Legacy APRS-on-A software-modem arbitration still needs separate work.
- **Remaining:** Verify APRS mode/B assignment before every RF producer is admitted, cover any future direct PCM producer, and test all message/ACK/WXBOT/beacon paths on hardware. Do not silently fall back to APRS-IS for RF-only actions.


### 4.7 Additional PTT and WXBOT arbitration findings (2026-12-21)
- **Investigated:** Existing Comms PTT checks that VFO A is not named APRS, and checks connected/audio/microphone/lock/transmit state. This is a legacy AFSK-on-A safety guard, not APRS-on-B arbitration; preserve it for legacy A-mode use.
- **Investigated:** PTT microphone PCM is dispatched to the selected radio without an explicit VFO selector. The actual voice transmit VFO in dual-channel mode still requires protocol/firmware verification; do not assume the event itself guarantees A.
- **Investigated:** PTT audio remains forwarded for a 500 ms drain after button release. Voice-priority ownership must last through this drain and final hold release, not just the pointer-down/up interval.
- **Investigated:** Manual and automatic Plus WXBOT requests reuse the APRS message workflow. Automatic WXBOT requests are RF-only and have no APRS-IS fallback. They must be covered by the same central RF gate as messages and ACKs.
- **Implemented (source-level, hardware TNC):** The radio queue now publishes per-radio APRS queued/transmitting/idle state. Queued APRS yields to voice PTT; a frame already handed to the radio blocks PTT until its final fragment acknowledgement. The Comms UI subscribes to this state and disables PTT during that non-interruptible interval.
- **Remaining:** This is a focused hardware-TNC arbitration path, not yet a complete mode/availability service. Software-modem PCM arbitration and hardware validation remain outstanding; A-receive suppression is now implemented at both the radio queue and APRS handler boundaries.


### 4.8 Radio transmission queue boundary (2026-12-21)
- **Investigated:** Structured AX.25 `TransmitDataFrame` requests enter `Radio._onTransmitDataFrameEvent` and resolve their target in `transmitTncData`. Explicit APRS channel IDs are retained; default-channel traffic may follow the currently selected A/B channel.
- **Investigated:** APRS software AFSK remains A-only. APRS assigned to B currently falls back to the hardware TNC, avoiding the wrong-frequency AFSK path.
- **Implemented (source-level):** Hardware fragment queue entries now retain the target channel name. The final fragment handoff publishes APRS queue state and pauses all queued TNC fragments while a voice PTT hold is active; it never re-resolves the target from current VFO selection.
- **Implemented (source-level):** Voice PTT claims the radio hold before the first microphone PCM callback and releases it only after the existing 500 ms drain. APRS queued behind that hold waits until release.
- **Implemented (source-level):** If an APRS hardware-TNC fragment has already been handed to the radio, Plus blocks a new PTT start until the full fragmented frame completes. This is conservative because the current driver has no verified in-flight abort.
- **Remaining:** The software-modem PCM path still needs explicit shared arbitration. APRS-on-B currently falls back to hardware TNC, so the new interlock covers that path.


### 4.9 PCM source identification and voice ownership (2026-12-21)
- **Investigated:** Microphone PTT sends `TransmitVoicePCM` with `hold:true` for active forwarding and a final `hold:false` after the 500 ms drain. Software-modem packet PCM is explicitly marked `IsDataFrame:true`.
- **Implemented (source-level):** The radio observes the explicit voice `hold:true/false` lifecycle, distinct from software-modem PCM marked `IsDataFrame:true`. The PTT UI claims the hold before its first microphone chunk and releases it after the 500 ms drain; the hardware TNC queue waits while the hold is active.
- **Remaining:** The current latch is a per-radio boolean and assumes one active PTT owner. If additional overlapping voice producers are introduced, replace it with session/token or reference-counted ownership. Software-modem PCM still needs coordinated arbitration.


### 4.10 Receive-side arbitration findings (2026-12-21)
- **Implemented (source-level):** `AprsHandler` suppresses incoming APRS RF processing before AX.25/APRS decode, history insertion, message events, automatic ACKs, and notifications when live `HtStatus` positively identifies voice A receiving and the APRS memory channel is assigned to B. APRS-on-A and APRSSat are preserved; unknown status fails open.
- **Implemented (source-level):** The hardware-TNC final handoff also pauses queued APRS-on-B packets when live radio status identifies A receiving.
- **Investigated:** Software-modem receive routing prefers the PCM stream's channel name and selects the APRS decoder only for APRS-tagged audio. It does not normally redirect A voice audio into APRS based on stale channel state.
- **Remaining:** These checks depend on the radio's reported current channel and receive flags. Add hardware tests for dual-watch transitions, stale status, and whether the firmware reports the receiving VFO consistently.


### 4.11 APRS-on-B frequency editing implementation (2026-12-21)
- **Implemented (source-level):** APRS B frequency keypad entry and tuning-step controls dispatch a dedicated Plus bridge action only while the actual B memory slot is named `APRS`.
- **Implemented (source-level):** The native handler resolves `Settings.channelB` to the channel-list record, rejects non-APRS/fixed-frequency/locked cases, and writes both RX and TX frequency on that APRS channel. It does not call the A-only `VfoTune` helper and does not change VFO A.
- **Implemented (source-level):** The displayed frequency remains radio-state driven; the radio's existing successful `WRITE_RF_CH` acknowledgement triggers a `READ_RF_CH` refresh before the new channel record is published.
- **Implemented (source-level):** `Radio` publishes a channel-write result correlated with the requested RX/TX values. Plus reports rejected writes, prevents duplicate pending edits, and times out if no acknowledgement arrives; unrelated writes to the same channel do not falsely confirm a frequency change.
- **Implemented (source-level):** Frequency input is checked against the radio's reported FM TX/RX capability ranges (`FreqRanges`, capability mode 2). This is hardware capability validation only, not a legal amateur-band restriction. Missing capability data fails closed.
- **Implemented (source-level):** The APRS page includes a configurable APRS radio setting for the default frequency. The regional locale default is prefilled; APRS channel configuration also saves the selected regional/custom frequency as the default. The B-card reset button writes that default through the same confirmed channel path.
- **Tests added:** Unit coverage for FM TX/RX range acceptance, out-of-range rejection, RX-only range rejection, unavailable capability data, and absence of an application-level amateur-band whitelist.
- **Not yet validated:** Flutter analyzer/test execution, Android runtime, and physical VERO radio confirmation.
