---
name: wang-http
description: "Use bounded HTTP/1.1 request/response helpers, router and local streaming server APIs."
---

<!-- wang-library-agent-skill:v1 -->
# wang-http

Use the exact package API, not a guessed standard-library equivalent.

- Package: `wang-http`, manifest version `0.2.0`, entry `src/lib.wang`.
- Source revision: `c21fd64cfbe6cdd7110302319ff10c2a67733dfd` (reviewed source, not a release tag).
- Catalog source evidence: `c21fd64cfbe6cdd7110302319ff10c2a67733dfd` (historical proof may differ from the source revision).
- Declared dependency aliases: none. Preserve a checked lock and the configured shared cache.
- Read `wang.toml`, `src/lib.wang`, and `README.md` before implementing a consumer; exact signatures and limitations live there. Relative imports are case-sensitive.
- For a new consumer, the named-ref descriptor is `http = { git = "https://github.com/neko233-com/wang-http", branch = "main" }` under `[dependencies]`. Verify the resolved commit against the source you reviewed and retain its exact lock. Import with `import http;`. Do not silently update an existing lock.

## Choose the API

`NewRequest`, `RenderRequest`, `FetchBounded`, `ParseResponse`, `Listen`, `Reply`, `FetchBytesBounded`, `ParseResponseBytes`

- Prefer FetchBounded for exact separately trusted IPv4 with total transport deadline, wire caps and no redirect. Check TransportOk versus HTTP status and UnknownOutcome.
- Use caller-owned local socket fixtures for framing and server tests.
- For binary bodies use FetchBytesBounded and owned Response.Body bytes; known fixed/chunked responses complete before EOF and the connection closes. ParseResponseBytes validates an already complete binary message.

## Boundaries

- No TLS in bounded client, no full production server. Legacy Fetch/FetchFollow have different redirect contracts; never automatically replay writes.
- Binary response cap is 4 MiB total wire, no large-asset streaming or connection reuse; text FetchBounded retains EOF/UTF-8 semantics.

## Local validation

- Start with `wang check .`; run only the affected existing test group(s): `tests/BinaryFetch.test.wang`, `tests/Http.test.wang`, `tests/Server.test.wang`.
- Example from repo root: `wang test tests/BinaryFetch.test.wang --strict -j 1` and `wang test tests/BinaryFetch.test.wang --strict --native -j 1`. These are commands, not new verification receipts. Use only the changed test group during development; use explicit synthetic/local service fixtures and remove only owned scratch processes/files.
- If the checked compiler or dependency rejects older syntax, migrate intentionally with tests; never disable ownership to hide a diagnostic. Do not claim TLS, live service, platform or production acceptance beyond actual evidence.
