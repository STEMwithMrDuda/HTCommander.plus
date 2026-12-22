# HTCommander.plus — Stabilization Milestone 1

**Objective:** Deliver a safe, reliable, reproducibly buildable Android application that connects to supported radios and reliably performs essential radio and APRS functions.

**Status:** In progress  
**Working branch:** `feature/vero-basic-interface`  
**Created:** 2026-12-21

This is the working release-readiness plan. Keep it updated as findings are verified, fixes land, and evidence becomes available. The detailed audit findings remain in [PLUS-FEATURE-INVENTORY.md](PLUS-FEATURE-INVENTORY.md).

## Working rules

1. Do not start discretionary features during stabilization.
2. Preserve working upstream HTCommander behavior; inspect upstream before changing shared code.
3. Classify every finding as Plus-introduced, inherited upstream, inherited Flutter-port gap, or external/dependency issue.
4. Assign severity and release impact. Fix safety, data-loss, and reliability issues before cosmetic or optional work.
5. Each fix must include a regression test where practical.
6. Mark an item complete only with evidence: code change, passing focused tests, and relevant full-suite/build results. Hardware-dependent behavior remains unverified until tested on a physical radio.
7. Keep changes small, coherent, and buildable. Do not merge or release with unresolved critical blockers.
8. Record blockers that require the user's radio, credentials, decisions, or physical testing; ask only when genuinely needed.

## Milestones and checklist

### 1. Full technical audit
- [ ] Audit all application areas, not only Plus-specific code.
- [x] Record initial WXBOT scheduler/reply-gate findings.
- [x] Record global transmit-permission bypass and compare with upstream.
- [x] Record credential storage gaps and secure-write failure behavior.
- [x] Record Audio Clips Flutter-port gap.
- [x] Record free-tune VFO power-control gap.
- [x] Record RepeaterBook write-confirmation and application-identity concerns.
- [x] Record WriteChannel radio-lock bypass.
- [x] Record dependency licensing, missing lockfile, and attribution concerns.
- [ ] Complete remaining audit coverage: APRS/AX.25, TNC framing/queues, Bluetooth/serial lifecycle, audio/PTT, settings migration, persistence, error handling, permissions, platform differences, accessibility, and release packaging.
- [ ] Consolidate duplicate findings, assign stable IDs, severity, owner/path, upstream classification, and acceptance tests.

### 2. Resolve release blockers
- [ ] P1: Enforce global transmit permission at every RF ingress, including PCM/audio and background producers; cancel queued/in-flight transmission safely and preserve unkey/unkey-release behavior.
- [ ] P1: Enforce radio locks consistently for channel/configuration writes without breaking internal lock setup.
- [ ] P1: Fix Plus/Offstage Classic WXBOT dual-scheduler ownership and ensure Plus automatic sends cannot escape the selected-radio boundary.
- [ ] P1: Correlate WXBOT send failures to their pending request so failed enqueue/storage does not hold the gate until timeout.
- [ ] P1: Make secure credential writes report success; preserve legacy credentials until secure migration/write is confirmed.
- [ ] P2: Correct WXBOT callsign matching to exact base callsign plus valid SSID.
- [ ] P2: Fix free-tune VFO A/B power read/write using existing radio-settings bitfields; preserve unrelated bits and validate hardware values.
- [ ] P2: Fix malformed Classic WXBOT preference cleanup/timer cancellation.
- [ ] P2: Decide whether Audio Clips is required for the first Plus release; if so implement through existing audio/transport paths, otherwise clearly document the Flutter limitation.
- [ ] Resolve RepeaterBook write confirmation and app identity/registration before distribution.
- [ ] Resolve FlutterBluePlus commercial-license obligations or choose a compatible alternative.
- [ ] Track dependency lockfile and package notices/attribution.
- [ ] Add the required Plus attribution to the visible About dialog.

### 3. Reproducible build and automated verification
- [ ] Pin dependency resolution with a tracked lockfile and deterministic CI.
- [ ] Verify dependency licenses and notices for the complete transitive/native dependency set.
- [ ] Run formatter and static analysis cleanly.
- [ ] Run all unit, widget, and integration tests on the current branch.
- [ ] Fix existing flaky/failing tests (including the previously observed XARA latency test) or document a reproducible justified exception.
- [ ] Build a clean Android release APK from the current audited commit.
- [ ] Verify APK artifact, signing configuration, install, launch, permissions, and upgrade path.
- [ ] Preserve CI logs and commit SHA as evidence.

