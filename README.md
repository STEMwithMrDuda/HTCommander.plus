> [!NOTE]
> Official upstream project website: [HTCommander documentation](https://ylianst.github.io/HTCommanderSite/).

# Reach

**Reach** is the product name for this evolution of [HTCommander.plus](https://github.com/STEMwithMrDuda/HTCommander.plus), a fork of [Handi-Talky Commander (HTCommander)](https://github.com/Ylianst/HTCommander). It preserves the upstream application and adds an optional, VERO-inspired **Plus** interface alongside the original **Classic** interface. The repository name and Android application ID remain unchanged to preserve development continuity and existing install identity.

HTCommander is a multiplatform Amateur Radio tool for supported radios and services including EchoLink and AllStarLink. The upstream application supports a range of radios and platforms; actual radio, Bluetooth, audio, and feature availability depends on the device and platform.

An amateur-radio license is required to transmit where required by local regulations. In the United States, see the [ARRL licensing information](https://www.arrl.org/getting-licensed).

![HTCommander application](https://github.com/Ylianst/HTCommanderEx/blob/main/docs/images/htcommander.png?raw=true)

## Reach feature inventory

The [Plus Feature Inventory](docs/PLUS-FEATURE-INVENTORY.md) is the canonical, continuously maintained record of Plus product requirements, implementation status, validation caveats, and deferred or rejected ideas. It is more detailed and current than this overview.

## Plus and Classic interfaces

HTCommander.plus contains two interfaces in the same application:

- **Plus** is the VERO-inspired interface. It opens on a customizable Home dashboard, with a separate Radio screen for A/B operation, direct tuning, and radio controls.
- **Classic** is the original HTCommander interface and remains available for existing workflows and features that have not yet been integrated into Plus.

Plus reuses HTCommander's existing radio services, models, protocol handling, and feature implementations wherever possible. It is not a separate radio driver or a replacement backend. When a workflow is not yet available in Plus, use the corresponding Classic feature where supported; Plus should not pretend an unimplemented action succeeded.

### Current Plus implementation

The current Plus work focuses on the VERO-inspired Home and Radio experience:

- Home dashboard with APRS-related activity areas, map access, contacts, recent messages, and a weather-station snapshot populated from decoded weather packets. Forecast requests are a separate WXBOT action; sample values are not presented as live observations.
- Stacked A/B radio display, persistent compact A/B frequency strip, channel selection, direct keypad tuning, and saved-channel loading.
- APRS-on-B controls and frequency editing through the existing channel-write and acknowledgement/readback workflow.
- RepeaterBook search by reusing HTCommander's existing RepeaterBook client and dialog.
- Customizable Plus pages and widgets, with local layout persistence and reset/restore controls.
- Existing Classic handoffs for workflows that have not been fully brought into Plus.

**Implementation status is not the same as hardware verification.** Some Plus radio paths are implemented and covered by automated source-level tests but still require testing with the actual radio and firmware. In particular, general-purpose VFO B free-tuning uses an inferred paired hidden slot (253) and is not yet physically validated. APRS-on-B dual-watch and voice/packet arbitration also require target-radio validation. See the feature inventory for precise status and limitations.

### Platform scope

The current Plus interface is intended for **Android, iOS, and macOS**. This does not mean every Plus feature has been runtime-validated on every platform. The broader upstream HTCommander application supports additional platforms; that upstream support should not be interpreted as a promise that the Plus interface is available or validated there.

## Radio compatibility

The upstream HTCommander project documents support for the following radios and radio families. This is the upstream compatibility list, **not a claim that every model has been tested with HTCommander.plus or that every Plus control is supported by every model**.

- BTech UV-Pro, UV-50Pro
- Radioddity GA-5WB, DB50-B Mini
- Vero VR-N75, VR-N76, VR-N7500, VR-N7600
- Radtel RT-660
- Benshi AP-2 (experimental upstream support)
- Zastone D9000-APP (experimental upstream support)
- Hongkaide HK-7000APP (upstream support not verified)

EchoLink and AllStarLink are also part of the upstream application's supported services. Check the [upstream project](https://github.com/Ylianst/HTCommander) and its documentation for the latest compatibility information. Plus-specific controls are further limited by the connected radio's reported capabilities.

## Installation

**Reach test builds are produced by GitHub Actions; they are not yet a public release.** Download links will be added when this fork has its own tested release artifacts. Do not use upstream HTCommander downloads as if they were HTCommander.plus builds.

For now, you can obtain the source code from this repository and build it using the development instructions. The upstream project's [HTCommander releases](https://github.com/Ylianst/HTCommander/releases) and [web version](https://ylianst.github.io/HTCommanderWeb/) are separate products and do not include or guarantee the Plus interface.

## Upstream HTCommander features

The features below describe capabilities documented by the **upstream HTCommander project**. They are useful context for what remains available through Classic, but they are not a checklist of features already integrated into Plus. Availability can vary by radio model and platform. For current details, consult the [upstream feature documentation](https://ylianst.github.io/HTCommanderSite/).

### Radio and messaging features

- [Channel programming](https://ylianst.github.io/HTCommanderSite/features/channels.html): configure, import, export, and organize radio channels.
- [APRS](https://ylianst.github.io/HTCommanderSite/features/aprs.html): APRS messaging, routing, SMS gateways, weather requests, authenticated messages, and message details.
- [BSS](https://ylianst.github.io/HTCommanderSite/features/bss.html): support for the proprietary short-message binary protocol used by some Baofeng/BTech radios.
- [APRS map](https://ylianst.github.io/HTCommanderSite/features/map.html): view APRS stations on an OpenStreetMap-based map.
- [Winlink](https://ylianst.github.io/HTCommanderSite/features/winlink.html): send and receive messages and attachments over the Winlink network.
- [Address book](https://ylianst.github.io/HTCommanderSite/features/address-book.html): manage APRS, Winlink, and Terminal contacts.
- [Terminal](https://ylianst.github.io/HTCommanderSite/features/terminal.html): packet-mode communication with stations and BBS systems.
- [BBS](https://ylianst.github.io/HTCommanderSite/features/bbs.html): a basic built-in bulletin-board system and Winlink gateway.
- [Packet capture](https://ylianst.github.io/HTCommanderSite/features/capture.html): capture and decode packets.
- [GPS](https://ylianst.github.io/HTCommanderSite/features/gps.html): access radio GPS data on firmware that supports it.
- [Torrent file exchange](https://ylianst.github.io/HTCommanderSite/features/torrent.html): many-to-many file transfer.

### Audio and image features

The upstream documentation lists these features for Windows, Linux, macOS, and Android; availability depends on platform and device support.

- [Bluetooth audio](https://ylianst.github.io/HTCommanderSite/features/bluetooth-audio.html): use supported audio connections for radio listening and transmission.
- [SSTV](https://ylianst.github.io/HTCommanderSite/features/sstv.html): send and receive slow-scan television images.
- [Speech-to-text and text-to-speech](https://ylianst.github.io/HTCommanderSite/features/voice.html): speech conversion features.

### Desktop-only upstream feature

- [AGWPE protocol](https://ylianst.github.io/HTCommanderSite/features/agwpe.html): route other applications' traffic over the radio using the AGWPE protocol on Windows, Linux, and macOS.

## Upstream development resources

The [HTCommander Technology Blog](https://github.com/Ylianst/HTCommander/blob/main/docs/blogs/README.md) contains upstream field notes and technical articles about protocols, radio behavior, and DSP. It is maintained by the upstream project and is not a Plus-specific development log.

## Demonstration video

The video below demonstrates an older, Windows-only version of upstream HTCommander. It does **not** demonstrate the current Plus interface.

[![HTCommander - Introduction](https://img.youtube.com/vi/JJ6E7fRQD7o/mqdefault.jpg)](https://www.youtube.com/watch?v=JJ6E7fRQD7o)

## HTCommander.plus attribution and licensing

The original Plus interface design and independently authored Plus-specific materials are covered by [PLUS-LICENSE](PLUS-LICENSE). Redistributions and derivative works containing those covered materials must retain the license and credit **Nick Duda, N9ASE**, as described there.

The upstream HTCommander code remains under its existing Apache License 2.0. See [NOTICE](NOTICE) for the project attribution summary.
