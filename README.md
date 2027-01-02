# wang-http

English | [简体中文](README-CN.md)

HTTP/1.1 client and server helpers in Wang. Includes deterministic request and response builders, segment routing, redirects, URL-encoded forms, multipart uploads, streaming file responses, ETag validation and gzip negotiation. No FFI declarations or Node.js dependencies.

## Service mode

Use a [Wang](https://github.com/neko233-com/wang-mig) VM with `wang run --service` support. The stock Wang 1.0.7 release does not include the service primitives. Client and negotiation tests run on the VM and native backend. Server I/O requires the explicit service-enabled VM. Only enable this mode for trusted source.

```toml
[dependencies]
WangHttp = { git = "https://github.com/neko233-com/wang-http", branch = "main" }
```

Run `wang get . --install WangHttp --commit <reviewed-full-commit> --reachable` from the package root. Save the following as `Main.wang` and run `wang run --service .`.

```wang
import WangHttp;

fn main() {
    const port = WangHttp.Listen("127.0.0.1:6882");
    AssertEq(Json.Type(port), "int");
    while (true) {
        const req = WangHttp.Accept(500);
        if (Json.Type(req) == "object") {
            const reply = Json.Parse(r#"{"status":200,"data":{"ok":true},"gzip":true}"#);
            WangHttp.Reply(req, reply);
        }
    }
}
```

| API | Contract |
| --- | --- |
| `Listen(address)`, `Accept(timeoutMs)` | One listener per process. Returns the bound port. The accept timeout is in milliseconds. Timeout returns JSON null. |
| `Header(req,name)`, `MatchRoute(req,pattern)` | Requests contain rid, method, path, query, peer, headers and length. Header lookup is case-insensitive. Match paths using `:id` and single-segment `*`. Returns a parameter object or null. Dispatch methods separately. |
| `HeaderExact(req,name)` | Opt-in literal lookup in a caller-owned, already lower-case, flat string header map. Supports field-token names containing a period. Empty string means absent, empty, unsupported shape or outside the documented lookup bounds (120 members, 393216 serialized UTF-8 bytes, 128-byte decoded key/name, 8192-byte selected value). No normalization, path fallback, duplicate handling, header authenticity/validation or transport policy; use existing `Header` for ordinary case-insensitive service lookup. |
| `ReadJson(req,limit)` | Byte limit up to 16 MiB. Empty body returns an empty object. Invalid, oversized or null JSON returns null. |
| `Multipart(req,dir,maxFiles,maxBytes)` | Authorize first, check total Content-Length and create a dedicated empty directory. The runtime writes numbered files with a per-file byte limit. Returns fields and an ordered files array containing name, field, path and bytes. Treat client filenames as untrusted metadata. Publish or clean up successful files and remove the temporary directory. |
| `Static(req,root)` | Builds a GET/HEAD response descriptor for public web files. Maps / to index.html. Rejects hidden segments, traversal, encoded delimiters, symlink redirects and unsupported assets. |
| `PrepareReply(req,res)`, `Reply(req,res)` | Prepare without I/O or send the prepared response. Read each body at most once and reply exactly once. Successful replies return JSON true, invalid handles return null. |

Use a numeric `status`, optional `headers` and exactly one payload key. Use `data` for JSON, `text` for text or `file` for an authorized local file. Never use untrusted input as a response descriptor or a file path. A complete `etag` supports If-None-Match and If-Range. Streaming file responses accept single byte ranges and return 206 or 416. Set `gzip: true` to negotiate compression. Range responses stay uncompressed.

A strong `etag` is the caller's validator for the exact selected representation, including its content coding. `PrepareReply` evaluates conditions before asking the runtime to encode content, and does not derive a new tag for dynamic gzip. For an identity-tagged dynamic reply, explicitly set `gzip: false` when the identity representation is acceptable; if serving distinct coded representations, the caller must control the selected coding and exact bytes and select the corresponding distinct strong validator before `PrepareReply`, not rewrite the tag after conditional evaluation. Merely selecting a tag does not establish reproducible dynamic gzip bytes. A weak tag is not a valid `If-Range` validator. See [RFC 9110 §8.8.3.3](https://www.rfc-editor.org/rfc/rfc9110.html#section-8.8.3.3) and [§13.1.5](https://www.rfc-editor.org/rfc/rfc9110.html#section-13.1.5). This is source-derived usage guidance, not a new runtime/provider qualification.

## Client and verification

`FetchFollow` follows a bounded number of same-origin 301, 302, 303, 307 and 308 redirects only. Cross-origin redirects are rejected before a second connection to prevent forwarding credentials or request bodies. The client only supports plaintext HTTP. Use a reverse proxy for HTTPS termination. `SetHeader` and `SetResponseHeader` replace names case-insensitively, update the input and return a copy with independent headers. Retain the returned value for chaining.

```sh
wang check .
wang test tests
wang test --native tests
wang run --service tests/Service.wang
```

The last command uses an ephemeral loopback listener and a project-local scratch directory. It checks static GET, ETag, byte ranges, rejection paths, gzip, JSON, upload and duplicate replies.

### Bounded response framing

`ParseResponse` and `Fetch` accept one HTTP/1.0 or HTTP/1.1 text response, up to 4 MiB total and 64 KiB of headers. Malformed status/header fields, invalid or conflicting `Content-Length`, transfer encodings other than a single `chunked`, simultaneous length/chunk framing, incomplete chunks, missing zero-chunk/trailer terminators and bytes after the final chunk are rejected. Equal repeated lengths are allowed; valid trailers are checked but not returned. Sizes count UTF-8 bytes, not characters. A rejected response has empty `Body`, `Ok=false` and an error code. HEAD fetches and bodyless statuses require no payload. HTTP interim responses, upgrades, binary body streaming, TLS, and indefinite connection reuse are not implemented. This text transport has not been validated for UTF-8 scalars split across separate socket reads.

[Generated bilingual API reference](docs/API.html) covers all 41 public functions and methods of the main module. Regenerate from source with `wang run tools/GenerateApi.wang` in the repository root.

### Outbound framing and redirect policy

`RenderRequest` and `RenderResponse` return an empty string for invalid method/target/status/reason, invalid or duplicate header names, CR/LF injection or unsupported transfer framing. The library computes Content-Length; POST/PUT/PATCH with no body emits zero. Bodyless status responses cannot contain payload. `Fetch` validates the URI and headers before socket connection, defaults to port 80, builds query-only targets correctly, and rejects Host mismatches, Upgrade, Expect, proxy connection/authorization or non-close Connection headers. URL targets are ASCII URI references with percent escapes; use encoded values. The redirect resolver uses the Wang URI module, accepts only the same HTTP host/port, strips fragments, retains HEAD and drops body-specific headers when switching to GET. This does not authorize arbitrary initial endpoints; applications must restrict user-controlled destination URLs themselves.


2026-12-29: canonical Wang `const` declaration migration. Current Mac arm64
compiler passed strict VM/native targeted suites 26/26 each. This receipt
does not add production transport, TLS or cross-platform guarantees.

## Bounded exact-endpoint text client (2026-12-29)

Use `FetchBounded(method, url, headers, body, allowedEndpoint, timeoutMs,
maxResponseBytes)` when the caller can independently supply a trusted exact
numeric IPv4:decimal-port endpoint. It refuses mismatched destination, DNS
names, IPv6, HTTPS, fragments and unsafe outbound metadata before connecting.
Never derive `allowedEndpoint` from untrusted URL input; this is a single
explicit admission check, not a universal SSRF policy. Existing `Fetch` and
`FetchFollow` retain their prior DNS/text transport contracts.

```wang
const endpoint = "127.0.0.1:8080"; // trusted configuration, not user input
const result = FetchBounded("GET", "http://" + endpoint + "/health", Map.New(), "", endpoint, 1000, 65536);
if (result.TransportOk && result.Response.Ok) { Io.Println(result.Response.Body); }
```

Limits: 1–60000 ms shared monotonic network deadline (TCP connect, partial
write/read through EOF), at most 1 MiB serialized request, 64 KiB serialized
headers, 128 supplied headers, and maximum response size selected by the caller
(1 byte through 4 MiB). Uses checked nonblocking
byte windows and a caller-sized response buffer plus one overflow byte.
Response decoding occurs after bounded collection; split UTF-8 scalars survive
exactly and non-UTF-8 binary is rejected instead of being replaced. The client
requires a closing peer; no keepalive reuse, binary/streaming response API,
interim response, TLS, automatic redirect or retry. Local validation/parsing
CPU work is not preempted, and OS ownership/setup faults may still trap.

`TransportOk=true` means a complete final HTTP response, not necessarily a
2xx status (`Response.Ok` conveys HTTP success). Before dispatch, rejected
options/connect failures have `UnknownOutcome=false`. After a write attempt,
transport/framing/timeout failure conservatively marks `UnknownOutcome=true`
and closes without returning a partial body; do not replay state-changing
requests without application reconciliation.

Current Mac arm64 compiler: strict VM/native 30/30 each. Real local TCP tests
verified refusal without dispatch, exact endpoint guard, split 3-byte UTF-8,
valid 404 and un-followed 302, invalid binary/truncated/oversize response
rejection, and 100 ms stalled POST deadline with one exact request and no
retry. Bilingual API HTML regenerated, 29 public functions/methods. No real
external service, TLS, Linux or throughput/production guarantee.

Strict ownership follow-up: request/response header replacement and bounded poll mutation are owner methods; error headers are independent snapshots. Strict package and HTTP consumer checks pass; affected HTTP VM/native suites passed 23/23 each, no server suite rerun at this stage.

## Bounded binary HTTP client

`FetchBytesBounded(method, url, headers, body: bytes, allowedEndpoint, timeoutMs, maxResponseBytes)` is the opt-in raw-body counterpart to the text client. Use it for protobuf, assets and other binary APIs. `Response.Body` is an owned byte buffer; HTTP header fields still require valid UTF-8. `ParseResponseBytes(raw)` validates a complete in-memory response with the same rules. No character transcoding occurs for body bytes.

The exact trusted numeric IPv4 endpoint, 1 MiB serialized request, 64 KiB headers, 4 MiB maximum wire response and 1–60000 ms network deadline remain in force. A single incremental boundary scanner completes known Content-Length or terminated chunked frames without waiting for peer EOF. It checks received excess and closes immediately, never using subsequent bytes as a new response; close-delimited responses require EOF. The final parser rejects contradictory framing, unsupported transfer coding and bad trailers; failures do not publish partial bytes. Interim responses, upgrades, TLS, DNS, streaming larger assets and connection reuse remain outside this bounded API. No redirect or retry; `UnknownOutcome=true` after attempted dispatch if framing/I/O fails. The text `FetchBounded` preserves EOF/UTF-8 behavior.

Local macOS VM and native: three new cases plus 23 affected existing HTTP cases each. Strict package and binary consumer checked. Real small loopback peers verify raw request bytes, split chunked and fixed bodies while peer stays open, closing delimiter, malformed/truncated/oversized data and timeout. No external service or cross-platform acceptance.

## Transport-independent HTTPS admission and framing

`PrepareHttpsBytesRequest` is pure: requires a trusted DNS/IP certificate identity matching the URL, a separate canonical IPv4:port dial target matching the URL port, and legal outbound headers. It serializes one raw HTTP/1.1 request but performs no network I/O. `NewBinaryFrameScan`, `AdvanceBinaryFrame`, `FinishBinaryFrame` expose the same monotonic framing and final validation used by the bounded plaintext binary client. Pass one owned, stable accumulating receive prefix with a fixed cap and HEAD policy; discard it after completion/error. Never mutate a previously accepted prefix or reuse the scanner across connections. These helpers do not implement TLS or authenticate a server; use only with a verified TLS transport. Root remains TLS-free.

Pure policy and scanner acceptance: two targeted VM/native tests and 26 affected prior local HTTP tests each.

The independent [wang-http-https](https/README.md) opt-in child package now exercises these helpers with a checked TLS1.3 record transport and same-snapshot exact consumer lock. Historical Linux x64 musl native qualification; the scoped Mac ARM64 Wang 1.1.0 HTTP/1.1 options receipt is in the child README. No default root dependency, Windows/VM/WBC TLS claim, trust bypass or plaintext fallback.

## Checked service response descriptors

`PrepareReply` validates the entire descriptor before `Reply` consumes the
request handle. Invalid status, header or payload metadata produces one
fixed 500 response (`Invalid response`), retaining the admitted request ID
and discarding all supplied response fields. Use zero or one of `text`
(string), `data` (JSON, including null), or `file` (nonempty trusted path);
204/205/304 require zero payload fields. Inline serialized text is limited
to 4 MiB UTF-8; trusted files remain streamed by the service runtime. This
validates already-constructed data, not allocation while building it.

Supplied headers are at most 120 fields, 60 KiB aggregate field bytes,
128-byte ASCII token names and 8 KiB ASCII field values (tab permitted).
Case-insensitive duplicates, caller framing and hop-by-hop headers are
rejected. Exact literal names, including dots and numeric tokens, are
retained without JSON path interpretation. Headers are detached; input
descriptors remain untouched. Caller `Content-Encoding` cannot be combined
with `gzip: true`. ETags must be quoted ASCII opaque tags (optional `W/`,
maximum 1024 bytes); commas inside tags are preserved and `Vary` matches
complete comma-delimited tokens. A conditional 304 never selects a file.
A single header object cannot represent multiple Set-Cookie fields or other
repeated fields; do not concatenate cookies.

Wang 1.0.9 frozen Mac arm64 compiler: strict package and consumer ownership
checks, focused server-policy VM/native 10/10 each; independent Python
HTTP client against an ephemeral service VM 9/9 actual responses, including
invalid descriptors sent as 500, bodyless 204/205/304, literal headers, and
one reply per handle. Run `python3 -B integration/RunServerResponsePolicy.py`
with `WANG_GATE_COMPILER` pointing to a service-enabled compiler. No native
server transport, arbitrary request-body streaming, concurrent service
load/timeout, external service or cross-platform claim in this stage.

Exact Wang 1.0.10 macOS arm64 compiler SHA-256 `35f2e625b11b2976bb646ea1b2ea1d656bec898b7ce970b9dbd0c335d49573df`. Affected recheck: strict package/consumer, server-policy VM/native 10/10 each and independent service VM 9/9 actual responses. No full package/native server recheck.

### Exact range response identity

The binary response parser rejects duplicate case-insensitive `Content-Range`
and `ETag` fields, even equal repeated values, before returning body data.
These singular fields must not be silently replaced in a response map.
Range clients must independently validate requested bounds, exact representation
identity and returned body length; this is not a range downloader or ETag
content-integrity guarantee.

Focused exact Wang 1.0.10 compiler SHA-256
`b0f1664c7dc80e63d75d9bc056843f7ec85a7c25c75868f59c0381fcb2a8baed`:
strict package check and BinaryFetch VM/native 4/4 each (new duplicate
case/equal rejection, valid 206, adjacent bounded framing/socket tests).
No external service or platform acceptance.

`PrepareHttpsFixedLengthPut(url, headers, length, allowedEndpoint, trustedName)`
prepares only a validated PUT head, **no body and no network**. 1–6GiB
exact int64 Content-Length, ≤64KiB head, exact supplied signed framing
Host/Content-Length, independently trusted hostname/numeric endpoint, no
Transfer-Encoding, Trailer, Expect, duplicate aliases or plaintext.
Actual strict7/265/43; pure VM/native2/2, including 5GiB+metadata logical
length with <1KiB head, no large allocation. Optional native streaming
writer is a separate gate.

Optional [native verified HTTPS fixed-length PUT](https/README.md) supports
explicit bounded windows and one deadline, actual Linux x64 TLS1.3 synthetic
14/14 including 1MiB+1 generated bytes (no file). Root whole-body fetch cap
unchanged. No remote live service or other native platform claim.

Optional loopback PUT permits one bodyless HTTP/1.1 100 Continue before a strictly framed final response via FetchPutBytesWithContinueLocal. Interim headers are not returned; duplicate interim, CL/TE, 101/103, missing final, duplicate final Location fail closed. No Expect injection, redirect, replay or remote plaintext capability. Actual independent synthetic loopback 10/10 VM and native; ordinary fetch still rejects interim.

### Representation metadata hardening

The shared bounded binary HTTP response parser now refuses duplicate
case-insensitive `Content-Type` and `Content-Encoding` (even identical values)
rather than flattening ambiguity into a single map entry. These two fields are
also refused in chunk trailers: they cannot change representation semantics
after the body. A single valid header and unrelated ordinary trailers still
work. Malformed metadata/framing returns no body; a completed dispatch with
invalid response remains unknown and must not be automatically replayed.
Targeted `RepresentationMetadata.test.wang`: strict ownership and VM/native
stock0 1/1 each; adjacent `BinaryFetch.test.wang` 4/4 each on compiler
f7ccb924. On that older compiler, WBC encoding fails before dispatch with
`E_VIRTUAL_SIGNATURE` both on the new test and unchanged public 418e0f6
`HttpsPolicy.test.wang` (0/2); no WBC acceptance claimed for this parser.

### Cooperative local readiness (explicit interim)

The optional `cooperative/` package (`wang-http-cooperative`) exports `FetchManyLocalCooperative`, moved from the root so normal HTTP consumers retain strict WBC support. It drives up to64 explicit loopback HTTP requests on one native readiness owner, no Task.Launch or implicit fallback. Actual Mac arm64: eight requests in flight, sampled client one OS thread; timeout/cancel/malformed and delayed-read binary pressure. [Exact scope and reproduction](docs/CooperativeLocal.md). Not Wang async/await, TLS, Windows or real provider.

## Canonical source migration / 规范源码

Use `WangHttp`, distinct from native `Http`, and exact `src/Lib.wang` entry. Optional same-source child keys are `WangHttps` (subdir https) and `HttpCooperative` (subdir cooperative). Git origins/subdirs remain unchanged; historical tags are unchanged and not current canonical proof. CWANG=0 Mac primary development b7c9c8a64b3e strict ownership and local VM45/45; strict retirement compiler 19f2689062bb checked root 7/274/43, optional HTTPS8/298/45, cooperative8/282/46 with ownership clean; targeted Retry-After singular parser 1/1 and external fixed PUT private-owner direct/reflect/construct refusal PASS, 41 API articles generated. No new live service/native or full platform claim.

### Explicit HTTP/1.1 options adapter

The optional `WangHttps.FetchHttp11Options` accepts an explicit closed JSON option object (`proto: "1.1"`, `method`, `timeoutMs`, `maxResponseBytes`) and separate typed headers/body, trusted numeric endpoint, certificate identity and DER CA. It delegates to the existing checked HTTPS transport, not `Net.HttpFetch`; the root package remains TLS-free. See [the precise usage and Mac ARM64 scoped receipt](https/README.md#explicit-http11-options-adapter).
