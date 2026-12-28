# 更新记录

## v0.2.0

- 新增 Wang 服务端 API，支持端口监听、限额 JSON 读取、multipart 文件上传、静态文件和二进制响应。服务端 I/O 需要支持 `wang run --service` 的 VM。
- 新增纯 Wang 的路径匹配、响应头校验、ETag 条件请求、单段 Range 和 gzip 协商。可在发送前用 `PrepareReply` 检查响应描述。
- 适配严格所有权检查。原来的 `SetHeader` 和 `SetResponseHeader` 仍更新传入对象，返回对象持有独立的头部副本。若继续设置，请保留每次的返回值。
- 回归命令与能力边界见 [README-CN](README-CN.md)。旧客户端调用方式不变。
