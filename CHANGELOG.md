# 更新记录

## Unreleased

- Validate service replies before consuming request handles: strict payload exclusivity, bodyless status rules, exact bounded header keys, deterministic 500 fallback, and correct quoted ETag/Vary negotiation. Independent loopback service VM proof.
- 服务端响应描述先校验再消耗请求句柄；拒绝歧义载荷、无正文状态载荷以及不安全响应头，固定 500；修正 ETag/Vary。

- Reject outbound injection and ambiguous headers before connection, only follow same-origin redirects to protect credentials and request payloads, and reject payload on bodyless responses.
- 拒绝出站注入及歧义报文头；只跟随同源重定向，避免泄漏凭证或正文。无正文状态禁止载荷。

- Strict bounded HTTP response framing with byte-based chunk decoding, header validation and explicit errors; malformed or truncated responses no longer succeed.
- Strict framing: 有界 HTTP 响应解析、按字节解码分块、头部校验与明确错误；不再把截断响应误判为成功。
- Bilingual HTML API reference generated from the main module. 主模块自动生成双语 API 文档。

## v0.2.0

- 新增 Wang 服务端 API，支持端口监听、限额 JSON 读取、multipart 文件上传、静态文件和二进制响应。服务端 I/O 需要支持 `wang run --service` 的 VM。
- 新增纯 Wang 的路径匹配、响应头校验、ETag 条件请求、单段 Range 和 gzip 协商。可在发送前用 `PrepareReply` 检查响应描述。
- 适配严格所有权检查。原来的 `SetHeader` 和 `SetResponseHeader` 仍更新传入对象，返回对象持有独立的头部副本。若继续设置，请保留每次的返回值。
- 回归命令与能力边界见 [README-CN](README-CN.md)。旧客户端调用方式不变。

- Added pure checked HTTPS fixed-length PUT head, exact signed 64-bit length
  without allocating body or connecting; existing bounded fetch unchanged.
- 新增纯校验HTTPS固定长度PUT头，精确64位签名长度，无正文分配/连接。

- Native opt-in fixed-length HTTPS PUT owner streams bounded windows under
  one deadline, rejects short/excess and closes on cancellation/failure.
  独立TLS原生固定长度PUT拥有者，单截止及有界窗口，短/超/取消失败关闭。

- Optional loopback PUT-only 100 Continue framing; duplicate singular Location rejected; split-byte parser and independent wire tests actual 10/10 VM/native, binary framing regression 4/4 each.
