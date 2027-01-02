---
name: wang-http
description: "Use bounded HTTP/1.1 request/response helpers, router and local streaming server APIs."
---

# wang-http

Use the exact package API, not a guessed standard-library equivalent.

- Package: `wang-http`, manifest version `0.2.0`, entry `src/Lib.wang`.
- Source revision: `efa2511f6d8a63b89f3a1be14b043e4e487c2206` (reviewed source, not a release tag).
- Catalog source evidence: `9697fb051a748dc016437ac3d7295254a0d5a1cb` (historical proof may differ from the source revision).
- Declared dependency aliases: none. Preserve a checked lock and the configured shared cache.
- Read `wang.toml`, `src/Lib.wang`, and `README.md` before implementing a consumer; exact signatures and limitations live there. Relative imports are case-sensitive.
- For a new consumer, the named-ref descriptor is `WangHttp = { git = "https://github.com/neko233-com/wang-http", branch = "main" }` under `[dependencies]`. Verify the resolved commit against the source you reviewed and retain its exact lock. Import with `import WangHttp;`. Do not silently update an existing lock.

## Choose the API

`NewRequest`, `RenderRequest`, `FetchBounded`, `ParseResponse`, `Listen`, `PrepareReply`, `Reply`, `FetchBytesBounded`, `ParseResponseBytes`, `PrepareHttpsBytesRequest`, `NewBinaryFrameScan`, `AdvanceBinaryFrame`, `FinishBinaryFrame`, `PrepareHttpsFixedLengthPut`, `FetchPutBytesWithContinueLocal`, `NewPutContinueFrameScan`, `FinishPutContinueFrame`

- Prefer FetchBounded for exact separately trusted IPv4 with total transport deadline, wire caps and no redirect. Check TransportOk versus HTTP status and UnknownOutcome.
- `HeaderExact(req,name)` is opt-in literal lookup for already lower-case valid field-token names in caller-owned flat string maps. It does not normalize, validate or authenticate transport headers, reinterpret nested paths, define duplicate policy, or replace ordinary case-insensitive `Header`. Lookup bounds: 120 members, 393216 serialized UTF-8 bytes, 128-byte decoded key/name and 8192-byte selected value; serialization itself is not a bounded untrusted parser. Empty result also covers absent/empty/unsupported shape. Keep authentication/policy code unchanged.
  Exact stock Wang 1.1.0 `CWANG=0`, Linux x64: complete root and new test strict ownership checks passed; `tests/HeaderExact.test.wang` selected Source and Native 2/2 each. `Json.Stringify` precedes the serialized extent caps; no untrusted-parser, performance, RSS, WBC, socket, auth, duplicate-policy or other-platform guarantee.
