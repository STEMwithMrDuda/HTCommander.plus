# Meshtastic Integration — Plus Product Requirements

**Status:** Deferred / back burner; not in the near-term Plus delivery scope. Reconsider only if suitable official code can be reused under compatible licensing.
**Scope:** HTCommander.plus only.
**Last updated:** 2026-12-21

## Product intent

HTCommander.plus may include a dedicated, optional **Meshtastic** section only if we can reuse an appropriate official Meshtastic implementation under licensing terms compatible with the project's distribution goals. This is a real Meshtastic integration, not a relabeling of HTCommander's existing MeshCore support. Meshtastic must remain separate from APRS and MeshCore at the protocol, data, and UI levels. If suitable reuse is not legally possible, the Meshtastic feature is dropped from Plus rather than replaced with a from-scratch clone.

The section is intended to bring the useful everyday messaging experience of the official Meshtastic app into Plus, with the **Conversations** experience as its central feature.

## Navigation and user experience

- Add a dedicated Meshtastic section to Plus navigation when enabled.
- Provide a **Conversations** page that brings together the user's conversations rather than making them hunt through separate message screens.
- The conversation list includes direct-message conversations with contacts/nodes and conversations for configured Meshtastic channels.
- Selecting a contact or channel opens its conversation history.
- Users can read messages and send/reply from the selected conversation.
- Present node identity and connection state clearly, including a persistent Meshtastic connection indicator in the Plus header alongside the independent radio connection indicator.
- Keep the experience familiar to users of the official Meshtastic app; do not invent a separate messaging model that fragments the conversation history.

## Settings and configuration boundaries

- Meshtastic is an optional section controlled by a toggle in Plus Settings.
- Turning the section off hides it from Plus navigation; it must not delete message history or stored conversation data.
- Read and use the node's existing configuration, including configured channels, rather than requiring users to recreate their channel setup in Plus.
- Keep device/node configuration in the official Meshtastic app. Do not duplicate the official app's full configuration screens in HTCommander.plus.
- The Plus integration focuses on viewing conversations and messaging, not replacing the official Meshtastic configuration experience.

## Technical direction and constraints

