# APRS on B — RF Routing and Arbitration Audit

**Date:** 2026-12-21  
**Branch:** `feature/vero-basic-interface`  
**Status:** Source audit; no radio hardware validation performed.

**Automated validation update (2026-12-21):** GitHub Actions run [50861726652](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50861726652), on commit `6a5738e`, passed Flutter static analysis and all 2,261 Flutter tests. This does not validate RF behavior, firmware timing, or a platform package build.

## Findings

### 1. Outgoing APRS messages

`AprsHandler._processOutbox()` resolves the destination radio through `_outboxRadio()`. That lookup accepts a connected radio when its saved channel list contains a channel named `APRS` (or the radio is in APRS satellite lock mode). It then dispatches `TransmitDataFrame` with the APRS channel ID.

This is not yet sufficient for dedicated APRS-on-B: the code does not establish that this channel is assigned to VFO B, nor that the radio is actually tuned to the configured APRS B frequency. A saved channel name is an identity hint, not authoritative proof of active RF configuration.

### 2. Automatic message acknowledgements

`AprsHandler._sendAckIfNeeded()` is a separate RF packet producer. It derives the APRS channel ID and directly dispatches `TransmitDataFrame`. Therefore, adding a safety check only to the outgoing message composer/outbox would leave automatic ACKs able to bypass it.

ACK generation also happens as part of incoming-frame handling. Receive arbitration must be decided before ACK side effects are triggered.

### 3. Receive and software-modem routing

The APRS handler accepts frames whose fragment channel name is `APRS` (or whose usage is `APRSSat`). The software modem routes audio to its dedicated APRS AFSK modem when the supplied channel tag is `APRS`; otherwise it uses the general modem.

For paired audio receive devices, the software modem refreshes the channel ID/name from the radio's current `HtStatus` before decoding. This describes the current followed channel; it does not establish two independent simultaneous receive paths. Consequently, the existing software path cannot substantiate a promise of simultaneous A and B voice/APRS reception.

### 4. Queue and cancellation semantics

The software modem maintains a radio-global clear-channel transmit queue, plus held PCM while the radio is busy receiving or transmitting. APRS outbox cancellation is tag-based and can cancel pending work. The inspected path does not expose a verified command to abort audio that has already been handed to the radio.

Queue cancellation, modem encoding, audio handoff, radio key-up, and completed transmission must therefore be represented as distinct states. Treating a cancelled queue item as proof that an in-progress RF transmission stopped would be unsafe.

### 5. Other packet sources

The outbox and automatic ACK paths are confirmed direct RF producers. The software beacon handler is a third independent producer: it resolves a radio with an APRS channel and directly dispatches `TransmitDataFrame`. A shared gate must therefore sit below all three producers or be called consistently by each. WXBOT's final RF path still needs an end-to-end trace; do not assume its UI-level scheduling checks are sufficient. Any future telemetry or position packet producer must use that shared authority too.

### 6. VFO B assignment and frequency control

The radio settings model exposes independent `channelA` and `channelB` assignments, and `WriteSettings` serializes both. The dual-watch status reports the currently active channel ID; existing dual-watch UI tests exercise reception on either assigned channel and distinguish A from B using `HtStatus.currChId`.

However, the existing `VfoTune` / `tuneKeypadVfo()` path is explicitly A-only: it writes the keypad VFO slot and selects that slot as `channelA`. Reusing it for APRS B would risk retuning or replacing the voice channel. A B-frequency implementation must instead configure the channel assigned to B (and confirm the radio reports the resulting channel/frequency), while preserving the user's previous B assignment and channel data for restoration when APRS mode is disabled.

This gives a plausible route to APRS B without changing A, but it is not yet a verified end-to-end feature. The radio's actual acceptance of channel writes and B reassignment still needs transport/hardware validation.

### 7. Hardware TNC fragment cancellation

The radio driver fragments hardware-TNC frames for transport. `CancelAprsTransmit` marks matching queued fragments deleted, but if a fragment is already in flight it deliberately does not clear the queue. On fragment acknowledgement, the driver advances the queue. The queue cleanup routine only discards deleted/expired entries when the next queued fragment is fragment zero; this avoids dropping the tail of a frame after its first fragment has already been sent.

