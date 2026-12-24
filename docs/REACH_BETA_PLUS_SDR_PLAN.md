# Reach.beta+ — Guided SDR Expansion

**Status:** On hold. Do not begin implementation until Reach.beta has completed testing and its release.
**Purpose:** Preserve the agreed product direction and feature ideas for future reference.
**Relationship to Reach.beta:** Reach.beta+ is a planned expansion of the existing unified Reach.beta application, not a replacement application or a redesign of its existing radio, APRS, map, or communications features.

## Product vision

Make RTL-SDR and other supported SDR capabilities approachable to ordinary users on a phone, tablet, or computer. A user connects a compatible receiver, opens Reach.beta, chooses an activity such as Weather Fax or Plane Finder, and the application configures the receiver and presents useful results.

The experience should be activity-first, not receiver-first. Users should not need to understand SDR terminology, waterfalls, demodulation, bandwidth, decoder settings, or frequency planning to get started.

Do not reproduce the complicated OpenWebRX+ waterfall/interface as a prerequisite. Reuse suitable OpenWebRX+ capabilities and established specialist decoder software behind a simple guided Reach.beta experience.

## Core interaction

Each activity should follow a consistent guided flow:

1. Choose what the user wants to do.
2. Present usable stations, frequencies, schedules, targets, or nearby sources, as appropriate.
3. Explain prerequisites in plain language: receiver coverage, decoder support, antenna suggestions, expected range, time-of-day considerations, and other relevant limitations.
4. Let the user choose an option and tap Start.
5. Automatically configure the receiver and launch the required decoder or tracking function.
6. Present the result in the form that makes sense: audio, decoded text, weather images, aircraft/ship maps, station lists, or history.

Advanced controls may be available, but they must not be required for ordinary use. Preserve a path to manual tuning and advanced controls for experienced operators without making them the default.

## Hardware capability filtering — required design rule

Only show activities that the connected receiver and installed software can actually support.

When hardware connects, determine its real capabilities, including as applicable:

- Frequency coverage and usable tuning range.
- Supported bandwidth and sample-rate limits.
- Required modulation/demodulation modes.
- Decoder availability and compatibility.
- Required channel bandwidth, signal type, and other activity-specific prerequisites.
- Any additional hardware, antenna, or platform requirements.

Build the visible activity list dynamically from those capabilities. Do not infer that a device supports an activity merely because it can tune somewhere near the required frequency. Frequency coverage alone is not sufficient if the necessary demodulator, decoder, bandwidth, or data path is missing.

If no SDR is connected, normal mode should not present runnable SDR activities as if hardware were available.

### Development/design override

Provide a clearly labeled setting, tentatively **Show all SDR activities**.

- **Off (normal behavior):** Show only activities supported by the connected receiver and available decoder stack.
- **On (design/demo mode):** Reveal every planned activity so the complete interface can be designed and explored even without the corresponding hardware.

When the override reveals an unsupported activity, mark it clearly as **Preview**, **Hardware required**, or **Decoder unavailable**. The override must never imply that unsupported hardware can actually receive or decode that activity. Where no receiver is connected, the user may explore the screens in demonstration/preview mode.

The override is primarily a development and design aid. Its eventual production exposure and access controls can be decided during implementation.

## Guided activities and OpenWebRX+ capability inventory

The following is the brainstormed capability inventory derived from OpenWebRX+ research. It is a reference list, not a commitment to implement every item. Availability varies by receiver, frequency coverage, decoder installation, operating system, antenna, and local conditions.

### 1. General radio reception

1. AM radio reception.
2. FM radio reception.
3. Shortwave listening.
4. Amateur-radio voice reception.
5. Citizens Band reception.
6. Single Sideband reception (USB/LSB).
7. Morse/CW reception and decoding.
8. CW signal identification.
9. DRM reception.
10. HD Radio reception.
11. DAB reception.

### 2. Amateur-radio digital communications

