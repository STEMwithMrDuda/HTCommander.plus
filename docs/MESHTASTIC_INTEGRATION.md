# Meshtastic Integration — Plus Product Requirements

**Status:** Planned / agreed; not yet implemented.
**Scope:** HTCommander.plus only.
**Last updated:** 2026-12-21

## Product intent

HTCommander.plus will include a dedicated, optional **Meshtastic** section. This is a real Meshtastic integration, not a relabeling of HTCommander's existing MeshCore support. Meshtastic must remain separate from APRS and MeshCore at the protocol, data, and UI levels.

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

- Use a separately implemented, license-compatible Meshtastic integration/PhoneAPI adapter; do not copy incompatible code or conflate it with MeshCore.
- Initial transport target: Android Bluetooth Low Energy (BLE).
- The Meshtastic Client API is a protobuf PhoneAPI over BLE. The initial BLE handshake requests the node configuration/NodeDB, then consumes subsequent packet notifications; channel definitions and node identities come from the connected node. Implement this from protocol definitions and independently authored code, with tests for handshake, packet decoding, channel/direct-message classification, and reconnect behavior. See the [official Client API documentation](https://meshtastic.org/docs/development/device/client-api/).
- **License guardrail:** Do not link or copy code from the official Meshtastic Android app, firmware, or the current `meshtastic/meshtastic-sdk` repository into this project; those repositories are GPL-3.0. Protocol interoperability may be implemented independently from the published protocol definitions. Any third-party Flutter package must undergo a source, maintenance, dependency, and license audit before adoption.
- A preliminary package search found a `meshtastic_flutter` package whose published release is old (0.0.3, published roughly 15 months before this review). Its feature claims are not sufficient evidence of protocol completeness or suitability; do not add it without auditing its source and license.
- HTCommander already has a mature MeshCore manager and conversation UI. Reuse only general app architecture and UI interaction patterns (state publication, persistent conversation list, unread indicators, history, and composer). Do not reuse MeshCore protocol classes, persisted message stores, connection state, or label MeshCore as Meshtastic.
- Keep the Meshtastic manager, PhoneAPI transport, node/config snapshot, message persistence, and UI state under a distinct Meshtastic namespace and feature setting.
- The persistent Plus header should show two independent connection states: **Radio** and **Meshtastic**. The Meshtastic indicator is driven only by the Meshtastic manager's real connection state. It must never infer Meshtastic connectivity from the radio or MeshCore manager.
- The WebView bridge should receive a small Meshtastic status snapshot/event from native code. When the feature is disabled, the status should read disabled/hidden rather than disconnected; when enabled but no node is connected, show disconnected. Preserve the radio indicator and its connect/manage action independently.

## Preliminary implementation research (2026-12-21)

- The current Plus branch already has a dedicated MeshCore manager, feature toggle, tab, and a conversation list/detail UI. This is a useful architectural and UX reference, but it is not a Meshtastic implementation.
- The current `src/pubspec.yaml` already includes Flutter BLE and permission dependencies through other app functionality; dependency reuse still needs a platform/permission compatibility review before implementing a second BLE client.
- The current Meshtastic official PhoneAPI documentation specifies a protobuf `ToRadio` / `FromRadio` exchange over BLE, with a node configuration/NodeDB download followed by ongoing packet notifications. The initial work should isolate transport from message/conversation presentation.
- The current official `meshtastic/meshtastic-sdk` repository reports GPL-3.0. The third-party `meshtastic_flutter` package is an unvetted candidate only; no dependency has been selected or added.

- Use a separately implemented, license-compatible Meshtastic integration/PhoneAPI adapter; do not copy incompatible code or conflate it with MeshCore.
- Initial transport target: Android Bluetooth Low Energy (BLE).
- Reuse the existing app architecture and platform boundaries where practical, while keeping Meshtastic protocol handling isolated.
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

This document records the agreed product direction. The current codebase has MeshCore integration but does not yet contain a verified Meshtastic implementation. Do not display MeshCore as Meshtastic or claim that Meshtastic connectivity is implemented until a real Meshtastic transport and connection-state path are present.
