# Cooperative local HTTP readiness proof / 本地协作式 HTTP 就绪证明

`FetchManyLocalCooperative(requests, timeoutMs, maxResponseBytes, token)`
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
- Existing `PrepareBinaryRequest`, independent copied wire,
  `FrameScan.Advance` and `FinishBinaryFrame` are reused; no second HTTP parser.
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
library peer in `tests/CooperativeLocalPeer.py` listens only on a random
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

Reproduce on supported stock native Mac arm64 using an explicitly owned output
directory; Python is maintainer/test only, not app runtime dependency:

```sh
CWANG=0 wang check tests/CooperativeLocalGate.wang
CWANG=0 wang build-bin tests/CooperativeLocalGate.wang --target macos -o "$OWNED_OUT"
python3 tests/CooperativeLocalPeer.py "$OWNED_OUT/wang-http"
```

Pass mode names after binary path to run only an affected mode. The peer
cleans its exact child/server; remove only your own output afterward. No
external compiler/SDK/archive, no TLS/credentials, no paid calls. Actual
coroutine-first ADK requires a verified await-ready primitive and
suspension-safe owned provider state, then integration with the verified
TLS provider; do not silently substitute this local driver.

Retry metadata prerequisite: the shared bounded parser now preserves one raw
case-insensitive Retry-After field (including delta-seconds and HTTP-date;
syntax/meaning belongs to caller policy), rejects duplicates even equal,
forbids it in chunk trailers and interim100. Exact new standalone
`tests/RetryAfterMetadata.test.wang` actual VM/native1/1 on b0b70e53. This
does not implement automatic retry or imply an async timer; absent, malformed,
unsupported or out-of-budget metadata and uncertain POST need explicit
caller policy; never shorten a peer delay or replay unknown outcome.
