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
