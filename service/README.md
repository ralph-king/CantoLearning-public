# Optional CantoLearning generation service

See ../docs/GENERATION_SERVICE.md. This source has no active deployment configuration or credentials. The .openai/hosting.json file is an unbound template. Native CI tests use mocked responses and never deploy or contact a provider.

For a local bundle check: npm ci, node scripts/build.mjs, then node scripts/validate-artifact.mjs. Runtime dependencies are platform APIs; the build uses pinned esbuild.
