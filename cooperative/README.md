# wang-http-cooperative / 本地协作式 HTTP

Optional explicit native readiness cohort, moved out of the root HTTP package. Import the `cooperative` alias from a same-snapshot lock (`git_package` `subdir="cooperative"`) and use `cooperative.CooperativeLocalRequest`, `cooperative.CooperativeLocalBatch`, `cooperative.FetchManyLocalCooperative`. Result rows remain `http.BoundedBinaryFetchResult`. See [bounds and actual evidence](../docs/CooperativeLocal.md). Root WBC consumers must not install this native-only child unless targeting a supported native execution path. No automatic fallback.

显式原生就绪循环，使用同一源码快照的可选 `cooperative` 子包；不是语言协程、TLS 或生产服务。普通根包不再包含原生专用就绪接口。

Exact consumer manifest (entry `Main.wang`, copy `tests/CooperativeLocalGate.wang` and change its first import to `import cooperative;`):

```toml
[package]
name = "cooperative-gate"
version = "0.1.0"
entry = "Main.wang"
[dependencies]
http = { git = "https://github.com/neko233-com/wang-http", branch = "main" }
cooperative = { git_package = { origin = "https://github.com/neko233-com/wang-http", branch = "main", subdir = "cooperative" } }
```

Use an isolated consumer directory, explicit reviewed full commit and fresh cache, `CWANG=0 wang get . --install cooperative --commit <exact> --reachable`; verify two v3 rows share the exact pin. Disable network after acquisition, `CWANG=0 wang check .` and `CWANG=0 wang build-bin . --target macos -o <owned-out>`. Run `python3 tests/CooperativeLocalPeer.py <owned-out>/cooperative-gate good good32` from this package source. Python is independent maintainer test only, not user application dependency.