This is an important safety distinction: cancellation before a frame starts can remove it; cancellation after the first transport fragment is in flight cannot safely be treated as a successful abort. The remaining fragments may need to finish so the radio can reconstruct the complete AX.25 frame. The UI must not offer an "interrupt now" promise for this state. Voice PTT should wait until the whole frame has completed unless a separate, documented radio-level abort is found.

## Required architecture before APRS-on-B implementation

1. Introduce one radio-scoped arbitration authority used by every APRS RF packet producer.
2. Model A receive, A voice transmit/PTT, APRS B availability, APRS packet queue/encoding/handoff/completion, mode disable, and disconnect states.
3. Enforce A voice priority before APRS packet transmission and before APRS RF receive side effects (decode consumers, ACKs, notifications).
4. Keep APRS-IS and historical packet processing separate; RF pause must not suppress Internet history or Internet-only messaging.
5. Route APRS packets only after confirming the actual B assignment and frequency configuration. A channel named `APRS` alone is insufficient.
6. If the radio cannot abort an already-started packet transmission, the UI must wait for that transmission to finish before voice PTT; a protection toggle must not imply an unsupported interrupt capability.
7. Verify whether the VERO firmware exposes enough channel/receiver state to enforce the requested behavior. If not, fail safely and disclose the limitation.

## Validation still required

- Native protocol trace of B assignment and frequency tuning.
- Hardware test of dual-watch receive behavior and channel-tag accuracy.
- Hardware test of voice PTT during APRS packet queue, encoding, audio handoff, and RF transmission.
- Verify whether any native command can stop an active packet transmission.
- End-to-end tests covering messages, ACKs, WXBOT, beacons, and other RF APRS producers through the shared gate.

**Status update:** APRS-on-B frequency editing, hardware-TNC/voice PTT arbitration, firmware position-beacon suppression, PTT VFO-A selection, an A-priority RF receive gate, and software-modem queued-packet voice-PTT deferral are implemented at source level. The software-modem regression tests have been added and passed in CI run 50861726652. Physical-radio behavior, active PCM interruption/completion, and dual-watch timing remain unverified.


## Additional PTT and WXBOT path audit (2026-12-21)

### Voice PTT path

- `CommsTab._canPtt` requires audio enabled, a connected current radio, microphone support, no radio usage lock, VFO A not named `APRS`, no other active voice transmission, and no APRS hardware-TNC frame already handed to the radio.
- `_startPtt` rechecks that predicate. Since `TransmitVoicePCM` has no VFO/channel selector, Plus now reads the physical radio's `Settings.doubleChannel`; if B/C is selected it dispatches `SwitchVfo(1)` and waits for a Settings readback confirming A before forwarding any microphone PCM. The previous B/C selection is restored after the 500 ms drain. If settings are unavailable, A has no configured RX/TX channel, A is transmit-disabled/assigned to APRS, or A cannot be confirmed, PTT is not started. Internet pseudo-radio PTT is unchanged.
- The radio driver rejects VFO toggles/selections away from A and ignores normal `WriteSettings` while the voice hold is active, keeping A selected through the drain. The hold is released before the previous selection is restored.
- The existing A-is-APRS guard remains appropriate for legacy AFSK-on-A. Plus now separately blocks PTT while an APRS hardware-TNC frame is already in flight, while allowing PTT to preempt a merely queued frame. A-receive arbitration is implemented at the radio queue and APRS receive-handler boundaries; there is not yet a single reusable mode/availability service.
- Do not remove the legacy A guard globally: non-Plus/Classic workflows and existing A-based APRS/software-modem use still need their protection. A future Plus B mode needs an explicit voice-A route/eligibility signal and a shared packet arbiter, while preserving the legacy guard for A-assigned APRS.
- The 500 ms post-PTT PCM drain means voice transmission ownership persists briefly after pointer release. Arbitration must retain the voice-priority hold until `TransmitVoicePCM {hold:false}` is dispatched after the drain, not merely until the UI button is released.
- **Remaining hardware validation:** The app now explicitly selects A before PTT, but the PCM protocol itself still has no channel selector. Confirm on the VR-N7500 that changing `doubleChannel` to A before PTT guarantees RF transmission on A, including while dual-watch had most recently received on B.