### 4. Physical radio integration validation
- [ ] Confirm supported radio model/firmware and connection mode.
- [ ] Pair/connect, disconnect, reconnect, and recover from app/radio restarts.
- [ ] Read/write channels, frequencies, tones, offsets, power, and settings; confirm by radio readback.
- [ ] Verify receive and transmit on A/B, PTT/key-up/key-down, lockout, and mid-transmission disable.
- [ ] Verify APRS receive, decode, transmit, acknowledgments, path, and message delivery.
- [ ] Verify TNC queue arbitration under voice, APRS, and PTT contention.
- [ ] Verify RepeaterBook lookup and programming with readback.
- [ ] Verify audio paths and recovery after interruptions.
- [ ] Test prolonged operation and repeated connection cycles.

### 5. Release candidate and acceptance
- [ ] Freeze discretionary feature work.
- [ ] Close all critical/high release blockers or explicitly document accepted risks.
- [ ] Produce a versioned candidate APK and release notes.
- [ ] Verify license, attribution, privacy, permissions, and distribution obligations.
- [ ] Run end-to-end regression on the candidate build.
- [ ] User acceptance test on actual hardware.
- [ ] Tag and archive the validated release candidate and evidence.

## Current known release blockers

See the dated sections in `PLUS-FEATURE-INVENTORY.md`. Initial confirmed high-risk areas include:
- Global transmit-permission bypass through shared PCM ingress and background producers (also present upstream).
- Radio-lock bypass for `WriteChannel` (also present upstream).
- WXBOT competing schedulers in the Plus screen and hidden Classic APRS tab.
- Credential allowlist/fallback gaps and possible credential loss when secure-store writes fail (also present upstream).
- FlutterBluePlus licensing/commercial-use requirement.
- Missing reproducible dependency lockfile.
- Missing visible Plus attribution.

These are findings, not assertions that fixes have been implemented. No physical-radio validation or release acceptance is claimed yet.

## User involvement and blockers

Proceed independently with source review, code changes, tests, documentation, and CI where available. Contact the user only for information or actions that cannot be safely inferred or completed remotely (for example, physical radio testing, credentials, licensing decisions, or product-scope decisions). If work is blocked by unavailable tooling, repository permissions, or a required external action, document the exact blocker and ask one concise question.

**Session limitation:** Work does not continue autonomously after a chat/session stops or freezes. A scheduled repository/CI watchdog is configured to report stale repository activity, CI failures, or explicit user-action blockers; it does not detect a frozen chat or continue development work.

## Active remediation work (2026-12-21)

Code changes have begun on the Critical transmit-permission item and the High WXBOT scheduler/pending-gate items. They are deliberately **not checked off** in the acceptance checklist yet: the latest commits still need a completed full CI run and targeted integration coverage. The detailed implementation notes and commit evidence are in `PLUS-FEATURE-INVENTORY.md`.

- [ ] Verify all audio PCM producers are blocked at the shared `RadioAudio` ingress when permission is disabled, while hold-release remains possible.
- [ ] Verify global permission revocation cancels the engine's queued PCM and prevents subsequent hardware-TNC fragments after ACK.
- [ ] Verify hidden Classic APRS tab cannot schedule WXBOT while Plus Home is active.
- [ ] Verify exact WXBOT callsign matching and correlated send-error release.
- [ ] Complete full CI on the latest branch head; previous attempts were cancelled by later commits and do not count as validation.


## Update — 2026-12-21 (continued stabilization)

- Added a central guard for WriteChannel events during active radio locks and a regression test for lock/release behavior. This is an inherited upstream defect; the fix is in Plus.
- CI run 209 has passed dependency resolution and static analysis and is currently executing the full Flutter test suite. It was triggered by the radio-lock code/test changes. Do not treat the lock fix or the earlier transmit/WXBOT changes as validated until this run completes successfully.
- Expanded the lock audit beyond WriteChannel: VFO switching, A/B channel switching, region rename, and APRS path writes already have lock checks. FM broadcast controls and BSS settings remain policy-review candidates; raw-command forwarding needs special care because it supports hosted/diagnostic workflows. These are documented as unresolved review items, not confirmed defects.
- Identified EchoLinkPassword as another persisted credential that must move to secure storage. The simple-string secret candidates are now EchoLinkPassword, WinlinkPassword, AllStarWtToken, AllStarPassword, and AllStarNodePassword. The AllStarNodes embedded per-node IAX secret remains a separate typed migration.
- Reproducible dependency resolution remains open. CI currently runs flutter pub get but does not retain the generated lockfile, and Android APK builds are opt-in manual workflow dispatches rather than part of every test run.


## Update — 2026-12-22 (CI triage and lock hardening)

