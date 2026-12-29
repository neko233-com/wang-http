---
name: wang-http
description: "Use bounded HTTP/1.1 request/response helpers, router and local streaming server APIs."
---

<!-- wang-library-agent-skill:v1 -->
# wang-http

Use the exact package API, not a guessed standard-library equivalent.

- Package: `wang-http`, manifest version `0.2.0`, entry `src/lib.wang`.
- Source revision: `10438542735efc1cada32c6839fe6da36e35032d` (reviewed source, not a release tag).
- Catalog source evidence: `10438542735efc1cada32c6839fe6da36e35032d` (historical proof may differ from the source revision).
- Declared dependency aliases: none. Preserve a checked lock and the configured shared cache.
- Read `wang.toml`, `src/lib.wang`, and `README.md` before implementing a consumer; exact signatures and limitations live there. Relative imports are case-sensitive.
- For a new consumer, the named-ref descriptor is `http = { git = "https://github.com/neko233-com/wang-http", branch = "main" }` under `[dependencies]`. Verify the resolved commit against the source you reviewed and retain its exact lock. Import with `import http;`. Do not silently update an existing lock.

## Choose the API

`NewRequest`, `RenderRequest`, `FetchBounded`, `ParseResponse`, `Listen`, `PrepareReply`, `Reply`, `FetchBytesBounded`, `ParseResponseBytes`, `PrepareHttpsBytesRequest`, `NewBinaryFrameScan`, `AdvanceBinaryFrame`, `FinishBinaryFrame`

- Prefer FetchBounded for exact separately trusted IPv4 with total transport deadline, wire caps and no redirect. Check TransportOk versus HTTP status and UnknownOutcome.
- Use caller-owned local socket fixtures for framing and server tests.
- PrepareReply validates response payload exclusivity, no-body statuses 204/205/304, exact case-insensitive header policy and ≤4 MiB inline body before consuming the request; malformed descriptors become a fixed 500 without original fields. Trusted file paths only, no user-controlled descriptors. Use WANG_GATE_COMPILER=wang python3 -B integration/RunServerResponsePolicy.py for independent ephemeral local service VM.
- For binary bodies use FetchBytesBounded and owned Response.Body bytes; known fixed/chunked responses complete before EOF and the connection closes. ParseResponseBytes validates an already complete binary message.
- For verified TLS1.3 use the separate https subpackage (see https/README.md and https/.agents/skills/wang-http-https/SKILL.md); pure root helpers do not authenticate peers. Install child and root at one exact application v3 snapshot.
- ParseResponseBytes rejects repeated case-insensitive Content-Range or ETag including equal values. Range consumers must validate requested window, complete response length and exact representation identity separately.

## Boundaries

- No TLS in bounded client, no full production server. Legacy Fetch/FetchFollow have different redirect contracts; never automatically replay writes.
- Binary response cap is 4 MiB total wire, no large-asset streaming or connection reuse; text FetchBounded retains EOF/UTF-8 semantics.
- Root remains TLS-free. Child HTTPS only verified Linux x64 native musl with explicitly linked trusted archive and DER CA; no DNS, VM/WBC, system CA bundle, other platforms or insecure fallback.
- Service I/O verified only explicit local service-enabled VM; pure response policy native tested, no native server transport, general request body streaming, concurrent production or external service claim.

## Local validation

- Start with `wang check .`; run only the affected existing test group(s): `tests/BinaryFetch.test.wang`, `tests/Http.test.wang`, `tests/HttpsPolicy.test.wang`, `tests/Server.test.wang`.
- Example from repo root: `wang test tests/BinaryFetch.test.wang --strict -j 1` and `wang test tests/BinaryFetch.test.wang --strict --native -j 1`. These are commands, not new verification receipts. Use only the changed test group during development; use explicit synthetic/local service fixtures and remove only owned scratch processes/files.
- If the checked compiler or dependency rejects older syntax, migrate intentionally with tests; never disable ownership to hide a diagnostic. Do not claim TLS, live service, platform or production acceptance beyond actual evidence.

- `PrepareHttpsFixedLengthPut`: pure exact int64 bounded streaming PUT head
  only, no allocation proportional to body or I/O; 1 byte–6GiB, ≤64KiB
  head, exact signed Host/Content-Length, no TE/Trailer/Expect aliases.
  `wang test tests/FixedLengthPut.test.wang --strict -j 1` plus `--native`.
  Native verified streaming writer is separate, existing FetchBytesBounded
  cap unchanged.
- Optional `https.OpenFixedLengthPut` / private `FixedLengthPut` owner:
  explicit trusted native Linux x64 TLS, exact length1 byte–6GiB, per-window
  ≤65,664 bytes, one absolute deadline. Always Finish or Abort, no implicit
  replay/redirect or background resource cleanup. Actual synthetic14/14,
  1MiB+1 generated stream; exact frozen compiler with private field support.
  `https/scripts/RunFixedPutGate.sh <exact-pin>` requires reviewed compiler
  and prebuilt TLS archives, no duplicate builds.
