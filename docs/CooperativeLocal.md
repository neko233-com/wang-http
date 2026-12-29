# Cooperative local HTTP readiness proof / 本地协作式 HTTP 就绪证明

`cooperative.FetchManyLocalCooperative(requests, timeoutMs, maxResponseBytes, token)`
is an explicit, bounded, single-owner **event loop**. It is not Wang
`async fn` / `await`, not an automatic substitute for existing synchronous
`FetchBytesBounded`, and not a final coroutine or TLS provider API.

- Native readiness owner uses existing stock `Net.TcpReadyCreate/Set/Wait/Close`
  (kqueue on the actually verified Mac). No `Task.Launch`, per-request worker,
  or fallback to blocking fetch. One readiness registration per owned
  socket/slot, exact returned slot and logical socket identity validation.
- 0–64 explicit IPv4 **127.0.0.1** endpoints, no DNS/redirect/replay/TLS or
  real provider. All requests prepared and bounds checked before any connection;
  known credential headers are refused. Never send secrets in the body,
  other headers, or URL over this plaintext synthetic/local transport.
- Existing `PrepareHttpBytesRequest`, independent copied wire,
  `AdvanceBinaryFrame` and `FinishBinaryFrame` are reused; no second HTTP parser.
  Request wire≤1MiB, response raw wire1 byte–4MiB (configured limit), aggregate
  request+allocated response raw buffers≤32MiB. This is a logical raw buffer
  limit, not total heap/RSS; framing and returned bodies can allocate bounded
  additional storage. Per ready record at most one 64KiB read/write window
  (connect promotion is zero-wait); readiness drives backpressure.
- One absolute I/O deadline1–60,000ms from before socket admission, bounded
  readiness waits≤20ms observe cancellation. Cancellation is cooperative;
  pre-cancel refuses without dialing, mid-flight closes all owned handles.
  A failed readiness registration/identity/owner retires the cohort, never
  retries. Every attempted write followed by uncertain transport/framing
  failure reports `UnknownOutcome`; response body is empty on failure.
  A completely framed HTTP 4xx/5xx is a known response. Individual results
  preserve input order. `Accepted` means batch preflight/owner admission, not
  that all requests succeeded; `Code` is cohort/control failure, each
  `Results[i].TransportOk` is authoritative. `PeakOpen` counts owned
  successfully started sockets, not a throughput statistic.
- This optional readiness owner is currently native-only. Source VM/WBC
  execution, Windows and Intel Mac native are not claimed. Linux x64 readiness
  substrate exists, but no Linux execution of this new cohort is claimed yet.

## Actual independent native proof

Exact Wang1.0.10 compiler SHA256
`b0b70e536c15cfb93a9718e68f0fd65470ee0edc696f9b744ae5f0246e9d0c5e`,
stock CWANG=0, physical Mac arm64. Strict root7 modules/278 functions/46
structs, native fixture9/295/46, ownership clean. Independent Python standard
library peer in `cooperative/tests/CooperativeLocalPeer.py` listens only on a random
loopback port; no user service or provider. It refuses duplicate request IDs,
checks exact binary requests, waits for all expected requests to arrive
before sending any reply, then interleaves split responses. The client
process alone was sampled using `ps -M -p PID`; the independent peer does not
count as a client thread.

| Mode | Requests / actual peak in flight | Sampled client thread rows (peak) | Scope |
|---|---:|---:|---|
| good | 8 / 8 | 1 (18 samples) | split binary responses, stable order |
| mixed | 8 / 8 | 1 (7 samples) | known 503, chunked response, duplicate Content-Type, CL+TE, truncation, oversize and missing response refused |
| timeout | 1 / 1 | 1 (8 samples) | one dispatched attempt, unknown, cleanup |
| cancel | 1 / 1 | 1 (8 samples) | deadline token cancels, unknown, cleanup |
| preflight | 0 / 0 | process too short to sample | bad endpoint, credential header, pre-cancel, aggregate/slot limits, empty |
| pressure | 4 / 4 | 1 (32 samples) | four exact131073-byte binary requests, paced 4096B peer reads after delay, split65537-byte response each |

First five modes actual Mach-O SHA
`b0f88839f9951715a2072f9bbd1ef1f17948f4155f6291ed58a67eb91a7c30d9`.
Pressure mode adds only fixture code; exact Mach-O SHA
`11ad77485bea04c7f1f5de2895f9c024353fc878acf3db3b295b3e10878cb38a`.
Six unique modes actual, no prior mode rerun for added pressure fixture.
Paced peer pressure is not a claim of observed kernel EAGAIN. Thread
sampling is not proof of every transient OS thread lifetime; the driver itself
contains no task launch. This is a functional readiness observation, not a
benchmark, coroutine parking, secure provider or production concurrency claim.

The native cohort moved mechanically into the explicitly selected `cooperative/` package. Normal root consumers no longer import its native-only readiness owner. Exact compiler `09803fa81da7b752a2cfe614bfb803eafa09d39b3b8a08ba068ea1d35592686e`: root strict 7/271/43, root RetryAfterMetadata WBC1/1; relocated child direct-source stock Mac native `be42bc08f00328fa9ff6423bdb8bb04428e3a8d12af8f8c77c1cd95de89bb966` actual independent 8/8 and 32/32 in flight, one sampled client thread (27 and 6 samples). Other prior modes above were not repeated. For exact typed package installation and gate see [child README](../cooperative/README.md). No language-coroutine claim.

Retry metadata prerequisite: the shared bounded parser now preserves one raw
case-insensitive Retry-After field (including delta-seconds and HTTP-date;
syntax/meaning belongs to caller policy), rejects duplicates even equal,
forbids it in chunk trailers and interim100. Exact new standalone
`tests/RetryAfterMetadata.test.wang` actual VM/native1/1 on b0b70e53. This
does not implement automatic retry or imply an async timer; absent, malformed,
unsupported or out-of-budget metadata and uncertain POST need explicit
caller policy; never shorten a peer delay or replay unknown outcome.
