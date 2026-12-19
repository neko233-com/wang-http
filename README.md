# wang-http

Offline HTTP/1.1 request and response builders with deterministic headers, segment router (`:param`, `*`) and target query parsing.

- `FetchFollow`: follows up to N redirects (301/302/303 -> GET, 307/308 preserve method/body), resolves absolute/root-relative/path-relative Location; loopback tested.
