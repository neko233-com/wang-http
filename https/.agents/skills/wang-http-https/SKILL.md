---
name: wang-http-https
description: Use explicit native Linux x64 TLS1.3 HTTPS with bounded binary HTTP framing, independent trusted endpoint and one DER CA.
---

- Package `wang-http-https`, entry `src/Lib.wang`; parent `http` comes from the same exact repository snapshot. Use `git_package` with `subdir = "https"`; install an exact reviewed commit with `--reachable` on the authorized named branch (Wang a1e0a916 or newer, max depth 512) and keep both root/child v3 application lock rows. Do not commit a self-referential child lock. Actual external installed proof `2ed83e615e8d610656d9cceb45221002a0f5397c` uses ordinary project `build-bin .` (not single-file). Read README and source signatures first.
- `FetchBytesBounded` requires URI host matching an independently configured TLS name, canonical separately trusted IPv4:port and one DER CA; no DNS or trust bypass. No plaintext fallback, redirects or automatic replay. Do not log authorization, credentials, keys, or response bodies.
- Check `TransportOk`, HTTP `Response.Ok`, owned `Response.Body`, and `UnknownOutcome`; after attempted dispatch failures must be reconciled before issuing another request. One socket per call; 1 MiB request, 4 MiB wire response, 16KiB TLS windows, 1–60000 ms deadline. Close-delimited requires authenticated close-notify.
- Only explicit linked native `x86_64-unknown-linux-musl` supported, no VM/WBC/Mac/Windows TLS acceptance. Keep actual archive input from same trusted compiler source, no downloads or unsafe fallbacks. Use `wang check --ownership` for pure check; use `./scripts/RunNativeGate.sh <reviewed exact public commit>` for actual local independent Go TLS1.3 proof, never GitHub Actions. The gate owns and cleans only scratch keys/builds/loopback peer.