- The previous full test run's widget failures were traced to the new fail-closed transmit default: tests that expected a composer had not explicitly enabled transmission. Updated those widget-test fixtures to opt in. The APRS-on-B test also had an incorrect status-frame fixture (it asserted channel 15 while supplying an A-channel frame); corrected it to the established B-channel status bytes.
- A subsequent analyzer run caught two missing `data: null` arguments in the new FM seek regression test. Corrected them before the next validation attempt.
- Extended lock enforcement to FM mode/frequency/seek and BSS settings. Added a central raw-GATT guard: only an explicit read-only command allowlist is accepted while a radio lock is active; raw `HT_SEND_DATA` and `DO_PROG_FUNC` are rejected unless transmit permission is enabled. Added tests for these paths.
- Expanded secure storage coverage to EchoLink, EchoLink proxy, Winlink, and AllStar string credentials. Standalone web sessions no longer read or write allowlisted secrets through plaintext SharedPreferences; they remain in memory only. Legacy browser copies are not automatically erased, and typed `AllStarNodes` IAX secrets still need a separate migration.
- Latest code/test validation is queued for commit `c8af51c4e5a6b3355d005af4a951e9711600f0fe` (workflow run 50932501950). Do not treat the changes as validated until analysis, the full test suite, and the Android build gate are complete.


- **Validation update:** the current CI run (50933230652, commit `ac90b974cd1db1398a03fcae1d2f5b2aa19bc725`) passed Flutter/Dart static analysis with the expanded raw-command, FM/BSS lock, credential allowlist, and web secure-storage changes. The full test suite is now running; Android debug build follows if tests pass.


- **New P1 security finding and mitigation:** `AllStarNodes` contained embedded IAX secrets but was not classified as a secret by the host bridge, so its full value could be included in hosted-browser settings sync. Added explicit host-only secret classification and a regression test. Typed secure at-rest migration for the embedded node secrets remains open.


- **GPS/position TX safety:** identified that GPS sharing could call `Radio.setPosition()` without checking global transmit permission or an active radio lock. Added guards in both the GPS event path and the public radio method, added `SET_POSITION` to the raw-command transmit gate, and added regression tests. CI validation pending.


- **Latest validation:** CI run 50934899689 passed Flutter/Dart static analysis on the GPS-position safety changes and AllStar browser-sync mitigation. Full Flutter tests are running; Android debug APK build follows if they pass.


- **CI validation result:** run `50934899689` completed Flutter analysis and the full test suite successfully. Android debug APK build then failed before app compilation because inherited Gradle 8.14 / AGP 8.11.1 / KGP 2.2.20 settings were below Flutter 3.50.4's required versions.
- **Android toolchain remediation committed:** Gradle wrapper 9.3.1, AGP 9.1.1, and KGP 2.4.10. CI rerun pending; do not treat Android build as validated until APK artifact upload succeeds.


- **Latest CI validation (run `50937853256`, commit `3b1b5ffb`):** Flutter/Dart analysis and the complete Flutter test suite passed, but Android debug APK compilation subsequently failed at `:app:compileDebugJavaWithJavac`: the generated plugin registrant referenced a missing `file_picker` 11.0.3 Android plugin class. This is an upstream 11.x / AGP 9 compatibility defect. The Plus branch has been upgraded to `file_picker ^12.3.0` and adapted to its federated API; the next CI run must validate the fix before the Android build is considered green.


- **Latest validation run (`50946149361`):** dependency resolution and Flutter/Dart static analysis pass with the `file_picker 12.3.0` compatibility adapter and the updated Windows dependency line. The full Flutter test suite is currently running after correcting two test-double compatibility failures from the previous run. Android debug APK build is gated on the suite completing successfully.


- **Validation update (2026-12-22):** run `50946149361` confirmed the two remaining test failures were caused by stale MethodChannel mocks for file selection; the 12.x federated picker calls the platform interface instead. The compatibility adapter now exposes an in-memory selection override for tests, and both the 64 KiB file-transfer test and radio-backup restore test use that seam. Latest validation run `50948996947` targets commit `5fce8d34807ee5e6187f2c785695da19f1359f96`; it is in progress. Do not mark picker migration or Android build complete until analysis, full tests, and APK artifact upload succeed.


## Update — 2026-12-22 (Bluetooth initialization lifecycle)

- Moved Classic and BLE transport-disconnect watcher registration to immediately after the transport enters the service's connected-radio map and before `Radio.connect()` performs its initial handshake. A radio that disconnects during initialization can now trigger the normal unexpected-disconnect cleanup instead of leaving a stale device entry.
- Added a post-handshake ownership/state check before completing initialization. A transport that disconnected or was removed during the handshake is not treated as a usable radio.
- Code commit: `31e44858c65929c95854637f779d8eecfe46c23b`. CI run `50950465829` is pending; this change is not yet validated.
- Remaining validation: add deterministic disconnect-during-handshake and handshake-exception tests; verify Classic failure cleanup and native Bluetooth behavior on hardware. The current test suite has no dedicated BluetoothService lifecycle test harness.
- AllStar per-node IAX secrets remain a P1 migration item. The legacy secret exists in both `AllStarNodes` and `LastAllStarNode`; it must be moved atomically to secure storage and hydrated before UI publication or reconnect. Do not strip `Secret` from the shared node model until editors, active-call snapshots, and backup/recovery paths are migrated together.


