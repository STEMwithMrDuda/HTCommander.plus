# HTCommander+ artifact build

This branch produces private test artifacts only.

Application source baseline: `e288901dee53f52dd4933940a4aae624c9e65f5b`.

The Android APK, Web bundle, and Windows MSI are built from this baseline. The Web workflow uploads an Actions artifact and does not deploy to the public HTCommanderWeb repository.

The Radio tab changes from PRs #53 and #54 are intentionally excluded.

Windows installer signing is conditional on the repository having all Azure Trusted Signing secrets. If they are absent, the test MSI is built unsigned and uploaded normally.

The Windows signing condition uses job environment values populated from repository secrets; the test MSI can proceed unsigned when signing is not configured.