12. APRS reception.
13. APRS station tracking.
14. APRS weather reports.
15. RTTY decoding.
16. RTTY skimmer.
17. SSTV reception.
18. CW/Morse decoding.
19. FT8 reception.
20. FT4 reception.
21. WSPR reception.
22. JT65.
23. JT9.
24. FST4/FST4W.
25. Q65.
26. MSK144.
27. JS8.
28. Packet-radio reception.

### 3. Weather and environmental

29. Weather Fax reception.
30. Weather Fax image processing.
31. Automatic Weather Fax collection.
32. Weather Fax image gallery.
33. Weather RTTY reception.
34. Wireless weather-station monitoring.

### 4. Aircraft and aviation

35. ADS-B aircraft tracking.
36. Aircraft identification (flight ID, tail/registration, ICAO).
37. Aircraft altitude.
38. Aircraft speed and direction.
39. Aircraft map.
40. ACARS reception.
41. VDL2 reception.
42. HFDL reception.
43. Aircraft message history.
44. Aircraft external information links.
45. Background aircraft tracking.

### 5. Marine and maritime

46. AIS ship tracking.
47. Ship identification/name/MMSI.
48. Ship map positions.
49. Ship information.
50. NAVTEX reception.
51. Maritime safety information / SITOR-B.
52. DSC decoding.
53. Maritime Weather Fax.

### 6. Other digital radio signals

54. POCSAG pager decoding.
55. FLEX pager decoding.
56. ISM wireless device/sensor decoding.
57. DTMF decoding.
58. SELCALL decoding.
59. FLEX/POCSAG message collection.
60. RDS FM station data.
61. SITOR-B text decoding.

### 7. Background monitoring and collection

62. Background decoding.
63. Multiple-frequency monitoring.
64. Automatic image collection (SSTV/Fax).
65. Automatic aircraft collection.
66. Automatic ship collection.
67. Automatic APRS collection.
68. Scheduled decoding.
69. Received-data history.
70. Automatic decoded-data reporting/integrations.

### Meshtastic message receiving

Add a guided **Meshtastic** activity for receiving and presenting messages from compatible Meshtastic devices/networks.

- Receive Meshtastic text messages and display them in a readable conversation/inbox view, including sender identity when available, message time, channel/network context, and delivery/receipt metadata when the protocol exposes it.
- Present received messages as messages, not raw packet dumps. Keep packet details and radio/network diagnostics available in an advanced details view.
- Show nearby node information and message metadata only when actually supplied by the connected Meshtastic device or integration.
- Treat Meshtastic as a separate radio/network integration from RTL-SDR reception: it may use a connected Meshtastic device over Bluetooth, USB/serial, or a supported network interface, and does not require an SDR receiver.
- Detect connection and device capabilities before showing live receiving functionality. A preview/design mode may expose the screens without implying a live Meshtastic connection.
- Reuse Reach.beta's existing messaging, map, and notification presentation where appropriate; do not create a duplicate messaging subsystem.
- Receiving is the requested initial scope. Sending, remote administration, channel configuration, and device management are not implied and should not be added without a separate decision.
- Validate the supported Meshtastic client/API integration, device transports, permissions, and platform behavior before claiming compatibility.

### 8. Maps and location

71. Aircraft map layers.
72. Ship map layers.
73. APRS station map layers.
74. Digital amateur reception locations (FT8/FT4/WSPR).
75. Distance calculations.
76. Maidenhead grid locator display.
77. Repeater locations.
78. Shortwave broadcast stations/schedules.
79. Public SDR receiver locations.
80. APRS path information.
81. Weather information associated with stations.

### 9. Additional receiver capabilities

82. Frequency bookmarks.
83. Band plans.
84. Automatic frequency scanning.
85. Audio recording.
86. Noise reduction.
87. Squelch.
88. Multiple SDR receivers.
89. Multiple receiver profiles.
90. Remote receiver access.
91. Built-in receiver chat.
92. Public receiver discovery.

## Example guided experiences

### Weather Fax

- Offer a list of useful stations/frequencies relevant to the user's region and current schedule.
- For each option, show station identity/location, frequency, schedule or availability information, and practical reception tips.
- Explain suitable HF antenna options and realistic reception considerations.
- On selection, automatically tune and configure the required mode/decoder.
- Display the decoded weather chart and make received images accessible in a gallery/history.