## Update — 2026-12-22 (Bluetooth teardown hardening)

- Classic connection initialization now unwinds its registered transport, Radio, RadioAudio, disconnect watcher, and Classic-device registration when an exception occurs after the RFCOMM connection succeeds. This closes a stale-map/reconnect failure path in the catch branch.
- Radio now retains its transport state/data stream subscriptions, handles stream errors/closure as disconnects, and cancels both subscriptions before disposal. Previously these listeners were untracked and could outlive the Radio instance.
- RadioAudio now stops its session when its audio data or connection-event stream errors or closes, rather than logging an error while leaving its running flag true.
- macOS Bluetooth Classic control/audio EventChannel errors and closure now emit per-address disconnect events and close per-device data streams, preventing stale connected state when the native event channel fails.
- Commits: d066c7bb52e3ca25fba44c102fb03e92efd66ab7, ca7ba09a1c5c16e0b962b7d7c62dc1287c150331, 23985389339329e7b0d44f579dbaf78afea40c7a, 42f9418138daca5fa46deae9780339edf07e8f2f.
- CI runs for earlier Bluetooth lifecycle commits were superseded/cancelled by subsequent pushes. The latest combined code still needs a completed analyzer + test run; no Android build result is claimed. Deterministic Bluetooth failure-injection tests and physical-device checks remain open.


## Update — 2026-12-22 (transport lifecycle regression test)

- Added `src/test/radio_transport_lifecycle_test.dart`, using an in-memory RadioTransport to verify a data-stream error transitions Radio to disconnected and Radio.dispose cancels both transport subscriptions.
- Test commit: 65a5a875862906cb207a0e32b5f59dbe3f7639b5. CI run 50951499032 is pending; this regression test and the combined lifecycle changes are not yet validated.


## Update — 2026-12-22 (latest branch verification)

- Flutter CI run 50965324103 completed successfully on branch head commit 514e2e4d4d0c2d570c16e9156eeda68fad655958. This confirms dependency resolution, static analysis, and the full Flutter test suite for that exact commit.
- Android debug APK workflow was previously manual/limited to Android dependency-file changes, so ordinary Dart fixes could remain unbuilt. Expanded its push path filter to all `src/**` changes (and its own workflow file) so subsequent development commits receive an Android build and artifact upload automatically. The triggering commit will verify this change.
- Android Debug APK CI run [51065351632](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51065351632) completed successfully on commit `dbc0051f3d98d03ba337f499c18f5536401d18c7`; dependency resolution, APK build, and artifact upload all passed. The only change from the Flutter-tested commit `514e2e4d4d0c2d570c16e9156eeda68fad655958` was the Android workflow path-filter update, so no app source changed between the two verification runs.
- Flutter CI run [50965324103](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/50965324103) passed static analysis and the complete test suite on `514e2e4d4d0c2d570c16e9156eeda68fad655958`: **2,339 passed, 5 skipped**.
- Uploaded APK artifact `htcommander-plus-android-debug` (ID `17549682797`) is available until 2026-12-29 13:16 UTC. Its ZIP SHA-256 is `8f13369da243341f3b1b39d04e3ad058f8925183f41cf4aa76b1530d79ec3259`; the downloaded archive was inspected and contains `app-debug.apk`. This confirms packaging only, not installation, runtime behavior, or radio compatibility.
- The dependency lockfile is still generated and uploaded by CI rather than tracked in the repository; deterministic dependency pinning remains open. Phone-only install/smoke tests and the wider full-application audit remain incomplete.


## User UI review — 2026-12-22 (Android portrait feedback)

The user reviewed the installed Plus build and requested the following product/UI changes. Track these independently from stabilization/security work; do not mark complete without code and verification evidence.

### Layout and navigation
- [ ] Replace the large top brand/action header with a compact header: small connection indicator/control and Settings gear only. Keep Settings in the bottom navigation; remove duplicate large top actions.
- [ ] Move the Edit layout action into Settings.
- [ ] Reduce bottom navigation height substantially (target about half the current height), and correct page/safe-area insets so every page can scroll to its true bottom without content being hidden behind the fixed navigation.
- [ ] Keep a prominent red hold-to-talk PTT control persistently available on every page, integrated into the bottom bar. Reuse the existing PTT/audio pipeline; preserve pointer release, cancellation, disconnect and background safety.
- [x] Preserve existing theme choices; user explicitly likes the themes.

