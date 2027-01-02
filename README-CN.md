# wang-http

[English](README.md) | 简体中文

用 Wang 编写的 HTTP/1.1 库。客户端提供请求和响应构造器、段路由、明文 HTTP、表单和重定向，服务端通过 Wang 语言原语监听、收发 JSON、接收 multipart 上传和流式发送文件。库没有 FFI 声明和 Node.js 依赖。

## 服务端

需要带 `wang run --service` 的 [Wang](https://github.com/neko233-com/wang-mig) 解释器。Wang 1.0.7 正式包没有这些服务原语。普通 VM 和原生测试覆盖 HTTP 协商及客户端，新的服务 I/O 只在显式启用服务能力的 VM 中运行。仅对可信的源代码启用服务模式。

```toml
[dependencies]
WangHttp = { git = "https://github.com/neko233-com/wang-http", branch = "main" }
```

在包根目录运行 `wang get . --install WangHttp --commit <reviewed-full-commit> --reachable`。把以下源码保存为 `Main.wang`，执行 `wang run --service .`。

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

| 入口 | 约定 |
| --- | --- |
| `Listen(address)` / `Accept(timeoutMs)` | 监听成功返回实际端口。等待时间单位为毫秒，超时返回 JSON null。每个进程有一个当前监听器。 |
| `Header(req,name)` / `MatchRoute(req,pattern)` | 会话请求包含 rid、method、path、query、peer、headers、length。请求头查找不区分大小写。路径模式支持 `:id`、单段 `*`，命中返回参数对象，未命中返回 null。按 method 分派由应用控制。 |
| `HeaderExact(req,name)` | 可选的字面字段查找，调用方提供已小写规范化的扁平字符串请求头映射，支持含点号的字段名。缺失、空值、非支持结构或超出查找限制均返回空字符串（120 个成员、序列化 UTF-8 393216 字节、键名 128 字节、选中值 8192 字节）。不做规范化、路径回退、重复项处理、请求头真实性/校验或传输策略；普通不区分大小写的服务端读取仍用 `Header`。 |
| `ReadJson(req,limit)` | 限制字节数，最大 16 MiB。空正文返回空对象，超过限制、格式错误或 JSON null 返回 null。 |
| `Multipart(req,dir,maxFiles,maxBytes)` | 先鉴权，检查总 Content-Length，创建请求专属空目录。按文件顺序写入编号文件，maxBytes 限制每个文件。返回 fields 和 files 数组（name、field、path、bytes）。客户端文件名仅作元数据。应用负责成功后的发布或清理及删除空目录。 |
| `Static(req,root)` | 返回静态响应描述。根目录只放公开网页资源。支持 GET/HEAD，`/` 对应 index.html。拒绝隐藏段、路径逃逸、编码分隔符、链接跳转和非前端格式。 |
| `PrepareReply(req,res)` / `Reply(req,res)` | 前者离线准备响应，后者实际发送。每个请求只能读取一次正文并回复一次。发送成功返回 JSON true，失效的 rid 返回 null。 |

响应描述需要 `status`，可附带 `headers`。用 `data` 保存 JSON 载荷，`text` 保存文本，`file` 保存应用已授权的文件路径。三者只指定一种。禁止把用户输入作为响应描述或文件路径。传入完整的 `etag` 时支持 If-None-Match 与 If-Range。文件默认单段 Range 流式发送，返回 206 或 416。显式设置 `gzip: true` 才协商压缩，分段响应不压缩。

强 `etag` 由调用方提供，标识选定表示及其内容编码对应的确切内容。`PrepareReply` 在请求运行时编码之前判断条件，不会为动态 gzip 推导新标签。若动态响应的标签对应未编码表示，且该表示可接受，请显式设置 `gzip: false`；若提供不同内容编码的表示，调用方应先控制所选编码和确切内容字节，再于 `PrepareReply` 之前选定相应的不同强标签，而不是在条件判断后重写。仅选定标签并不能保证动态 gzip 字节可复现。弱标签不能用于有效的 `If-Range` 验证。参见 [RFC 9110 §8.8.3.3](https://www.rfc-editor.org/rfc/rfc9110.html#section-8.8.3.3) 和 [§13.1.5](https://www.rfc-editor.org/rfc/rfc9110.html#section-13.1.5)。这是根据源码整理的使用说明，不是新的运行时或提供者验收结论。

## 客户端和验证

`FetchFollow` 仅跟随同源 301、302、303、307、308 并限制重定向次数；跨源重定向会在第二次连接之前拒绝，防止转发凭证或请求正文。客户端仅支持明文 HTTP。生产 HTTPS 请在反向代理终止 TLS。`SetHeader` 和 `SetResponseHeader` 不区分大小写替换名称，会更新传入对象并返回一份头部独立的副本，链式写法应保留返回值。

```sh
wang check .
wang test tests
wang test --native tests
wang run --service tests/Service.wang
```

最后一条使用随机回环端口和项目 build 目录，覆盖静态 GET、ETag、分段、越界、gzip、JSON、文件上传及重复回复拒绝。

### 有界响应报文解析

`ParseResponse`、`Fetch` 接受单条 HTTP/1.0 或 HTTP/1.1 文本响应，总计最大 4 MiB、头部最大 64 KiB。拒绝无效状态行和响应头、非法或冲突 Content-Length、不支持的传输编码、长度和 chunked 同时存在、不完整分块、缺少零分块与结束行，以及结束分块之后的多余字节。相同的重复长度允许；合法 trailer 只校验，不返回。长度按 UTF-8 字节计算，不按字符数。拒绝时正文为空，`Ok=false` 并返回固定错误信息。HEAD 及无正文状态必须无载荷。尚未实现中间响应、协议升级、二进制正文流式读取、TLS、长期复用连接；未验证 UTF-8 字符被多个 socket 读取分开的场景。

[自动生成双语 API 文档](docs/API.html) 覆盖主模块 39 个公开函数与方法。在仓库根目录运行 `wang run tools/GenerateApi.wang` 即可重新生成。

### 出站报文与重定向约定

`RenderRequest`、`RenderResponse` 收到非法方法、目标、状态、原因、响应头、重复报文头、CR/LF 注入或不支持的传输编码时返回空串。库自行计算 Content-Length；POST/PUT/PATCH 空正文明确写零长度。无正文状态不得携带载荷。`Fetch` 在连接前校验 URI 和报文头，缺省端口为 80，支持仅含查询的目标；拒绝 Host 不匹配、Upgrade、Expect、代理连接或代理授权以及非 close 的 Connection。目标使用 ASCII URI（非 ASCII 值需百分号编码）。重定向使用 Wang URI 模块解析，仅允许相同 HTTP 主机与端口、去除 fragment、保留 HEAD，转 GET 时去除正文相关头部。应用仍须自行限制用户可控的初始目标地址。


2026-12-29：旧声明迁移到 `const`；当前 Mac arm64 编译器严格 VM/native 各 26/26。


2026-12-29：新增 FetchBounded，调用方独立提供允许的精确数字 IPv4:端口；不支持 DNS、HTTPS、重定向或自动重试。共享传输截止时间、字节上限、完整 UTF-8 解码；发送后故障 UnknownOutcome=true、关闭且不返回部分正文。Mac arm64 严格 VM/native 各 30/30，实际本地 TCP 验证拆分 UTF-8、截断、非 UTF-8、超限和超时；未验证外部服务/TLS/跨平台。双语 API HTML 已生成。

严格所有权修正：请求／响应头及有界轮询由所有者自身修改，错误头返回独立快照。严格包及调用者检查通过，受影响 HTTP 测试 VM/Native 各 23/23，本阶段未重跑服务端套件。

## 有界二进制 HTTP 客户端

`FetchBytesBounded` 支持原始请求和响应 `bytes`，用于 protobuf、小型资源和二进制协议；`ParseResponseBytes` 解析已有的完整报文。正文不经字符转码；响应头仍需有效 UTF-8。精确可信数字 IPv4 端点、1 MiB 请求、64 KiB 头部、最多 4 MiB 响应报文和 1–60000 ms 传输截止时间均保留。Content-Length 或完整 chunked 结束时立即关闭返回，不等待对端 EOF；无明确长度的关闭定界响应必须等待 EOF。拒绝已收到的多余字节、混用 TE/CL、无效 trailer 与截断，不返回部分正文，也不复用连接。发送后失败 `UnknownOutcome=true`，不自动重试或重定向。原有文本 API 保留 EOF 和 UTF-8 行为。

Mac VM/native 各 3 个新用例及 23 个受影响旧用例通过，严格所有权包和调用者检查通过；仅为本地小型 TCP 验证，不代表真实服务、TLS、跨平台或大资源流式下载。

HTTPS 独立纯策略：`PrepareHttpsBytesRequest` 检查独立可信域名/IP 身份及数字 IPv4:端口（端口必须与 URL 一致），生成原始 HTTP 请求但不联网。`NewBinaryFrameScan`、`AdvanceBinaryFrame`、`FinishBinaryFrame` 共享有界报文扫描和最终校验；每条响应使用独立且单调增长的缓冲区、固定上限及 HEAD 策略。根模块仍无 TLS 依赖，策略不能替代 TLS 认证。

独立的 [wang-http-https](https/README.md) 子包使用以上共享契约及同快照精确应用锁，实现原生 HTTPS TLS1.3。此前验证 Linux x64 musl 原生通道；新增 Mac ARM64 Wang 1.1.0 HTTP/1.1 选项接口的限定验收见子包文档。根包不引入 TLS，拒绝不安全信任和明文回退。

## 服务端响应描述校验

`PrepareReply` 在 `Reply` 消耗请求句柄前统一校验描述。不合法状态、请求头控制或载荷统一返回固定 500（`Invalid response`），保留已接收请求 ID，丢弃原描述字段。`text`（字符串）、`data`（含 null）、`file`（非空可信路径）只能指定零项或一项；204/205/304 不得有载荷字段。内联文本序列化后上限 4 MiB；可信文件仍由服务运行时流式发送，不代表构造 JSON 时的分配有界。

最多 120 个应用响应头、合计 60 KiB、字段名 ASCII token 128 字节、字段值 ASCII 8 KiB（允许 Tab）。拒绝不区分大小写的重复头、调用方传输定界及 hop-by-hop 字段。带点和纯数字的合法字段名按字面读取，不解释为 JSON 路径。输入描述不修改。自动 gzip 不可与调用方 Content-Encoding 并用。ETag 必须为有效引号实体标记，可带 W/，最长 1024 字节；引号内部逗号保留；Vary 按完整字段匹配。条件 304 不打开文件。单对象不支持重复 Set-Cookie 等字段。

冻结 Wang 1.0.9 Mac arm64：包和调用者严格所有权检查、服务策略 VM/native 各 10/10，独立 Python 客户端对临时本地 service VM 实际 9/9 响应。执行 `WANG_GATE_COMPILER=wang python3 -B integration/RunServerResponsePolicy.py`；未声明原生服务端传输、任意请求体流式处理、高并发、外部服务或跨平台验收。

Exact Wang 1.0.10 macOS arm64 compiler SHA-256 `35f2e625b11b2976bb646ea1b2ea1d656bec898b7ce970b9dbd0c335d49573df`. 受影响范围复验：严格包和调用者、服务响应策略 VM/native 各 10/10、独立 service VM 实际 9/9；不是全量包或原生服务端验收。

`PrepareHttpsFixedLengthPut` 仅准备校验后的HTTPS PUT头，不包含正文
或联网；1字节至6GiB精确64位Content-Length、头≤64KiB，精确签名
Host/Content-Length、独立可信名称/数字端点，拒绝TE/Trailer/Expect/
重复别名或明文。严格7/265/43，纯VM/Native各2/2，5GiB加元数据
仅逻辑长度，实际头不足1KiB；可选原生流式写者另行验收。

可选[经验证原生HTTPS固定长度PUT](https/README.md)支持显式有界窗口
及单截止时间，Linux x64 TLS1.3独立合成14/14（1MiB+1生成数据不落盘）。
根包整正文请求上限不变；非真实服务或其他原生平台验收。

可选 FetchPutBytesWithContinueLocal 仅限回环 PUT，允许严格无正文的一次 HTTP/1.1 100 Continue 后接最终响应；不暴露临时头，拒绝重复临时响应、CL/TE、101/103、缺失最终响应、重复 Location。不会注入 Expect、跟随重定向或重试，也不支持新增远程明文能力。独立回环 VM/原生各 10/10，普通 Fetch 仍拒绝临时响应。

受限 HTTP 二进制响应解析器新增严格表示元数据约束：大小写不敏感的 `Content-Type`、`Content-Encoding` 重复（即使相同）拒绝，chunk trailer 中这两项亦拒绝；合法单头和普通 trailer 保持兼容。失败无正文，已派发结果不确定时不得自动重放。定向 strict VM/native stock0 新测试各1/1、相邻4/4；旧编译器 f7ccb924 WBC 编码未派发即 E_VIRTUAL_SIGNATURE，在原公开418e0f6未修改 HttpsPolicy 也同样失败（0/2），不宣称 WBC 通过。

### 本地协作式就绪（明确的中间阶段）

可选 `cooperative/` 包（`wang-http-cooperative`）提供从根包迁移的 `FetchManyLocalCooperative`，避免普通 HTTP 消费者依赖原生就绪 API。它在一个原生就绪所有者上处理最多64个显式回环 HTTP 请求，无 Task.Launch、无隐藏回退。Mac arm64 实测8个请求同时在途，客户端采样为1个 OS 线程；超时/取消/非法报文以及延迟读取二进制压力通过。[精确范围与复现](docs/CooperativeLocal.md)。不是 Wang async/await、TLS、Windows 或真实供应商验证。

## Canonical source migration / 规范源码

Use `WangHttp`, distinct from native `Http`, and exact `src/Lib.wang` entry. Optional same-source child keys are `WangHttps` (subdir https) and `HttpCooperative` (subdir cooperative). Git origins/subdirs remain unchanged; historical tags are unchanged and not current canonical proof. CWANG=0 Mac primary development b7c9c8a64b3e strict ownership and local VM45/45; strict retirement compiler 19f2689062bb checked root 7/274/43, optional HTTPS8/298/45, cooperative8/282/46 with ownership clean; targeted Retry-After singular parser 1/1 and external fixed PUT private-owner direct/reflect/construct refusal PASS, 41 API articles generated. No new live service/native or full platform claim.

### 可选 HTTP/1.1 选项接口

`WangHttps.FetchHttp11Options` 接收仅含 `proto: "1.1"`、`method`、`timeoutMs` 和 `maxResponseBytes` 的 JSON 对象，头部、正文、可信数字端点、证书身份及 DER CA 独立传入。无自动降级、系统默认信任、重定向或解压；复用现有 HTTPS 传输，不等同于语言内置 `Net.HttpFetch`。详见[子包验收说明](https/README.md#explicit-http11-options-adapter)。
