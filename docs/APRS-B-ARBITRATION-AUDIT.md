# APRS on B — RF Routing and Arbitration Audit

**Date:** 2026-12-21  
**Branch:** `feature/vero-basic-interface`  
**Status:** Source audit; no radio hardware validation performed.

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

**No APRS-on-B routing, receive arbitration, or packet-interrupt behavior is claimed as implemented or hardware-verified by this audit.**


## Additional PTT and WXBOT path audit (2026-12-21)

### Voice PTT path

- `CommsTab._canPtt` currently requires audio enabled, a connected current radio, microphone support, no radio usage lock, VFO A not named `APRS`, and no other active voice transmission.
- `_startPtt` rechecks that predicate before opening the PTT forwarding window. Microphone PCM is then dispatched as `TransmitVoicePCM` to the currently selected radio device; it carries no explicit VFO/channel selector. The physical radio's voice transmit selection therefore depends on the radio's live A/B state and firmware behavior, not on a channel ID in the PTT event.
- This existing A-is-APRS guard is appropriate for the legacy AFSK-on-A path, but it is not an APRS-on-B arbitration mechanism. It does not inspect A receive activity, an APRS packet in progress, or a dedicated APRS mode state.
- Do not remove the legacy A guard globally: non-Plus/Classic workflows and existing A-based APRS/software-modem use still need their protection. A future Plus B mode needs an explicit voice-A route/eligibility signal and a shared packet arbiter, while preserving the legacy guard for A-assigned APRS.
- The 500 ms post-PTT PCM drain means voice transmission ownership persists briefly after pointer release. Arbitration must retain the voice-priority hold until `TransmitVoicePCM {hold:false}` is dispatched after the drain, not merely until the UI button is released.
- No code evidence found in this pass proves that `TransmitVoicePCM` explicitly selects VFO A. This must be established from radio protocol/firmware behavior before claiming voice always keys A in dual-channel mode.

### WXBOT path

- Manual Plus WXBOT requests reuse the existing APRS weather-report composition/sending path.
- Automatic Plus requests read the saved WXBOT location, time and report settings, create an APRS message addressed to `WXBOT`, and are explicitly RF-only; the scheduler does not use APRS-IS as a fallback.
- Both manual and automatic requests ultimately enter the APRS message workflow/outbox. Consequently, they can inherit a central gate only if that gate is applied at the actual RF dispatch boundary (not just in the Plus scheduler).
- The existing automatic scheduler has a pending-request timeout, but no A receive/PTT arbitration of its own. A queued WXBOT request must remain queued/deferred or report a clear unavailable result while A has priority; it must not silently switch to Internet.

### Engineering consequence

The safest initial integration point remains the radio-scoped RF dispatch boundary, with a separately tracked voice hold spanning the complete PCM drain. UI-level PTT checks alone cannot protect automatic ACKs, beacons, outbox retries, and WXBOT. Before implementation, verify the physical radio's PTT VFO selection in dual-watch and whether native status/transport can distinguish APRS packet TX from voice TX at the required boundary.


## Radio queue boundary findings (2026-12-21)

- `Radio._onTransmitDataFrameEvent` is the common broker entry for structured `TransmitDataFrame` requests. It routes AX.25 packets through `transmitTncData`; BSS packets use a separate path and must not be mistaken for APRS.
- `transmitTncData` resolves the actual target channel before choosing hardware versus software modem. For a default-channel packet it may select VFO B when dual-watch status currently reports B; for an explicit APRS channel ID it retains that channel ID. This is an important distinction for ensuring APRS explicitly targets the assigned B channel rather than relying on whichever VFO is currently selected.
- APRS software AFSK is explicitly VFO-A-only. When APRS is assigned to B, the current implementation falls back to the hardware TNC rather than sending software-modem PCM on the wrong frequency. Any future B-mode software modem support requires a genuinely B-capable transmit path; changing only the channel ID cannot make A-only PCM transmission safe.
- Hardware-TNC transmission is fragmented into `_tncFragmentQueue`. The queue entry currently retains bytes, fragment order, tag and deadline, but **does not retain channel ID, region ID, or channel name**. Those fields are present on the complete `TncDataFragment` before fragmentation but are discarded from the queue entry. Therefore a dequeue-time APRS/voice arbitration gate cannot reliably identify the target channel from the queued item as currently designed.
- A robust hardware queue gate will need to retain immutable per-frame target metadata on every queued fragment (including whether it is APRS and the exact target channel/region), and preserve it across fragment acknowledgements. It must never re-resolve the target from current VFO selection after the frame has been accepted.
- `_trySendNextFragment` is the final hardware-TNC handoff point and already checks radio status for clear channel / TX. It is a strong enforcement point for pausing a not-yet-started APRS frame while voice A owns the radio, provided queue metadata is first preserved. A frame already in flight must finish under the existing fragment semantics.
- Software modem PCM bypasses this hardware fragment queue. It therefore needs a separate but coordinated gate before PCM is handed to the radio, and its active transmission state must be held until the modem's final PCM hold=false event. A single hardware-queue check alone would be incomplete.
- The generic `TransmitVoicePCM` subscription in `Radio` currently only cancels the TNC transmit-stall watchdog; it does not track voice ownership or arbitrate queued APRS packets. This confirms that shared voice/APRS arbitration is not present today.