### Radio and FM Radio
- [ ] FM Radio currently navigates to a nonexistent page, leaving no content and stale selected-page state. Route to a real Plus FM page/action that invokes the existing native FM radio dialog and updates navigation consistently.

### Channels
- [ ] Replace the read-only, connected-radio-only channel list with the VERO-style starter channel library and direct per-entry actions: load/tune to A, load/tune to B, and Save as a radio memory. Avoid action popups where practical.
- [ ] Remove the band-plan section from Plus entirely.
- [ ] Build a capability-aware starter set: calling frequencies for bands supported by the connected radio, appropriate SSTV operating presets, configurable regional APRS default, and optionally RepeaterBook-sourced local repeaters. Consider NOAA receive-only presets only when radio receive capability supports them. Do not imply a preset authorizes transmission or add unsupported bands.
- [ ] Brainstorm/validate the exact regional SSTV frequencies and radio-capability matrix before populating final presets; no guessed channel frequencies.

### APRS messaging
- [ ] Make the Messages page an APRS feature launcher with distinct workflows for APRS text message, position/beacon sharing, email via supported APRS services, Winlink, weather/query services, bulletins and message history. Reuse existing APRS Messenger and transport/delivery paths; label availability and routing honestly.

### SSTV scope
- [ ] Rename Explore to SSTV in Plus navigation and page content.
- [ ] Remove ISS and amateur satellite operations from the Plus SSTV page. This is an explicit scope exclusion; do not reintroduce satellite operation there.

### Acceptance checks
- [ ] Test all pages in Android portrait; bottom content must remain reachable.
- [ ] Verify PTT remains visible on every page and always unkeys on release/cancel/navigation/disconnect/background.
- [ ] Verify FM navigation opens the actual supported native dialog and highlights the correct navigation item.
- [ ] Verify starter preset A/B tuning and Save actions against the connected radio, with radio readback where available.
- [ ] Verify APRS launcher actions enter the intended existing workflows and do not falsely claim message delivery.


### Implementation notes — 2026-12-22 (first UI pass)
- Updated `src/assets/vero/vero-basic-radio.html`: reduced the top header to the HT+ mark, connection control and Settings gear; removed the redundant header Settings text action and moved Edit layout into Display preferences in Settings.
- Reduced the mobile bottom bar footprint and reserved page-bottom space for scroll reachability. Moved the existing PTT button element into the persistent bottom navigation, preserving its existing native bridge handlers/state, with compact PTT/TX labels. Added blur/background release handling to the existing hold-to-talk lifecycle.
- Added a real FM page entry point that calls the existing `fmRadio` bridge action (native dialog); made `go()` fail safely for missing pages rather than throwing and leaving stale navigation selection.
- Renamed Explore to SSTV and removed ISS/satellite operations from that page. Removed the band-plan card.
- Expanded the Messages page into a launcher for APRS messaging, position/beacon settings, Internet/email tools, Winlink, weather/query/bulletin activity and history. These are entry points to existing HTCommander workflows, not newly implemented delivery services.
- Commits: `39bbfc34c5cc55f29ddeba39abe331f221f1959a` and `9d2705746ab73202001d1406a4b6812d02e6acee`.
- GitHub Issues are disabled for this repository (API returned HTTP 410), so this stabilization document is the durable tracking location.
- CI for the first UI commit was superseded by the second. Current latest-commit checks: Flutter CI run `51113930023` and Android Debug APK run `51113930017`, both targeting `9d2705746ab73202001d1406a4b6812d02e6acee`; they were pending at the time of this note. Do not claim these changes validated or the APK ready until these exact runs complete.
- Still open: implement the VERO-style starter preset library with real A/B tuning and Save-to-radio-memory actions; finalize capability-aware/regional preset contents (including SSTV); make APRS position/email/Winlink actions launch their exact compose flows rather than generic service tabs; verify mobile scroll and PTT behavior on a device; verify FM dialog navigation; run CI against the latest documentation commit too.