### WXBOT path

- Manual Plus WXBOT requests reuse the existing APRS weather-report composition/sending path.
- Automatic Plus requests read the saved WXBOT location, time and report settings, create an APRS message addressed to `WXBOT`, and are explicitly RF-only; the scheduler does not use APRS-IS as a fallback.
- Both manual and automatic requests ultimately enter the APRS message workflow/outbox. Consequently, they can inherit a central gate only if that gate is applied at the actual RF dispatch boundary (not just in the Plus scheduler).
- The existing automatic scheduler has a pending-request timeout, but no A receive/PTT arbitration of its own. A queued WXBOT request must remain queued/deferred or report a clear unavailable result while A has priority; it must not silently switch to Internet.

### Engineering consequence

The first hardware-TNC integration now gates at the radio's final fragment handoff, with a voice hold spanning the complete PCM drain. This covers structured APRS packets from outbox messages, automatic ACKs, software beacons, and WXBOT when they use the APRS channel ID. The receive handler also suppresses APRS B RF side effects while live status identifies A receiving. Firmware-originated position beacons enabled by `_syncPositionNotification` previously bypassed this queue. **Addressed at source level:** the radio driver now defers notification registration until A/B channel records are known and suppresses registration while APRS is assigned to B; normal position-sharing behavior is preserved outside that mode. This is not hardware-verified. Software-modem queued-packet arbitration now also observes voice PTT; remaining work is stronger mode/availability validation and hardware verification of dual-watch, beacon suppression, and PTT VFO selection.


## Radio queue boundary findings (2026-12-21)

- `Radio._onTransmitDataFrameEvent` is the common broker entry for structured `TransmitDataFrame` requests. It routes AX.25 packets through `transmitTncData`; BSS packets use a separate path and must not be mistaken for APRS.
- `transmitTncData` resolves the actual target channel before choosing hardware versus software modem. For a default-channel packet it may select VFO B when dual-watch status currently reports B; for an explicit APRS channel ID it retains that channel ID.
- APRS software AFSK is explicitly VFO-A-only. When APRS is assigned to B, the current implementation falls back to the hardware TNC rather than sending software-modem PCM on the wrong frequency.
- **Implemented (source-level):** Each hardware-TNC fragment now retains its target channel name. `_trySendNextFragment` publishes APRS queued/transmitting state at the final handoff point and pauses queued TNC fragments while a voice PTT hold is active.
- **Implemented (source-level):** The radio observes the explicit `TransmitVoicePCM {hold:true/false}` lifecycle. The Comms tab claims the hold before the first microphone chunk and keeps it through the 500 ms drain.
- **Implemented (source-level):** Comms blocks PTT while an APRS hardware-TNC frame is already handed to the radio. Queued-but-not-started APRS yields to PTT; once voice releases its hold, the queue resumes. A started frame is allowed to finish because no verified radio-level abort exists.
- **Addressed at source level:** The software-modem queue subscribes to the radio-scoped voice hold, defers queued frames, and retains PCM that finishes encoding during PTT until voice ownership clears. This does not affect APRS-on-B's current hardware-TNC fallback; it protects the existing A-only software-modem path.
- **Addressed (source-level):** The radio's position notification is now withheld in APRS-on-B mode, preventing the firmware's own position beacon from bypassing the app queue. Registration is delayed until A/B channel assignment is fully known, then restored automatically when APRS is no longer assigned to B.
- **Hardware check still required:** Confirm that cancelling the firmware notification prevents further radio-originated beacons and that no already-scheduled beacon is emitted during a mode transition.

## Receive-side arbitration boundary (2026-12-21)

