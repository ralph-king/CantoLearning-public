# Optional private generation service

The app works with bundled lessons without a service. The optional Worker implements authenticated lesson generation and character lookup with D1-backed idempotency, request validation and conservative budget reservations. No audio/recording endpoint is included.

Runtime configuration uses OPENAI_API_KEY, APP_ACCESS_TOKEN, SITE_ACCESS_TOKEN, MODEL_ID, INPUT_USD_PER_MILLION, OUTPUT_USD_PER_MILLION, TOTAL_BUDGET_USD and MAX_JOB_USD. Configure these only through your private hosting secret store after explicitly authorizing provider use and budget. Verify current provider model/pricing documentation. This repository contains no operational credentials, deployment address or account project ID.

The iPad imports a private connection JSON with version, url, siteToken and appToken into device-only Keychain. Never publish it. Lesson backups exclude credentials and local audio/character caches. Generation transmits supplied lesson context to the configured private service/provider; selecting already saved text does not.

Use Node 24 for service/tests. They use local SQLite and mocked provider responses without API calls. The hosting manifest is an unbound template; configuring hosting or deploying a service is a separate action, never part of CI. Review and authorize any live request before using tools/check-service.mjs; its start operation incurs provider usage.