### Follow-up APRS launcher review — 2026-12-22
- Audited the actual Plus-to-Classic tab handoff and the APRS/Comms tab subscriptions. The app's existing supported tab targets are APRS and Comms; the Plus message launcher had two stale `openAprsTools()` / `openComms()` references and two `Mail` tab requests that do not correspond to a supported tab target.
- Fixed the stale history/gallery shortcuts to request the existing APRS and Comms tabs, and redirected email/Internet and Winlink entries away from the nonexistent Mail target. The Winlink entry now explicitly says a dedicated Plus launcher is not yet available; the email description clarifies that APRS-IS is transport and that an actual regional gateway callsign/service is required. This avoids presenting generic or nonexistent navigation as a working email/Winlink implementation.
- Commit: `4a81b0bab4ad58886c4c1c2331222d23f20cfda5`.
- Remaining APRS work: add real position/beacon settings entry points using the APRS tab's existing beacon dialog, and implement an email gateway guided composer only after validating service/gateway configuration. Do not claim email or Winlink sending is implemented in Plus yet.
- Channel library remains the next larger feature. The existing bridge already supports the `tune` action through `tuneVfoFrequency` and existing radio channel loads through `loadChannel`; a real Save action must be built around the upstream channel write/add flow and must not be browser-only persistence.


### Starter channel implementation — 2026-12-22
- Added a starter-channel section to the Plus Channels page with two initial US FM simplex calling presets: 2 m (146.520 MHz) and 70 cm (446.000 MHz). These are deliberately a small first set, not a claimed complete channel plan. SSTV, APRS-default, regional variants, repeaters and receive-only NOAA remain separate follow-up work; NOAA must remain gated by the radio's reported capability.
- Each starter preset now has direct Tune A and Tune B actions using the existing validated `tune` bridge command and native VFO selection. These are frequency tunes, not fake saved radio memories.
- Added Save to radio. The bridge checks reported radio memory capacity, finds an unused slot, constructs an FM channel proposal and opens HTCommander's existing native `showRadioChannelDialog`; the established editor performs the confirmed `WriteChannel`. It does not save to browser local storage.
- Initial render was explicitly wired to populate the starter list, and the removed band-plan renderer is no longer initialized.
- Commits: `f2c20e6675f9986b4af6c41dd3a6e2da3221a834`, `bf09bd9d0938ee32d44d8395fdff451f13dab21b`, `0122ca74b2ad2485e3bf6f5abbd65759b95c1004`, `5625d637e9b98de0ad0a49e74157e7bd3d32ab0e`, `44c3467f3086f7cf0ec48158a430071b57310b79`.
- Verification pending against the latest commit. The initial CI runs for intermediate commits were cancelled by subsequent pushes; only runs associated with the current head can validate this work.
- Before expanding presets: verify frequency support using the connected radio's reported ranges, verify memory slot indexing against representative radio firmware/readback, and add a user-visible region selector rather than assuming US presets for all installations. Confirm whether the current VERO hardware supports both bands/modes and do not imply transmit authorization.


### APRS position/beacon and SSTV navigation follow-up — 2026-12-22
- Added dedicated Plus bridge requests for APRS beacon settings and the existing software-position/beacon dialog. The APRS tab handles both by opening HTCommander's existing native dialogs; Plus does not implement a second beacon transmitter.
- Fixed the SSTV send button, which previously called an undefined JavaScript function. It now invokes the existing `sendSstvImage` bridge action and reuses the native Comms SSTV picker/encoder/audio path, including its existing audio/radio-busy safety checks.
- Renamed the built-in page route and layout-editor defaults from the stale internal `explore` identifier to `sstv`, so the route, tab label, and layout customization metadata agree.
- Improved the APRS gateway shortcut to open the existing guided APRS composer. Winlink is now described as not implemented, without a misleading button that opened the generic APRS tab.
- Commits: `77eb60aec34df43ba5aae8e389e8b06b3c2450f6`, `32c5b0fc6d437ef0af69494c160c4833d24deacb`, `d3f91c061015081b7748be488ae5273690fa5733`, `a6336ae8b3bd6e765cd7327f3e4cb69bd47e3967`.
- Verified by source inspection that `RequestSstvSendFromPlus` is consumed by the existing Comms tab and checks the native SSTV send-availability guard before opening the picker. APRS beacon/position requests are consumed by the APRS tab and call the existing native dialogs.
- CI must be checked against the current branch head after these commits. No APK/device test is claimed by this source review.


### Starter preset and APRS/SSTV verification notes — 2026-12-22
- Added a third US starter preset, 145.500 MHz 2 m FM SSTV calling, with a note to check local activity. This is a commonly used US convention, not a universal worldwide allocation. The VERO VR-N7500 product specification lists VHF 136–174 MHz and UHF 400–470 MHz, covering the three initial presets; still validate the connected radio's actual firmware/range settings before allowing tuning/transmission.
- Renamed the layout editor's default page display name from the stale Explore label to SSTV as well as its internal route identifier.
- Reference research: VERO product specifications; ARRL US band plan for 146.520/446.000 calling frequencies; SSTV community references identify 145.500 MHz FM as a commonly used US 2 m SSTV calling frequency. Local band plans and current activity take precedence.
- Latest code commit: `44835dc0264276995122e579e50a91fe850b42ba`. CI runs created for the preceding code commit `a6336ae8b3bd6e765cd7327f3e4cb69bd47e3967` do not verify this newer preset commit; trigger/confirm CI against the current head before calling it validated.


