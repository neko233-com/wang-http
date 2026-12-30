# wang-http-cooperative / 本地协作式 HTTP

Optional explicit native readiness cohort, moved out of the root HTTP package. Import the `HttpCooperative` alias from a same-snapshot lock (`git_package` `subdir="cooperative"`) and use `HttpCooperative.CooperativeLocalRequest`, `HttpCooperative.CooperativeLocalBatch`, `HttpCooperative.FetchManyLocalCooperative`. Result rows remain `WangHttp.BoundedBinaryFetchResult`. See [bounds and actual evidence](../docs/CooperativeLocal.md). Root WBC consumers must not install this native-only child unless targeting a supported native execution path. No automatic fallback.

显式原生就绪循环，使用同一源码快照的可选 `cooperative` 子包；不是语言协程、TLS 或生产服务。普通根包不再包含原生专用就绪接口。

Exact consumer manifest (entry `Main.wang`, copy `tests/CooperativeLocalGate.wang` and change its first import to `import HttpCooperative;`):

```toml
[package]
name = "cooperative-gate"
version = "0.1.0"
entry = "Main.wang"
[dependencies]
WangHttp = { git = "https://github.com/neko233-com/wang-http", branch = "main" }
HttpCooperative = { git_package = { origin = "https://github.com/neko233-com/wang-http", branch = "main", subdir = "cooperative" } }
```

Use an isolated consumer directory, explicit reviewed full commit and fresh cache, `CWANG=0 wang get . --install HttpCooperative --commit <exact> --reachable`; verify two v3 rows share the exact pin. Disable network after acquisition, `CWANG=0 wang check .` and `CWANG=0 wang build-bin . --target macos -o <owned-out>`. Run `python3 tests/CooperativeLocalPeer.py <owned-out>/cooperative-gate good good32` from this package source. Python is independent maintainer test only, not user application dependency.

Exact installed actual receipt: source `90d44885016b7192e294e630d5f50eeb5d052405`, compiler `09803fa81da7b752a2cfe614bfb803eafa09d39b3b8a08ba068ea1d35592686e`; fresh two-row v3 lock SHA `a22cdfc62532c2a2d44fea3dd5bf9be11234e81f91e04fde3ecc1a7d5a5fb925`, unchanged with Git network denied. Strict 10 modules/296 functions/46 structs, ownership clean. Distinct stock Mac arm64 binary `c54f8e0886955e4b9878cd96f06535fa89ece95c82d99de54d31383774790d6e` actual independent peer `good32`: 32/32 requests, real peak32, sampled client one thread over16 samples. Direct-source 8/32 separately recorded; no broad repeat, no WBC/TLS or real provider claim.

Canonical migration: exact current local root/child graph strict ownership clean 8/282/46 on retirement compiler 19f2689062bb. Prior native loopback peer receipts retain their exact source/version; no new native claim.

## Exact canonical installed source receipt

Exact public source efa2511f6d8a63b89f3a1be14b043e4e487c2206, three-row same-source v3 lock 1b013645116cce24c0519c2050a1daf0afc581ab5c902543846ea2efd9ea375f, strict retirement19f2689 10/307/48 ownership clean and lock unchanged, Git-only PATH/network denied after acquisition. No new native/peer claim.
