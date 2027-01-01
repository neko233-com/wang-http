# wang-http-https (opt-in)

A separate Wang package in `wang-http/https`. Root `wang-http` remains a plaintext package, without TLS runtime references. This package uses checked native TLS1.3 record transport and the same checked repository snapshot's shared HTTP request/framing policy (original pure root proof `9ea356c18a35deea935a4d37728826b057b8614d`). No new Rust or Wang dependency is imposed on ordinary HTTP users.

## Contract

```wang
import WangHttps;
// trustedName, endpoint and CA come independently from trusted deployment config.
const result = WangHttps.FetchBytesBounded("POST", "https://api.example.test:443/v1", Map.New(), Bytes.New(0), "192.0.2.1:443", "api.example.test", caDer, 1500, 65536);
```

- Explicit DNS/IP SAN identity must match URL; dial endpoint is a separately allowed canonical numeric IPv4:port, with the same port. No DNS lookups. Caller supplies one trusted DER root (not PEM or a system CA bundle). No credentials should be disclosed before authentication; request dispatch begins after verified TLS handshake. HTTPS/ALPN HTTP/1.1 only, no insecure fallback or trust skip. No redirects or automatic replay, even on failures.
- Deadline 1–60,000 ms covers CA setup, connect, handshake, send and receive waiting; local CPU/scheduler delays are not preempted. Input request at most 1 MiB wire, headers 64 KiB, response wire cap selected by caller (1–4 MiB inclusive), 16 KiB TLS record I/O windows. This is an in-memory bounded client, not a large streaming asset downloader.
- `TransportOk` means a complete valid final HTTP response, not necessarily 2xx. Body is exact owned bytes. Content-Length and complete chunked response can finish before EOF; the one-use connection closes. Close-delimited response requires authenticated TLS close-notify, not raw TCP EOF. Received extra bytes, bad framing, conflicting lengths/transfer coding, truncated TLS or malformed responses fail closed without partial body.
- `UnknownOutcome=false` for admission, trust, dial and handshake failure. If application dispatch has been attempted, any I/O/timeout/malformed response failure is uncertain; reconcile before issuing a new request. No claim of server-side exactly-once behavior. Config, session and TCP socket are explicitly closed on all paths; core TLS registry remains bounded and this synchronous client does not promise high concurrency.

## Target and source lock