### One-shot APRS position beacon — 2026-12-22
- Added a separate `Send my saved position beacon now` action. It routes through the app-wide existing `SendSoftwareBeacon` event and `SoftwareBeaconHandler`, preserving the existing callsign, location source, radio/APRS-IS route, and failure reporting behavior. It does not create a second APRS encoder or bypass the configured beacon policy.
- Added a distinct `Configure position beacon` action opening the existing software beacon configuration dialog, plus a separate radio beacon settings action. UI copy now explains that one-shot sending requires a configured software beacon.
- Commits: `81539f6c6b8d4f6826546eec39bf651f82bf47eb`, `364960b0e958865d0d62d6b5b3685d75036ca919`, `65cc81b60abea51f145bf1fabe293369b0ea63ec`.
- The Android/Flutter workflows currently running against `44835dc0264276995122e579e50a91fe850b42ba` predate these one-shot position changes. They cannot verify these newer changes. Trigger/confirm CI against the latest code commit once this batch is complete.


### Starter preset connection-state correction — 2026-12-22
- Source review found that the starter preset buttons were rendered once at WebView startup while the radio was disconnected. Their disabled state therefore would not refresh when a radio connected. The native-state handler now re-renders starter presets whenever connection state changes, enabling Tune A/B and Save only while connected.
- Commit: `581db19263adf57d29936b5edead69a27e6c2dd2`.
- This fix is source-reviewed but still requires CI/device confirmation. It is not yet included in the in-progress CI runs for earlier commits.


### Bridge validation tests — 2026-12-22
- Extended `src/test/vero_bridge_message_test.dart` with coverage for positive whole-number frequency parsing (including rejection of fractional, non-finite, nonnumeric and nonpositive values) and explicit A/B selection behavior, including the requirement to enable dual-channel mode before selecting B.
- Test commit: `429447e1d4ddd9015ea7ed13bb0a21a642da19cb`. Await CI on this exact commit before marking the tests passed.


### VFO/channel bridge regression coverage — 2026-12-22
- Extended `vero_bridge_message_test.dart` to cover positive integer frequency validation, explicit VFO selection and B-mode activation, memory-channel ID lookup, and the rule that the APRS memory cannot be loaded onto VFO A. This supplements the existing malformed-JSON/root-payload rejection tests.
- Test commits: `429447e1d4ddd9015ea7ed13bb0a21a642da19cb`, `45a5c0d3ac5bbb948f69df57c070e0300de97530`, `49c28d81d2fe88f8a3e64905089a0cd539f5d229`.
- CI must complete against the latest test commit before these tests are considered passed.

- Additional assertion: loading the APRS memory onto VFO B remains valid and does not disable APRS mode.


### Final SSTV wording polish — 2026-12-22
- Clarified that both sending and received-image monitoring reuse HTCommander's native Comms SSTV tools. The receive button now identifies the Comms destination rather than implying a separate gallery page.
- Latest source commit for this batch: `7ae74cb36ee52a567f7026974aba936e162da047`. The Flutter and Android workflows should be checked against this code commit; the subsequent documentation-only commit does not change source.


### SSTV naming cleanup — 2026-12-22
- Removed the last remaining "Explore / SSTV" label from the Plus layout-feedback category; all user-facing page and customization labels now call this section SSTV.
- Latest source commit for this development batch: `fc3d42137f6a2284f2a296d04048f1efb3b10721`. CI should be associated with this source SHA; the following tracker-only commit does not alter code.


### APRS composer bridge correction — 2026-12-22
- Final interaction audit found the Plus APRS compose modal was checking for `window.veroOpenAprsDraft`, but the native bridge had not defined it. The modal therefore always stopped with an unavailable message instead of opening Messenger.
- Added the missing WebView callback. It forwards the recipient, message draft, and selected delivery policy through the existing validated `messageContact` bridge action, which opens the APRS tab and pre-fills the native Messenger. This makes both ordinary APRS message composition and the gateway-message shortcut functional without simulating transmission.
- Commit: `a39a9356da6868a30ff26186397b020736da6785`. CI should be checked against this source commit.


### Global bridge dispatch correction — 2026-12-22
- A static audit of every HTML `onclick` handler found that the native bridge's `send` function was scoped inside a JavaScript IIFE while many inline handlers called `send(...)` from the page's global scope. That made those inline controls unable to resolve the function. The bridge now exposes the same validated sender as `window.send`, preserving the existing message validation and native action dispatch.
- Also completed an audit of every `send('action')` string in the Plus HTML against the Flutter bridge handler; all 35 action names have corresponding native handling.
- Commit: `8d588b156990be881762a3791ef277ff2f6847c7`. This is the latest source commit and needs CI/device validation.


