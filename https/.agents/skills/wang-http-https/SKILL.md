---
name: wang-http-https
description: Use explicit native Linux x64 TLS1.3 HTTPS with bounded binary HTTP framing, independent trusted endpoint and one DER CA.
---

- Package `wang-http-https`, entry `src/Lib.wang`; parent `http` comes from the same exact repository snapshot. Use `git_package` with `subdir = "https"`; install an exact reviewed commit with `--reachable` on the authorized named branch (Wang a1e0a916 or newer, max depth 512) and keep both root/child v3 application lock rows. Do not commit a self-referential child lock. Actual external installed proof `2ed83e615e8d610656d9cceb45221002a0f5397c` uses ordinary project `build-bin .` (not single-file). Read README and source signatures first.
- `FetchBytesBounded` requires URI host matching an independently configured TLS name, canonical separately trusted IPv4:port and one DER CA; no DNS or trust bypass. No plaintext fallback, redirects or automatic replay. Do not log authorization, credentials, keys, or response bodies.
- Check `TransportOk`, HTTP `Response.Ok`, owned `Response.Body`, and `UnknownOutcome`; after attempted dispatch failures must be reconciled before issuing another request. One socket per call; 1 MiB request, 4 MiB wire response, 16KiB TLS windows, 1–60000 ms deadline. Close-delimited requires authenticated close-notify.
- Only explicit linked native `x86_64-unknown-linux-musl` supported, no VM/WBC/Mac/Windows TLS acceptance. Keep actual archive input from same trusted compiler source, no downloads or unsafe fallbacks. Use `wang check --ownership` for pure check; use `./scripts/RunNativeGate.sh <reviewed exact public commit>` for actual local independent Go TLS1.3 proof, never GitHub Actions. The gate owns and cleans only scratch keys/builds/loopback peer.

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