Historical external archive compatibility was verified only for native `x86_64-unknown-linux-musl`. Explicit transitional `CWANG=1` may use a reviewed exact TLS archive and musl libunwind from the same compiler revision via `WANG_TLS_STATIC_ARCHIVE` and `WANG_TLS_UNWIND_ARCHIVE`; see [Wang native TLS documentation](https://github.com/neko233-com/wang-mig/blob/main/docs/native-tls.md). This historical external-archive gate does not cover VM/WBC or other native targets. The later scoped Mac ARM64 stock0 HTTP/1.1 result is recorded below; no other platform or HTTPS profile is inferred. Do not change compiler target, disable verification, use unsafe plaintext fallback, or download untrusted archives to make a build pass.

Use a `git_package` dependency with `subdir = "https"` to select the package, and retain its resolved exact lock, binding both root and child to the same exact repository commit. A tracked child lock cannot contain its own future commit ID; the consumer owns a v3 lock with separate `WangHttp` and `WangHttps` rows at the same immutable snapshot. The child deliberately declares the same origin/branch without a conflicting earlier lock. This is not a floating dependency at runtime. For a consumer, declare `WangHttps = { git_package = { origin = "https://github.com/neko233-com/wang-http", branch = "main", subdir = "https" } }` and install with `wang get . --install WangHttps --commit <reviewed full public commit> --reachable`. From the installed consumer root, use `wang check --ownership`; do not refresh the application lock implicitly when repository main advances. The child folder ignores local generated `wang.lock`; do not commit a self-referential previous snapshot.

## Verification

`./scripts/RunNativeGate.sh <reviewed exact public commit>` installs the child and parent at that exact same snapshot (one named-ref acquisition if missing), verifies the application v3 lock and uses a reviewed compiler-owned stock provider (or explicitly selected transitional archive, never builds it), cross-compiles a Wang native static client plus independent Go TLS1.3 peer, generates ephemeral CA/leaf keys, runs the small loopback fixture in Kiri cached Linux x64 with no network and a 256 MiB/one CPU cap, and deletes only its own scratch. This is not an external deployment, certificate rotation, TLS interoperability beyond the verified cipher/protocol lane, public trust-store support, HTTP/2/3, mTLS, Windows/macOS or production proof.

Actual Kiri Linux x64 static gate passed 12 modes (fixed and split chunked binary before EOF, authenticated close-delimited, wrong CA/name, handshake stall, bare TCP truncation, authenticated incomplete Content-Length, declared oversize, request stall, returned redirect without replay, 20 repeated successful sessions in one Wang process). Strict package/consumer ownership. Independent Go TLS1.3 peer confirmed exact raw request bytes and synthetic headers, no second connection after each group.

Compiler SHA-256 `b442c93c1886ce54aed93415fa5cf2597447f93d72daecc2fcd92813f515e0af`; static ELF SHA-256 `285fb8bcdffa20054ffaab8e01a13c67f73fffddb809a4f52616d0dfa033e3fa`; TLS archive SHA-256 `d9a4841d8ef75e07b3368eba7b807633062fc2f7db82dc6148249639a4379aba`. Offline archive scratch 96 MiB removed. The original native proof used the independently checked earlier root pin and preceded the corrected same-snapshot application lock; the latter is required for direct Git package installation.

Authoritative external same-snapshot gate: source commit `2ed83e615e8d610656d9cceb45221002a0f5397c`; real `git_package` install generated a v3 application lock with `http` root and `https` subdir rows at that identical immutable SHA, sharing one source checkout. Strict external package check (9 modules, 306 functions, 39 structs), ordinary directory native `build-bin .` (not single-file), Linux x64 static Kiri all 12 modes and 20 repeat sessions passed. Compiler SHA-256 `78d4c3a3adfe1d3e83f0101624c6ac42db0dc643cfa991bad08e19ae28d19710`; ELF SHA-256 `f0b7aaf8228fd5ac76c80a0470cdd12598872003cc84809e1fe8cfa478b927f6`; exact TLS archive unchanged `d9a4841d8ef75e07b3368eba7b807633062fc2f7db82dc6148249639a4379aba`. Own 96 MiB build scratch removed, shared installed cache preserved.

For cold-cache historical branch installation use Wang main [a1e0a916](https://github.com/neko233-com/wang-mig/commit/a1e0a91605b6e08c029f0044db3138517bb25dff) or newer with explicit `--reachable`; it proves the exact requested commit is an ancestor of the unchanged authorized named branch within depth 512, without moving locks or acquiring arbitrary SHA. Older compilers remain tip-exact only. Root and child application rows must still be the identical snapshot; deeper/unreachable history fails. The gate script uses this explicit option, no runtime changes.

## Explicit native fixed-length PUT streaming

`OpenFixedLengthPut` prepares a strict PUT head with exact caller-supplied
64-bit Content-Length (1 byte–6GiB), opens independently trusted TLS1.3
endpoint/name/DER CA, and dispatches the head once. `FixedLengthPut` is a
private-state owner: `Ready`, `Remaining`, `WriteWindow` (1–65,664 bytes,
≤remaining), `Finish`, `Abort`, `Error`, `UnknownOutcome`. Caller **must**
consume via Finish or Abort, never drop a live owner; no background work
or RAII cleanup claim. One absolute deadline includes connect/TLS/whole
stream/response; each accepted write flushes before counting. Short, excess,
oversize, timeout or abort closes and marks attempted dispatch uncertain;
no offending window, replay, reconnect or automatic redirect. Native Linux
x64 only verified; generic whole-body FetchBytesBounded cap unchanged.

Actual Wang1.0.10 compiler SHA256
`2dcb5f22773f6d4a134db167619eaa9b3b5f58f4fabc22b122f50b03136f3882`,
strict10 modules/371 functions/54 structs; Linux x64 native synthetic TLS1.3
14/14 (including 1,048,577 generated body bytes with fixed64KiB source, no
file; short/excess/oversize/abort/deadline/trust/name/scope/head mismatch/
truncation/response cap/redirect). ELF SHA256
`bcd685ab915fa97742f2ea88b024710ce3d48ffd57338477ca3189a2f6b6121f`,
archive SHA256 `9bda5bfc1e5182466f9e6c549024d1f9ea379581528a81cf1ae3f8aca7ab0292`.
19MiB owned scratch deleted; external direct private pipe read, reflection
write and construction rejected; reflection enumeration hides pipe.
`RunFixedPutGate.sh <exact-public-pin>` reuses explicitly supplied reviewed
compiler/TLS archives, two idle Kiri checks, only synthetic data.
No real service, full large-body performance, Windows/macOS TLS or HTTP2/3.
[English API](docs/api/en/index.html) | [中文API](docs/api/zh-CN/index.html)

Exact public `ec19cda03c975cf88c085ef19447426253bcdcb7` root+HTTPS
acquired in fresh v3 four-row consumer with S3 source ee0843d root+HTTPS.
Strict12 modules/482 functions/75 structs; actual VM no-network preflight.
Lock unchanged SHA256
`ca082216f73545c5d8c29b5b3940485448320063733a13a26b1c79eb5abb8dca`.
Installed HTTP child API20 entries/10 reviewed matches direct entries and
deterministic EN/ZH Check; provenance inventory SHA256
`dd667694117e22fbfe8ce95145c44ea04f06a20d2db3fbd9f2558d34d0e729c9`.
1.6MiB owned cold scratch cleaned; native14/14 separate source proof above.

- `FetchPutBytesWithContinue(url,headers,body,endpoint,trustedName,caDer,timeoutMs,maxResponseBytes)`: explicit verified TLS1.3 PUT only, optional one bodyless HTTP/1.1 100 response and strict final; no Expect, redirect, replay, or generic interim. Reject framing headers/interim duplicates, 101/103, missing final, duplicate final Location. Ordinary FetchBytesBounded unchanged. Actual independent Linux x64 Kiri synthetic 12/12, wrong CA/name no HTTP; strict10/377/54, compiler SHA2dcb5f22773..., ELF SHA256 1f0a432d1e09b043126b999d4a2ecdd6e1365e6fe962142f8b4e65d6e8321d94. Run `scripts/RunContinueGate.sh <exact-public-pin>` with reviewed compiler/archive; no real service.
- 显式 HTTPS PUT 允许严格的一次无正文100临时响应，不转发临时头、不跳转或重放；普通接口保持严格。独立 Linux x64 12/12，非真实服务证明。

- `OpenFixedLengthPutWithContinue`: same exact 1 byte–6GiB fixed-length private TLS session, <=65664-byte windows and one deadline; explicit optional single bodyless100 before strict final, including arrival before streamed body. No Expect, reconnect, replay, redirect or generic interim; Finish/Abort mandatory. Ordinary OpenFixedLengthPut rejects interim. Actual independent Linux x64 Kiri synthetic19/19 including generated1MiB+1, short/excess/window/abort/deadline/trust/scope and default refusal. Strict10/380/54; ELF SHA256 e8a982947344628ae90114b4f7d44b4ecf2f8ba3e863cca213a766351b248ba0. Reproduce `scripts/RunFixedContinueGate.sh <exact-public-pin>` with reviewed compiler/TLS archives.
- 固定长度 TLS PUT 显式允许一次无正文100；原有接口仍严格拒绝；单期限及窗口、无重放，实际 Linux x64 19/19（含1MiB+1合成数据）。

Fresh exact v3 four-row consumer HDFS82f2e513d2583a97b26a1ff5c895c853a550765b and HTTP9697fb051a748dc016437ac3d7295254a0d5a1cb root/HTTPS rows, strict12/441/66; VM no-network oversized declared length refusal. Lock unchanged SHA256 3e34d032a9c003b7c32ac91ff99725d0af77ff58d13563b7d7ed6d555e49d86c. Installed child API HDFS13/6 and HTTP22/12 exactly direct entries, deterministic EN/ZH Check; inventories 05b96fc9b543aa23f205a854c42a16be3995a0a0c9286bd4e725539c37997058 and ebbb992ea3626718249a6ad87da0d9e3e3f5eb2d87e6c8514f7f5c94de120842. Cold cache1.5MiB cleaned; actual native15/19 separate exact source proofs, no live service.

### Stock official provider acceptance driver

The fixture defaults to explicit `CWANG=0`, rejects even empty external TLS
archive variables, acquires the reviewed source lock separately, and builds
with a PATH containing only approved Git (allowed for package custody), clean
HOME and only the isolated package cache; no C/compiler/download tool on PATH. The actual
Wang child receives only CWANG=0 and empty PATH. No fallback, retry or
archive build is performed; a missing stock provider is a failed/unavailable
acceptance gate, not a reason to switch mode. `CWANG=1` plus explicitly
reviewed archive paths selects historical transitional compatibility only.
Default independent acceptance uses an explicitly reviewed prebuilt Linux
amd64 peer (`WANG_GATE_PEER` absolute path and `WANG_GATE_PEER_SHA256`); if
missing, the optional fixture reports unavailable, never silently compiles.
A maintainer may explicitly select `WANG_GATE_PREPARE_PEER=1` for a separate
synthetic peer preparation run (no Go dependency downloads). Go/openssl/Docker
are independent test-driver tools, not Wang application build/runtime
dependencies; no live cluster.
Stock provider actual receipt remains separate until verified; historical
external-provider results are not stock0 proof.

### Actual compiler-owned stock0 TLS runtime

Exact HTTP root+HTTPS source `a3198675fd51ebab46e8937aa89146b9d3f8c519`,
Wang bundled provider compiler1.0.10 SHA256
`2d636f80a6e14828cda58fc3a7c2a3969fafdee011d8b35389d59b47abb70acf`.
Explicit CWANG=0, exact committed source exported independently, isolated
ordinary local-path manifest adapter only; clean HOME and empty PATH check
and cross-build, no operator archive, no system C compiler. Native Linux
amd64 ELF SHA256 `3424d09d639e235762850995cdf31bfb9c0c989c3d674b09b0d7831387519c8b`;
independent prepared Go peer SHA256
`87cfe54e6ace96ec3d417d25b1be98355d718ea8180d7094b3183d1e13e3bda1`, actual
12/12 local TLS1.3 modes, wrong CA/name, ALPN/framing, deadlines, truncation,
redirect refusal and 20 same-process repeated sessions with no replay.
Actual child only CWANG=0/PATH empty in network-none Kiri ARM64 Linux host
with amd64 target execution; no physical x64 throughput, live service, user
credentials, Windows/macOS or other HTTPS profile proof. Strict10/385/54.

**Separate typed-cache gap:** the same exact installed v3 root+HTTPS graph
resolved2 and passed strict10/385/54, but clean empty PATH build failed before
link with `E_GIT_PACKAGE_SCOPE cannot run Git for the typed dependency cache`.
This distinguished Git package-custody dependency from the compiler. The
owner explicitly permits external Git for package custody; no hosted compiler
or external native provider is permitted. The direct source proof alone was
not typed-cache acceptance. Optional maintainer reproducer
`https/scripts/RunDirectStockGate.sh <exact-source-pin>` requires explicit
CWANG=0, reviewed compiler + SHA (`WANG_GATE_COMPILER`,
`WANG_GATE_COMPILER_SHA256`) and prebuilt independent peer + SHA; no compiler
archive. Git only prepares the exact local source archive externally, and
independent test tools only generate synthetic certs and run the peer. Typed `RunNativeGate.sh` now restricts PATH to one approved Git executable
for exact custody; no compiler or provider tool on PATH.

Exact typed installed follow-up: root+HTTPS at a3198675, unchanged v3 lock
SHA256 `fc927f2c1cce374b47de270e74db2bb8fbc7d8aa14a7f90e7fdec96395a63d0c`.
Stock0 clean HOME, restricted PATH only approved `/usr/bin/git` alias (Apple
Git 2.54.0), strict10/385/54 and build succeeded without CC/clang/Zig/downloader
or external archive. `cmp` byte-identical ELF
`3424d09d639e235762850995cdf31bfb9c0c989c3d674b09b0d7831387519c8b` to already
executed 12/12 peer artifact. No duplicate native run required; actual child
still empty PATH and no Git process. This closes this exact HTTP typed stock
build with owner-permitted Git, not other TLS profiles or platforms.

Canonical source migration: strict primary retirement compiler 19f2689062bb ownership clean on exact local same-candidate root/child; independent private-owner refusal actual. Historical native/peer receipts retain their exact versions.

## Exact canonical installed source receipt

Exact public source efa2511f6d8a63b89f3a1be14b043e4e487c2206, three-row same-source v3 lock 1b013645116cce24c0519c2050a1daf0afc581ab5c902543846ea2efd9ea375f, strict retirement19f2689 10/307/48 ownership clean and lock unchanged, Git-only PATH/network denied after acquisition. No new native/peer claim.

## Explicit HTTP/1.1 options adapter

```wang
const options = Json.Parse(r#"{"proto":"1.1","method":"POST","timeoutMs":1200,"maxResponseBytes":1024}"#);
const result = WangHttps.FetchHttp11Options(url, options, headers, body, endpoint, trustedName, caDer);
```

All four fields are required; the already-parsed JSON object must have exactly these four keys and correct types. Timeout is an integer in 1–60000 ms and wire response cap an integer in 1–4194304 bytes. `proto` must be exactly `1.1`; the method and typed headers/body, trusted numeric IPv4:port endpoint, matching SAN identity and explicit one DER root are checked by the existing `FetchBytesBounded` path before connection. Unknown fields (including redirect, decompress and default-roots options), Auto/H2/H3, missing/wrong types and out-of-range limits fail closed with no dispatch. This does not add a raw JSON duplicate-key decoder. No automatic redirect, replay, default trust, plaintext fallback, or general streaming. Returns the same owned binary `BoundedBinaryFetchResult`, including `TransportOk` and `UnknownOutcome`; it is not a replacement or parity claim for the language's `Net.HttpFetch`.

**Actual scoped development receipt (Mac ARM64 Wang 1.1.0).** Released compiler SHA256 `c91f029a0c06ccb59a06b695a1cb67923c8db8f04a6536876f4df45727f9c72c`, exact same-source root/HTTPS local-path graph, CWANG=0 and empty PATH, strict ownership (10 modules, 393 functions, 54 structs). Native fixture `tests/Http11Options.wang`: 12 invalid-option assertions in one process, independently observed zero loopback accepts/application requests; one new explicit HTTP/1.1 TLS1.3 exchange with negotiated `http/1.1`, exact four-byte binary request/response, one accept and one application request, no replay. Both exited 0 with empty stderr; isolated scratch and synthetic certs removed. Native Mach-O SHA256 `5c96d5e8326076b1da6cf4f4ee0fd980e306994c4b4a8da1185e8ac6600ac5c0` (7,252,944 bytes). Separate prerequisite on unchanged source: three actual local exchanges (one verified explicit CA/name success, wrong CA and name each refused before application dispatch). No full historical suite, installed Git consumer, VM/WBC, other target, live service, system trust, or performance claim.