- **Reuse-first engineering rule:** Treat official Meshtastic code as the preferred starting point. Before writing a new implementation, inspect the official Meshtastic repositories and maintained libraries for an existing component that solves the requirement. Prefer reusing a compatible library or adapting existing code over independently recreating protocol handling, protobuf models, BLE framing, handshake logic, packet decoding, acknowledgements, retries, NodeDB handling, or other established behavior.
- Initial transport target: Android Bluetooth Low Energy (BLE).
- The Meshtastic Client API is a protobuf PhoneAPI over BLE. The initial BLE handshake requests the node configuration/NodeDB, then consumes subsequent packet notifications; channel definitions and node identities come from the connected node. See the [official Client API documentation](https://meshtastic.org/docs/development/device/client-api/).
- **License and compatibility gate / stop condition:** Audit each candidate component's actual license, dependencies, maintenance state, API stability, platform support, and compatibility with HTCommander's Apache-2.0 upstream and Plus distribution goals before adopting it. The current `meshtastic/meshtastic-sdk` is GPL-3.0-or-later and pre-1.0; do not copy or link it into Plus unless a documented license review confirms that doing so is compatible. The official Android app is also GPL-3.0; do not copy its UI or app-specific implementation blindly. Look for an appropriate official, license-compatible reuse path. **If no suitable official implementation can be reused legally, stop and remove/defer Meshtastic from Plus. Do not write an independent replacement PhoneAPI/BLE stack or clone the official app as a workaround.** Only small integration adapters and Plus-specific UI/bridge code are in scope once the reuse path is approved.
- Any third-party Flutter package must undergo a source, maintenance, dependency, platform, and license audit before adoption. Do not reject a useful upstream component merely because it is unfamiliar; investigate it and explain the concrete tradeoff before deciding not to reuse it.
- A preliminary package search found a `meshtastic_flutter` package whose published release is old (0.0.3, published roughly 15 months before this review). Its feature claims are not sufficient evidence of protocol completeness or suitability; do not add it without auditing its source and license.
- HTCommander already has a mature MeshCore manager and conversation UI. Reuse only general app architecture and UI interaction patterns (state publication, persistent conversation list, unread indicators, history, and composer). Do not reuse MeshCore protocol classes, persisted message stores, connection state, or label MeshCore as Meshtastic.
- Keep the Meshtastic manager, PhoneAPI transport, node/config snapshot, message persistence, and UI state under a distinct Meshtastic namespace and feature setting.
- The persistent Plus header should show two independent connection states: **Radio** and **Meshtastic**. The Meshtastic indicator is driven only by the Meshtastic manager's real connection state. It must never infer Meshtastic connectivity from the radio or MeshCore manager.
- The WebView bridge should receive a small Meshtastic status snapshot/event from native code. When the feature is disabled, the status should read disabled/hidden rather than disconnected; when enabled but no node is connected, show disconnected. Preserve the radio indicator and its connect/manage action independently.

## Preliminary implementation research (2026-12-21)

- The current Plus branch already has a dedicated MeshCore manager, feature toggle, tab, and a conversation list/detail UI. This is a useful architectural and UX reference, but it is not a Meshtastic implementation.
- The current `src/pubspec.yaml` already includes Flutter BLE and permission dependencies through other app functionality; dependency reuse still needs a platform/permission compatibility review before implementing a second BLE client.
- The current Meshtastic official PhoneAPI documentation specifies a protobuf `ToRadio` / `FromRadio` exchange over BLE, with a node configuration/NodeDB download followed by ongoing packet notifications. The initial work should isolate transport from message/conversation presentation.
- The current official `meshtastic/meshtastic-sdk` repository reports GPL-3.0-or-later and is pre-1.0. It is a serious reuse candidate to evaluate, not an automatic adoption: assess its license compatibility, API stability, and integration boundary before deciding. The third-party `meshtastic_flutter` package remains unvetted; no dependency has been selected or added.

- Keep Meshtastic protocol handling isolated from MeshCore and APRS, but prefer an existing official, license-compatible Meshtastic library/adapter over a new implementation. Reuse the existing app architecture and platform boundaries where practical.
- Initial transport target: Android Bluetooth Low Energy (BLE).
- Determine the exact supported platforms and transport coverage from verified implementation capability; do not imply cross-platform support before it exists.
- Connection status must come from the actual Meshtastic node connection state, not from radio Bluetooth state or MeshCore state.
- Preserve existing HTCommander radio behavior and APRS functionality. Meshtastic messages are not APRS messages and must not enter APRS history, routing, or transmission paths.

## Acceptance criteria

1. A user can enable or disable the Meshtastic section in Plus Settings.
2. When enabled and a Meshtastic node is connected, Plus reports the node connection state independently from radio connection state.
3. The Conversations page lists available direct-message and configured-channel conversations.
4. Selecting a conversation displays its message history.
5. The user can compose and send/reply in the selected direct-message or channel conversation, subject to verified node/API capabilities.
6. Disabling the section hides its navigation entry without erasing conversation history.
7. Existing node channel configuration is read from the node; Plus does not require duplicating setup already performed in the official Meshtastic app.
8. MeshCore and APRS remain distinct integrations.

## Implementation status

This document preserves the requirements only in case the feature is reconsidered. Meshtastic is deferred and must not consume near-term implementation time. The current codebase has MeshCore integration but does not contain a verified Meshtastic implementation. Do not display MeshCore as Meshtastic or claim Meshtastic connectivity is implemented.


## Upstream update policy — only if the feature is reactivated

- Only after a suitable official implementation passes the license review and the feature is explicitly reactivated, track the official Meshtastic PhoneAPI documentation, protobuf/schema releases, SDK, and Android app releases for relevant compatibility changes.
- The desired automation is **monitor-and-review**, not unattended code replacement: scheduled or CI checks may detect upstream releases/schema changes and report the impact or open a review/update branch or pull request where supported.
- Do not silently auto-merge upstream changes, automatically upgrade production dependencies, or assume that updating the official Meshtastic app installed on a phone automatically updates HTCommander.plus. Plus ships its own integration and must be updated, tested, and released independently.
- For each meaningful upstream change, determine whether Plus can consume an updated compatible library/artifact or needs a small adapter change. Run protocol/unit tests and the available CI checks before accepting the update.
- **Status:** Deferred along with the feature. Do not implement or configure monitoring automation while Meshtastic remains on the back burner. No automated Meshtastic update monitor is currently claimed.
- **Product decision (2026-12-21):** Meshtastic is conditional on legal reuse of a suitable official implementation. If licensing prevents that, drop Meshtastic from Plus; do not substitute a homegrown protocol implementation.
