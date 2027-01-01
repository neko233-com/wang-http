---
name: wang-http-https
description: Use explicitly qualified native TLS1.3 HTTPS with bounded binary HTTP framing, independent trusted endpoint and one DER CA.
---

- Package `wang-http-https`, entry `src/Lib.wang`; parent `http` comes from the same exact repository snapshot. Use `git_package` with `subdir = "https"`; install an exact reviewed commit with `--reachable` on the authorized named branch (Wang a1e0a916 or newer, max depth 512) and keep both root/child v3 application lock rows. Do not commit a self-referential child lock. Actual external installed proof `2ed83e615e8d610656d9cceb45221002a0f5397c` uses ordinary project `build-bin .` (not single-file). Read README and source signatures first.
- `FetchBytesBounded` requires URI host matching an independently configured TLS name, canonical separately trusted IPv4:port and one DER CA; no DNS or trust bypass. No plaintext fallback, redirects or automatic replay. Do not log authorization, credentials, keys, or response bodies.
- Check `TransportOk`, HTTP `Response.Ok`, owned `Response.Body`, and `UnknownOutcome`; after attempted dispatch failures must be reconciled before issuing another request. One socket per call; 1 MiB request, 4 MiB wire response, 16KiB TLS windows, 1–60000 ms deadline. Close-delimited requires authenticated close-notify.
- Historical explicit linked native `x86_64-unknown-linux-musl` gate, plus the scoped Mac ARM64 stock0 HTTP/1.1 options receipt below. No VM/WBC/Windows or unqualified profile acceptance. Keep actual archive input from same trusted compiler source, no downloads or unsafe fallbacks. Use `wang check --ownership` for pure check; use `./scripts/RunNativeGate.sh <reviewed exact public commit>` for actual local independent Go TLS1.3 proof, never GitHub Actions. The gate owns and cleans only scratch keys/builds/loopback peer.

- Current source `ec19cda03c975cf88c085ef19447426253bcdcb7` adds
  `OpenFixedLengthPut` and private-state `FixedLengthPut`. Explicit exact
  int64 Content-Length 1 byte–6GiB, per-window1–65,664 bytes, one absolute
  deadline, independent trusted TLS name/endpoint/DER CA. Always consume
  via Finish or Abort; no drop-cleanup claim. Invalid/short/excess/cancel
  closes, attempted head means unknown; no arbitrary replays/redirect.
  Whole-body FetchBytesBounded cap unchanged. Actual native Linux x64
  synthetic14/14, 1MiB+1 generated bounded transfer, direct/reflection
  private pipe denied. `scripts/RunFixedPutGate.sh <pin>` uses explicit
  frozen compiler/trusted archives, no rebuild. Child bilingual API20/10.
- Exact cold four-row consumer with S3 ee0843d and HTTP ec19cda installed
  both root+HTTPS rows; strict12/482/75, VM no-network preflight, lock
  SHA256 `ca082216f73545c5d8c29b5b3940485448320063733a13a26b1c79eb5abb8dca`
  unchanged. Child installed API20/10 exact direct inventory, receipt SHA
  `dd667694117e22fbfe8ce95145c44ea04f06a20d2db3fbd9f2558d34d0e729c9`.

- `FetchPutBytesWithContinue(url,headers,body,endpoint,trustedName,caDer,timeoutMs,maxResponseBytes)`: explicit verified TLS1.3 PUT only, optional one bodyless HTTP/1.1 100 response and strict final; no Expect, redirect, replay, or generic interim. Reject framing headers/interim duplicates, 101/103, missing final, duplicate final Location. Ordinary FetchBytesBounded unchanged. Actual independent Linux x64 Kiri synthetic 12/12, wrong CA/name no HTTP; strict10/377/54, compiler SHA2dcb5f22773..., ELF SHA256 1f0a432d1e09b043126b999d4a2ecdd6e1365e6fe962142f8b4e65d6e8321d94. Run `scripts/RunContinueGate.sh <exact-public-pin>` with reviewed compiler/archive; no real service.
- 显式 HTTPS PUT 允许严格的一次无正文100临时响应，不转发临时头、不跳转或重放；普通接口保持严格。独立 Linux x64 12/12，非真实服务证明。