- Hardware TNC receive fragments are assembled in `Radio._handleDataReceived` / `_accumulateFragment`; the complete frame is emitted to `UniqueDataFrame` with channel ID and resolved channel name. APRS decoding and automatic ACK are downstream in `AprsHandler._onUniqueDataFrame`.
- **Implemented (source-level):** `AprsHandler._onUniqueDataFrame` checks the originating radio's live `Settings` before decoding a frame named `APRS`. When APRS is assigned to B, it suppresses RF decode/history/message/ACK/notification side effects while either the radio publishes an active voice-transmit hold or live `HtStatus` positively identifies A receiving. The hold signal is published by the radio driver and covers PTT even when receive status is stale.
- The shared pure predicate deliberately fails open for unknown/stale receive status when no voice hold is active, legacy APRS-on-A, APRSSat, or a current channel other than A. APRS-IS and historical packet loading use separate paths and are not suppressed by this RF-only check.
- **Implemented (source-level):** The hardware TNC send boundary uses the live typed radio settings/status to pause queued APRS-on-B while A is receiving.
- Software-modem PCM receive routing is already channel-tag aware: `AudioDataAvailable` uses the stream's channel name first, selecting the APRS modem only for channel name `APRS`; stale current-channel state is only a fallback when the stream is unnamed. Thus an A-channel voice audio stream is not intentionally fed into the APRS decoder.
- Existing tests verify dual-watch UI follows reported current channel and receive flags. New pure predicate tests cover positive A receive, B receive, legacy APRS-on-A, idle/TX, APRSSat, same-channel ambiguity, missing APRS channel, and active voice-transmit hold with stale status. Flutter tests passed in CI run 50861726652; radio hardware validation remains outstanding.


## APRS-on-B frequency editing implementation (2026-12-21)

- The Plus UI now routes keypad and tuning-step edits to a dedicated APRS-B action only while the live B memory slot is named `APRS`. Ordinary B free-tune remains unavailable and is not falsely simulated.
- The native action resolves `RadioSettings.channelB` as a channel-list index, verifies that the record is named `APRS`, rejects fixed-frequency or locked-radio cases, and writes both RX/TX frequency through the existing `WriteChannel` broker event.
- Existing radio code confirms a successful `WRITE_RF_CH` reply triggers a serialized `READ_RF_CH` refresh. The UI derives its displayed frequency from the updated channel state, not an optimistic local value.
- The app checks the reported `FreqRanges` for FM TX/RX capability (mode 2). This is strictly a hardware capability check; no amateur-radio legality whitelist is imposed. Missing range data fails closed.
- The B card exposes a visible default-reset action. The default can be edited in the APRS page's APRS radio settings, and APRS channel configuration persists the selected regional/custom frequency as the default. Regional fallback uses the locale-derived APRS frequency (US: 144.390 MHz).
- A pure capability helper and unit tests were added. Tests have not yet been executed; no Flutter analyzer, Android runtime, or physical-radio test is claimed.


## Channel-write confirmation reporting (2026-12-21)

- `Radio.setChannel` now retains the requested channel record metadata by channel ID until the matching `WRITE_RF_CH` acknowledgement arrives. The radio publishes a `ChannelWriteResult` event containing channel ID, success/status, and requested RX/TX frequencies, then performs the existing readback after success.
- Plus correlates the acknowledgement to the requested APRS B frequency, so an unrelated power-setting write to the same channel cannot falsely confirm the frequency change. A rejected write is reported, a missing acknowledgement times out, and the displayed frequency remains derived from radio-confirmed channel state.
- Pending write metadata is cleared on radio disconnect. The source change passed Flutter analysis and automated tests in CI run 50861726652; hardware testing remains outstanding.


## Hardware-TNC / voice PTT interlock implementation (2026-12-21)