### Plane Finder

- Check whether the connected receiver covers the required aircraft broadcast frequency and has the necessary ADS-B decoding path.
- Automatically configure the receiver and decoder.
- Display aircraft on a map with available identity, altitude, speed, and direction data.
- Explain antenna placement/type recommendations in plain language.

### AM / voice listening

Do not make "AM" a single technical-mode button. Present understandable destinations such as:
- AM broadcast radio.
- Aviation communications.
- Shortwave broadcast listening.
- Amateur-radio voice.
- Citizens Band.

Each destination supplies suitable frequencies or station choices and configures the appropriate mode and bandwidth. Only offer choices supported by the connected receiver and software.

### Other examples

- Morse Code: find suitable frequencies, tune, decode, and show readable text.
- Shortwave Explorer: browse stations, schedules, languages, and frequencies, then listen with automatic configuration.
- APRS: receive and map stations and weather reports, while reusing Reach.beta's existing APRS and map capabilities wherever practical rather than duplicating them.
- AIS: configure a supported VHF receiver/decoder and show nearby vessel information on a map.
- SSTV: tune to an appropriate frequency, decode images, and collect them in a gallery.

## Antenna guidance

Show simple activity-specific antenna recommendations, with no implication that an antenna guarantees reception. Examples:

| Activity | Typical antenna guidance |
|---|---|
| ADS-B aircraft | Antenna designed for 1090 MHz |
| Weather Fax / HF reception | Suitable HF wire antenna |
| AM broadcast | Appropriate AM loop or long-wire antenna |
| Aviation voice | VHF air-band antenna |
| Shortwave | HF wire antenna |
| AIS ships | Marine VHF antenna |
| APRS | Antenna appropriate for the relevant VHF APRS band |
| FM broadcast | VHF/FM antenna |

Also explain that antenna placement, feed line, local interference, terrain, propagation, and receiver quality affect results. Recommendations should account for the user's receiver and activity rather than be generic guarantees.

## Platform and architecture considerations

The interface should work across phones, tablets, and computers, but receiver connectivity is platform-dependent.

Keep the design conceptually separated into:

- **Reach.beta UI:** guided activities, station/frequency choices, explanations, maps, result views, and settings.
- **Receiver connection/engine:** hardware discovery, supported-device capabilities, tuning, streaming, and receiver lifecycle.
- **Decoder integrations:** existing specialist tools for ADS-B, Weather Fax, SSTV, digital modes, Morse, and other supported activities.

Reuse proven SDR and decoder software instead of reimplementing their signal-processing engines in Flutter. Preserve the existing Reach.beta application and its radio/APRS/map functionality.

A local receiver service may be suitable on desktop platforms. Android needs a supported USB-OTG/native connection approach or a compatible receiver service. iOS USB restrictions mean direct RTL-SDR support must not be promised without a separately validated connection method. Network-connected SDR receivers may provide another cross-platform route.

Before redistributing or bundling any upstream software, review its current license and obligations. In particular, assess OpenWebRX+ and each decoder independently; do not assume their licenses or distribution requirements are interchangeable.

## Scope and implementation guardrails

- This work is on hold until Reach.beta has completed testing and release.
- Do not start an SDR implementation, add dependencies, or change the repository's application code as part of this planning document.
- Do not build a second SDR application or replace the existing Reach.beta interface.
- Do not reproduce the OpenWebRX+ waterfall merely for feature parity.
- Do not implement all 92 inventory items automatically; select a small number of complete, high-value guided activities for an initial release.
- Inspect existing Reach.beta functionality before adding anything. Reuse its maps, APRS, radio controls, and data presentation where appropriate.
- Hardware filtering and the design/demo override are foundational requirements, not optional polish.
- Distinguish actual hardware support from preview-only screens and from features that require additional decoders.
- Validate platform compatibility, licensing, and real hardware behavior before claiming support.

## Current decision

**Reach.beta+ is the name for this future guided SDR expansion. It begins only after Reach.beta is tested and released. No implementation is authorized or underway.**