- Use caller-owned local socket fixtures for framing and server tests.
- PrepareReply validates response payload exclusivity, no-body statuses 204/205/304, exact case-insensitive header policy and ≤4 MiB inline body before consuming the request; malformed descriptors become a fixed 500 without original fields. Trusted file paths only, no user-controlled descriptors. Use WANG_GATE_COMPILER=wang python3 -B integration/RunServerResponsePolicy.py for independent ephemeral local service VM.
- Strong ETags are representation-specific, including content coding. `PrepareReply` decides conditions before requesting runtime gzip and does not derive a new encoded tag. Explicitly set `gzip: false` for an identity-tagged dynamic reply when identity is acceptable; for distinct coded representations, control the selected coding and exact bytes and choose the corresponding distinct strong validator before `PrepareReply`, never rewrite after conditional evaluation. Tag choice alone does not establish reproducible dynamic gzip bytes. Weak tags do not satisfy `If-Range`. See [RFC 9110 §8.8.3.3](https://www.rfc-editor.org/rfc/rfc9110.html#section-8.8.3.3) and [§13.1.5](https://www.rfc-editor.org/rfc/rfc9110.html#section-13.1.5). Source-derived guidance only; no runtime/provider qualification.
- For binary bodies use FetchBytesBounded and owned Response.Body bytes; known fixed/chunked responses complete before EOF and the connection closes. ParseResponseBytes validates an already complete binary message.
- For verified TLS1.3 use the separate https subpackage (see https/README.md and https/.agents/skills/wang-http-https/SKILL.md); pure root helpers do not authenticate peers. Install child and root at one exact application v3 snapshot.
- ParseResponseBytes rejects repeated case-insensitive Content-Range or ETag including equal values. Range consumers must validate requested window, complete response length and exact representation identity separately.
- PrepareHttpsFixedLengthPut exact 64-bit fixed-length PUT head only, 1 byte–6GiB, ≤64KiB head, exact host/CL, reject TE/Trailer/Expect aliases. Optional https.OpenFixedLengthPut private writer, ≤65664-byte windows, one absolute deadline, explicit Finish/Abort, no auto replay. Actual native synthetic14/14 with 1MiB+1 generated stream; exact S3+HTTP four-row cold child API strict and no-network receipt, not real service.
- Explicit bounded PUT Continue lane: FetchPutBytesWithContinueLocal or optional verified native https.FetchPutBytesWithContinue; allow exactly one bodyless HTTP/1.1 100 before strict final, no Expect header, generic 1xx/interim forwarding, redirect/retry, duplicate Location rejects. Ordinary Fetch remains strict. Actual local10/10 each VM/native and independent synthetic TLS12/12, exact current HDFS/HTTP four-row cold strict12/441/66, VM oversized declaration refusal, lock unchanged.
- Optional HTTPS OpenFixedLengthPutWithContinue: private fixed 1B–6GiB logical writer, one explicit bodyless100 before strict final including before streamed body, windows≤65664 and one deadline; ordinary strict writer unchanged. Actual synthetic19/19 native Linux x64 target in Kiri, 1MiB+1 generated, no redirect/replay/Expect. Exact HDFS four-row cold strict12/441/66 and installed child22/12 API provenance.

## Boundaries

- No TLS in bounded client, no full production server. Legacy Fetch/FetchFollow have different redirect contracts; never automatically replay writes.
- Existing bounded binary call remains 4 MiB total wire/1 MiB request, separate opt-in fixed-length PUT window writer only verified native Linux x64, no generic streaming or connection reuse; text FetchBounded retains EOF/UTF-8 semantics.
- Root remains TLS-free. Historical child HTTPS verified official stock0 Linux amd64 target guest on physical AArch64 Kiri, compiler-owned provider and explicit DER CA; see the scoped Mac ARM64 HTTP/1.1 options receipt below. No DNS, VM/WBC, system CA bundle or insecure fallback.
- Service I/O verified only explicit local service-enabled VM; pure response policy native tested, no native server transport, general request body streaming, concurrent production or external service claim.

## Local validation

- Start with `wang check .`; run only the affected existing test group(s): `tests/BinaryFetch.test.wang`, `tests/FixedLengthPut.test.wang`, `tests/Http.test.wang`, `tests/HttpsPolicy.test.wang`, `tests/PutContinue.test.wang`, `tests/Server.test.wang`.
- Example from repo root: `wang test tests/BinaryFetch.test.wang --strict -j 1` and `wang test tests/BinaryFetch.test.wang --strict --native -j 1`. These are commands, not new verification receipts. Use only the changed test group during development; use explicit synthetic/local service fixtures and remove only owned scratch processes/files.
- If the checked compiler or dependency rejects older syntax, migrate intentionally with tests; never disable ownership to hide a diagnostic. Do not claim TLS, live service, platform or production acceptance beyond actual evidence.

<!-- wang-cwang-policy:v2 -->
## Native dependency policy

- Default validation and final acceptance for every official Wang library/feature, including optional TLS, H2, H3 and QUIC, require explicit `CWANG=0` with compiler-shipped verified target providers. No user-installed external archive, native library or C toolchain for official features. Prefer only affected VM/WBC or supported stock native tests.
- Never silently set `CWANG=1` or retry using a hosted toolchain after a stock failure. Unset transitional behavior or a link-only artifact is not proof of stock native execution. Report unsupported targets and actual gaps honestly.
- `CWANG=1` is restricted to an explicitly selected user-supplied foreign C ABI, dynamic library or external provider. Current official adapters that still need a separately supplied archive may have explicitly selected `CWANG=1` transitional compatibility receipts only; this is not final/default acceptance. Keep exact pins and do not broaden runtime/platform claims.
<!-- /wang-cwang-policy:v2 -->

- Shared bounded binary parser rejects duplicate case-insensitive Content-Type/Content-Encoding even identical, and both in chunk trailers; ordinary single headers and unrelated trailers remain supported. Strict affected VM/native new1/1 + adjacent4/4, earlier compiler f7ccb924 WBC E_VIRTUAL_SIGNATURE also reproduced on exact prior418e0f6 unchanged source, no WBC claim. Native stock0 installed TLS historical exact child gate12/12 remains separate.

- `FetchManyLocalCooperative(requests, timeoutMs, maxResponseBytes, token)` (optional `cooperative/` child, not root) is explicit native-only local single-owner readiness driving 0–64 exact loopback HTTP requests, existing PrepareBinaryRequest/FrameScan/Finish, one deadline/cancel, raw aggregate cap32MiB, no credentials/TLS/replay/Task.Launch or fallback. Actual stock0 Mac arm64 six independent peer modes: eight simultaneously in-flight, sampled client one OS thread, exact binary/mixed malformed/timeout/cancel/preflight and 4×131073B delayed-read requests with split65537B replies. No EAGAIN claim; not language coroutine/await, Linux/Windows current execution or production provider. See docs/CooperativeLocal.md; run only affected modes of cooperative/tests/CooperativeLocalPeer.py with exact stock-built cooperative/tests/CooperativeLocalGate.wang.

- `RenderResponse` emits explicit `Content-Length: 0` for an empty HTTP 205 Reset Content response and refuses a nonempty body. The shared response parser refuses positive declared length and nonempty decoded content for 205; exact empty fixed-length, chunked and complete close-delimited messages remain accepted. Source and Native each 3/3, strict ownership 2/2, Wang 1.1.0 stock `CWANG=0`, managed Linux x64, pure in-memory fixtures `tests/ResetContent.test.wang` only. No socket, TLS protocol, service, WBC or other-platform qualification. Existing other status behavior is unchanged in this fix.

- Retry-After is singular case-insensitive in the shared bounded response parser; duplicates even equal, chunk-trailer injection and interim100 override refuse. Preserve single raw delta/date/other value (semantic retry policy separate), no auto retry or unknown POST replay. Exact targeted VM/native1/1 at405bed77.

- Root strict WBC RetryAfterMetadata actual 1/1 with compiler `09803fa8…` after removing native-only `TcpReady*` cohort; use `PrepareHttpBytesRequest`, `AdvanceBinaryFrame`, `FinishBinaryFrame`, `BoundedBinaryFailure` for validated transport composition. Do not weaken WBC strict or silently run the native child. See `cooperative/AGENTS.md`.

- Canonical current primary source actual: b7c9 VM45/45 local synthetic; retirement compiler19f2689 strict root and optional child ownership clean, Retry-After1/1 and fixed owner privacy PASS. Historical native/live receipts are version-scoped.

- `WangHttps.FetchHttp11Options` is the optional child-only closed options adapter; use exactly proto `1.1`, method string, integer timeout 1–60000 ms and wire cap 1–4194304 bytes; separately typed headers/body, endpoint, trusted SAN and DER root. Reject unknown options, unsupported protocols and default trust before socket. Scope: released Mac ARM64 Wang 1.1.0 stock0 strict 10/393/54, 12 rejected options with zero accepts, one exact TLS1.3 HTTP/1.1 four-byte exchange. No core Net.HttpFetch parity or other profile/platform claim.

- Conditional cache field copy bounds (source commit `7201b5913b1eb7c64f2079fbdc291cc4be8512e3`): the existing 1024-scalar entity-tag cap is checked before stripping a weak prefix; the existing 8192-byte If-None-Match cap is preceded by a scalar cap before UTF-8 conversion. Exact acceptance/refusal and ordinary weak matching remain unchanged. Actual Wang 1.1.0 stock `CWANG=0` Linux x64: complete standalone Negotiation and new test strict ownership checks passed; `tests/ConditionalCacheBounds.test.wang` selected Source and Native 2/2 each at both original boundaries. This bounds only the two intermediate copies, not entire request parsing, allocator/RSS or hostile-input throughput. No sockets, external services, old suite, WBC, TLS or other platforms were executed for this stage.