- The hardware fragment queue now retains the target channel name on each fragment, allowing the driver to identify APRS traffic at the final send boundary.
- The radio publishes `AprsRadioTxState` with queued/transmitting/idle phases. The Plus Comms tab blocks PTT only while an APRS frame is already handed to the radio; merely queued APRS traffic yields to voice.
- Physical-radio PTT claims the radio voice hold before VFO-A selection, preventing a concurrent B/C selection while the Settings readback is pending. The hold remains through microphone PCM and the existing 500 ms post-release drain until `TransmitVoicePCM {hold:false}`. The radio pauses queued TNC fragments and the APRS receive handler suppresses B RF side effects while that hold is active.
- Once a frame's first fragment is in flight, the current radio protocol path has no verified abort. The UI therefore waits for all fragments to be acknowledged before admitting voice PTT; it does not claim immediate interruption.
- This covers APRS-on-B's current hardware-TNC fallback and all structured APRS frames routed through that queue. A further source-level gate now pauses the software-modem packet queue during voice PTT, holds a bundle whose encoding finishes during PTT, and informs XARA/VARA that the radio is busy. This prevents queued/not-yet-handed software packet audio from starting over voice. It does not provide a verified abort or completion signal for a PCM burst already handed to the radio; PTT admission against that already-dispatched software burst remains a limitation. Physical PTT now selects A and waits for Settings readback before PCM, but actual RF VFO behavior still needs hardware confirmation. Firmware-originated position beacons are now suppressed in APRS-on-B by withholding position-notification registration.
- Validation completed in CI: Flutter analysis and the full automated test suite passed in run 50861726652. Still required: radio hardware tests for queued-vs-in-flight PTT behavior and firmware confirmation of voice VFO selection.


## APRS-on-B A-priority receive/transmit gate (2026-12-21)

- Added a shared pure predicate in `src/lib/radio/aprs_arbitration.dart`. It returns true only when APRS is assigned to B, live status says the current channel is A and receiving, and the radio is not transmitting. It intentionally excludes APRS-on-A, APRSSat, unknown APRS channel, and ambiguous same-channel assignments.
- The hardware-TNC queue uses the live typed radio settings/status to defer an APRS frame before its first fragment is handed to the radio while A is receiving.
- `AprsHandler` applies the same predicate to incoming `UniqueDataFrame` events before decoding. This prevents suppressed APRS-on-B RF frames from entering APRS history, message events, automatic ACK generation, or notifications while A is actively receiving.
- APRS-IS and historical packets are unaffected because they do not pass through this live RF frame gate.
- New unit tests cover the pure predicate and passed in CI run 50861726652; physical dual-watch tests are still required. The implementation depends on the firmware's `HtStatus.currChId` and `isInRx` accurately reflecting the active receiving VFO.


## Software-modem / voice ownership gate (2026-12-21)

- **Implemented (source-level):** The software modem subscribes to the radio-scoped `VoiceTransmitHeld` event emitted by the physical radio driver.
- AFSK/PSK packet frames remain queued while voice owns the radio. A CSMA slot cannot begin a packet during the hold, and a bundle that finishes encoding after PTT claims the radio is retained as held PCM rather than dispatched.
- Previously encoded PCM is not released until the voice hold clears and channel-clear checks pass. The same hold is combined with actual receive activity for XARA and VardeFM channel-access inputs.
- The voice hold is initialized from the broker's stored state when a modem pipeline is created, avoiding a missed hold when a pipeline is created after PTT starts.
- **Limitation:** Once a software-modem PCM burst has already been dispatched to the radio audio path, the inspected protocol exposes no reliable completion callback or abort command. This change does not claim that such a burst can be safely interrupted or that PTT will always wait for its final RF tail. APRS-on-B currently uses the hardware-TNC fallback, so this caveat principally affects legacy software-modem operation.
- **Validation:** Source-level checks plus successful Flutter analysis and full automated test suite in CI run 50861726652. Radio runtime and hardware verification have not been performed.


## Software-modem voice-PTT regression coverage (2026-12-21)

- **Tests added:** `software_modem_rx_gate_test.dart` now exercises the radio-scoped `VoiceTransmitHeld` event for AFSK1200, AFSK1200Dart, and XARA. Each case queues a packet while voice owns the radio, asserts that no PCM transmit starts during the hold, then releases the hold and verifies the packet resumes.
- **Executed:** The tests passed in GitHub Actions run 50861726652 (2,261 total Flutter tests passed).
- **Scope:** These tests cover queued/not-yet-handed packets. They do not establish an abort or completion signal for PCM already dispatched to the radio.
