# Public build status

## 0.3.1 (6)

Implemented: Cantonese voice picker, saved device-local choice, explicit compatible locale recognition, direct-language lookup fallback, separate voice caches and shareable voice diagnostics. No Mandarin or personal-voice fallback. Existing lessons, identifiers and audio cache format remain unchanged.

Local verification: 56 portable/service tests and fixture validation pass. Workflow configuration audit passes with manual, public-only gates on a standard runner. Native CI for this snapshot is pending; no 0.3.1 IPA has yet been verified. Real voice rendering and iPad update retention require physical acceptance.

Next: run the native workflow, inspect the package and screenshots, then test Settings → Cantonese voice and diagnostics, saved choice, playback/replay/speed/offline use. If a downloaded Cantonese voice is missing, share the local report rather than assume it is uninstalled.

Future contributions must exclude credentials, private connection files, account/billing records, recordings and private lessons. The sample breakfast lesson is a synthetic test fixture. No live generation or service deployment occurs in CI.