- `OpenFixedLengthPutWithContinue`: same exact 1 byte–6GiB fixed-length private TLS session, <=65664-byte windows and one deadline; explicit optional single bodyless100 before strict final, including arrival before streamed body. No Expect, reconnect, replay, redirect or generic interim; Finish/Abort mandatory. Ordinary OpenFixedLengthPut rejects interim. Actual independent Linux x64 Kiri synthetic19/19 including generated1MiB+1, short/excess/window/abort/deadline/trust/scope and default refusal. Strict10/380/54; ELF SHA256 e8a982947344628ae90114b4f7d44b4ecf2f8ba3e863cca213a766351b248ba0. Reproduce `scripts/RunFixedContinueGate.sh <exact-public-pin>` with reviewed compiler/TLS archives.
- 固定长度 TLS PUT 显式允许一次无正文100；原有接口仍严格拒绝；单期限及窗口、无重放，实际 Linux x64 19/19（含1MiB+1合成数据）。

Fresh exact v3 four-row consumer HDFS82f2e513d2583a97b26a1ff5c895c853a550765b and HTTP9697fb051a748dc016437ac3d7295254a0d5a1cb root/HTTPS rows, strict12/441/66; VM no-network oversized declared length refusal. Lock unchanged SHA256 3e34d032a9c003b7c32ac91ff99725d0af77ff58d13563b7d7ed6d555e49d86c. Installed child API HDFS13/6 and HTTP22/12 exactly direct entries, deterministic EN/ZH Check; inventories 05b96fc9b543aa23f205a854c42a16be3995a0a0c9286bd4e725539c37997058 and ebbb992ea3626718249a6ad87da0d9e3e3f5eb2d87e6c8514f7f5c94de120842. Cold cache1.5MiB cleaned; actual native15/19 separate exact source proofs, no live service.

<!-- wang-cwang-policy:v2 -->
## Native dependency policy

- Default validation and final acceptance for every official Wang library/feature, including optional TLS, H2, H3 and QUIC, require explicit `CWANG=0` with compiler-shipped verified target providers. No user-installed external archive, native library or C toolchain for official features. Prefer only affected VM/WBC or supported stock native tests.
- Never silently set `CWANG=1` or retry using a hosted toolchain after a stock failure. Unset transitional behavior or a link-only artifact is not proof of stock native execution. Report unsupported targets and actual gaps honestly.
- `CWANG=1` is restricted to an explicitly selected user-supplied foreign C ABI, dynamic library or external provider. Current official adapters that still need a separately supplied archive may have explicitly selected `CWANG=1` transitional compatibility receipts only; this is not final/default acceptance. Keep exact pins and do not broaden runtime/platform claims.
- This official optional native adapter must ultimately work in stock `CWANG=0` with compiler-owned target providers. Its current external-archive `CWANG=1` gate, if any, is transitional only; do not claim stock native, VM/WBC TLS or unstaged platforms until actually verified.
<!-- /wang-cwang-policy:v2 -->

- Actual official compiler-owned stock0 direct-source TLS runtime 12/12 + 20 same-process repeats (HTTP a3198675, compiler2d636f80, ELF3424d09d, independent peer; exact hashes in README). Clean HOME/PATH, no operator archives, Linux amd64 target on ARM64 Kiri only. Separate typed installed root+HTTPS strict10/385/54 but clean PATH build fails E_GIT_PACKAGE_SCOPE cannot run Git for typed cache; do not bypass. `RunDirectStockGate.sh` optional maintainer source archive fixture, no typed-cache acceptance.

- Owner permits external Git solely for package source acquisition/custody. Typed stock0 gate PATH contains only approved Git, clean HOME/isolated exact source cache; no C/compiler/provider/downloader tool, actual child PATH empty. No fallback or custody weakening.
- Exact typed root+HTTPS stock0 build after owner Git allowance: unchanged lock fc927f2c..., strict10/385/54, byte-identical native ELF3424d09d to actual12/12 TLS peer; no repeat. Empty PATH historical failure was Git custody, not provider.

- Canonical source `efa2511f6d8a63b89f3a1be14b043e4e487c2206`: use `WangHttps` and `WangHttp` same-source dependency, strict primary retirement compiler19f2689 ownership clean. Actual historical peer receipts stay exact; no new peer/native run claimed.

- `FetchHttp11Options` closes the already-parsed JSON option object to four mandatory fields: proto strictly `1.1`, method string, timeout integer 1–60000 ms, cap integer 1–4194304 wire bytes. Separate owned typed header map/body and explicit trusted IPv4 endpoint/name/DER; delegate existing checked transport, no retry/redirect/decompress/default roots/automatic protocol fallback. This is not the language `Net.HttpFetch`. Actual released Mac ARM64 Wang 1.1.0 CWANG0 strict10/393/54, native options 12 negative assertions zero independent accepts, one exact binary TLS1.3/H1 exchange no replay. No old suite, installed consumer, VM/WBC, other target or system trust claim.
