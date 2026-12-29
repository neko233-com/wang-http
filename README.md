# wang-http

English | [简体中文](README-CN.md)

HTTP/1.1 client and server helpers in Wang. Includes deterministic request and response builders, segment routing, redirects, URL-encoded forms, multipart uploads, streaming file responses, ETag validation and gzip negotiation. No FFI declarations or Node.js dependencies.

## Service mode

Use a [Wang](https://github.com/neko233-com/wang-mig) VM with `wang run --service` support. The stock Wang 1.0.7 release does not include the service primitives. Client and negotiation tests run on the VM and native backend. Server I/O requires the explicit service-enabled VM. Only enable this mode for trusted source.

```toml
[dependencies]
httpx = { git = "https://github.com/neko233-com/wang-http", tag = "v0.2.0" }
```

Run `wang get --update` from the package root. Save the following as `Main.wang` and run `wang run --service Main.wang`.

```wang
import httpx;

fn main() {
    const port = httpx.Listen("127.0.0.1:6882");
    AssertEq(Json.Type(port), "int");
    while (true) {
        const req = httpx.Accept(500);
        if (Json.Type(req) == "object") {
            const reply = Json.Parse(r#"{"status":200,"data":{"ok":true},"gzip":true}"#);
            httpx.Reply(req, reply);
        }
    }
}
```

| API | Contract |
| --- | --- |
| `Listen(address)`, `Accept(timeoutMs)` | One listener per process. Returns the bound port. The accept timeout is in milliseconds. Timeout returns JSON null. |
| `Header(req,name)`, `MatchRoute(req,pattern)` | Requests contain rid, method, path, query, peer, headers and length. Header lookup is case-insensitive. Match paths using `:id` and single-segment `*`. Returns a parameter object or null. Dispatch methods separately. |
| `ReadJson(req,limit)` | Byte limit up to 16 MiB. Empty body returns an empty object. Invalid, oversized or null JSON returns null. |
| `Multipart(req,dir,maxFiles,maxBytes)` | Authorize first, check total Content-Length and create a dedicated empty directory. The runtime writes numbered files with a per-file byte limit. Returns fields and an ordered files array containing name, field, path and bytes. Treat client filenames as untrusted metadata. Publish or clean up successful files and remove the temporary directory. |
| `Static(req,root)` | Builds a GET/HEAD response descriptor for public web files. Maps / to index.html. Rejects hidden segments, traversal, encoded delimiters, symlink redirects and unsupported assets. |
| `PrepareReply(req,res)`, `Reply(req,res)` | Prepare without I/O or send the prepared response. Read each body at most once and reply exactly once. Successful replies return JSON true, invalid handles return null. |

Use a numeric `status`, optional `headers` and exactly one payload key. Use `data` for JSON, `text` for text or `file` for an authorized local file. Never use untrusted input as a response descriptor or a file path. A complete `etag` supports If-None-Match and If-Range. Streaming file responses accept single byte ranges and return 206 or 416. Set `gzip: true` to negotiate compression. Range responses stay uncompressed.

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

[Generated bilingual API reference](docs/API.html) covers all 28 public functions and methods of the main module. Regenerate from source with `wang run tools/GenerateApi.wang` in the repository root.

### Outbound framing and redirect policy

`RenderRequest` and `RenderResponse` return an empty string for invalid method/target/status/reason, invalid or duplicate header names, CR/LF injection or unsupported transfer framing. The library computes Content-Length; POST/PUT/PATCH with no body emits zero. Bodyless status responses cannot contain payload. `Fetch` validates the URI and headers before socket connection, defaults to port 80, builds query-only targets correctly, and rejects Host mismatches, Upgrade, Expect, proxy connection/authorization or non-close Connection headers. URL targets are ASCII URI references with percent escapes; use encoded values. The redirect resolver uses the Wang URI module, accepts only the same HTTP host/port, strips fragments, retains HEAD and drops body-specific headers when switching to GET. This does not authorize arbitrary initial endpoints; applications must restrict user-controlled destination URLs themselves.


2026-12-29: canonical Wang `const` declaration migration. Current Mac arm64
compiler passed strict VM/native targeted suites 26/26 each. This receipt
does not add production transport, TLS or cross-platform guarantees.