### Preset save safety guard — 2026-12-22
- Hardened the native Save-to-radio path: if the radio's channel-memory list has not loaded yet, Plus now refuses the save and tells the operator to wait. It no longer treats a missing/uninitialized memory list as an empty radio and risks selecting slot 0 prematurely. A real empty list remains valid and can use the first free slot.
- Commit: `9ac7f9f8725d2b9068c74f156761699954023a13`. This is the latest source change and needs CI/device verification.


### Winlink launcher correction — 2026-12-22
- A deeper audit of `main.dart` and `mail_tab.dart` established that `Mail` is a real main-navigation tab and the Mail experience contains the native Winlink client. Earlier notes saying Mail was not a supported tab / that a dedicated Winlink flow was unavailable were incorrect and are superseded by this change.
- Replaced the disabled Winlink placeholder with a working `Open Winlink Mail` action routed through the existing `openTab` bridge and exact `Mail` tab label. This reuses the established Winlink mailbox/transfer implementation rather than building another client.
- Commit: `8694db298222ca498f889e440b2877317fd7659e`. CI should be checked against this latest source commit.


### Guided APRS email gateway composer — 2026-12-22
- Replaced the generic APRS gateway shortcut with a guided email composer: recipient email address + short body. It validates the address and enforces the combined 67-character APRS message limit, then pre-fills the existing Messenger to `EMAIL-2` with the address as the first word. The operator still reviews and explicitly sends the numbered APRS message in Messenger.
- The composer explains that this is an interactive APRS-IS gateway service, not direct SMTP or an automatic email client. Service availability and third-party traffic rules apply. Official protocol/service reference: https://www.aprs-is.net/email.aspx
- Commits: `350b35b4e94d27964033685833fb1f15bcadb606`, `5e745870c8e560c739dd1b39353666d48e56199d`, `69d673152cc3a2ec83b071f0a70df7445045da09`.
- Latest source commit for this batch is `69d673152cc3a2ec83b071f0a70df7445045da09`; verify CI against this exact SHA.


### Consolidated verification checkpoint — 2026-12-22 11:17 CST
- Current feature branch includes all changes through source commit `69d673152cc3a2ec83b071f0a70df7445045da09`; the latest branch HEAD at the time of this note is a documentation-only follow-up.
- Latest source changes in this batch: guided EMAIL-2 APRS email composer, native Winlink Mail launcher, global WebView bridge sender exposure, APRS compose handoff callback, SSTV naming/Comms handoff corrections, and radio-memory save guard.
- Static review verified the HTML bridge action names against Flutter handlers and reviewed the email composer handoff against the existing APRS Messenger parser. This is source inspection, not a substitute for device testing.
- Flutter CI run [51119644361](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51119644361) completed successfully against source SHA `69d673152cc3a2ec83b071f0a70df7445045da09`.
- Android debug APK run [51119644446](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51119644446) also completed successfully against that exact source SHA. The workflow uploaded artifact [htcommander-plus-android-debug](https://github.com/STEMwithMrDuda/HTCommander.plus/actions/runs/51119644446), artifact ID `17571914928`, SHA-256 `c686659ff98fe48d78ef1df3ead85870b7e6b894add8194c6361e0cf01853b4a`. GitHub reports the artifact expires 2026-12-29 17:20 UTC.
- CI confirms the Flutter workflow and Android debug build/upload steps passed for this source commit. It does not replace installation and live-radio testing on a physical device.


### Follow-up mobile layout correction — 2026-12-22

- User review found that the bottom Settings destination duplicated the header gear, the PTT circle was pushed to the far right by the horizontally scrolling navigation layout, and the top/bottom chrome still consumed too much of the phone viewport.
- Removed Settings from the bottom navigation while preserving the header gear and the Settings page's desktop navigation route.
- Reworked the touch navigation layout so the persistent PTT button is absolutely centered in the bar rather than participating in the scrollable flex row. Kept the other destinations distributed to either side.
- Reduced header height, top VFO strip spacing, bottom bar height, main content top/bottom margins, and horizontal page gutters. Reduced reserved scroll clearance to match the smaller footer while retaining the Android safe-area inset.
- Source commit: `23db75496a4ec0af176dcfe163a83fe6eb49084c`.
- Pending: Flutter CI, Android debug APK CI, and physical Android portrait review. Verify the PTT circle is visually centered and remains fully operable; check that all bottom destinations remain reachable on narrow screens, including when FM Radio is available.