## Voice versus software-modem PCM identification (2026-12-21)

- Voice PTT PCM is dispatched with `hold: true` while forwarding microphone chunks and a final `hold: false` when the post-release drain completes (or immediately on microphone teardown). This provides an explicit voice-session lifecycle signal at the radio broker boundary.
- Software-modem PCM (AFSK/PSK/XARA/VardeFM) is dispatched with `IsDataFrame: true` (and no voice `hold` lifecycle). This gives the broker consumer a reliable discriminator between voice PCM and packet-modem PCM; do not infer the difference from payload size or timing.
- This distinction makes a radio-scoped voice ownership latch feasible: set it on voice `hold:true`, clear it only on the matching final `hold:false`, and keep it active through the existing 500 ms microphone drain. Packet-modem PCM must not acquire or release that voice latch.
- The software modem also has its own clear-channel queue and may hold encoded PCM while receiving. A future APRS-on-B arbitration layer must coordinate the modem's queue/held PCM with voice ownership, rather than merely gating the final hardware TNC fragment queue.
- Care is required around multiple PTT sources or overlapping sessions: a simple boolean is only safe if the application guarantees one voice producer per radio. Otherwise use a session/token or reference-counted ownership model so one release cannot clear another active voice transmission.


## Receive-side arbitration boundary (2026-12-21)

- Hardware TNC receive fragments are assembled in `Radio._handleDataReceived` / `_accumulateFragment`; the complete frame is emitted to `UniqueDataFrame` with channel ID and resolved channel name. APRS decoding and automatic ACK are downstream in `AprsHandler._onUniqueDataFrame`.
- `AprsHandler._onUniqueDataFrame` currently accepts any incoming frame named `APRS` (or APRS satellite usage) without checking whether the live radio is currently receiving on voice VFO A. This is the correct downstream location to add an RF-only receive gate before decode, history insertion, notification, or ACK side effects, while leaving APRS-IS/historical packets untouched.
- The receive gate must use the originating radio's live `HtStatus` and `Settings`, and only suppress when the status positively identifies VFO A as the active receiving channel. Unknown/stale status must not be treated as proof that A is receiving. APRSSat remains its existing VFO-A special case and must not be conflated with the new APRS-on-B mode.
- Software-modem PCM receive routing is already channel-tag aware: `AudioDataAvailable` uses the stream's channel name first, selecting the APRS modem only for channel name `APRS`; stale current-channel state is only a fallback when the stream is unnamed. Thus an A-channel voice audio stream is not intentionally fed into the APRS decoder.
- Software modem transmission already tracks radio receive audio runs and holds all software-modem packet transmissions until reception ends. Hardware TNC queue checks RSSI and TX state but does not explicitly inspect `isInRx` or identify whether the active receiving channel is A or B. Explicit APRS-on-B arbitration still needs a channel-aware check.
- Existing dual-watch tests verify the UI's active VFO follows reported current channel and receive flags. They do not yet test APRS frame suppression, ACK suppression, or TX arbitration while A is receiving. Add focused tests at both the APRS handler and radio queue boundaries.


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
- Pending write metadata is cleared on radio disconnect. The source change has not yet been Flutter-analyzed or hardware-tested.
