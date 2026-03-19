---
name: public-tunnel
description: 基于 SSH + Serveo 的简易公网暴露脚本，适合把本地 HTTP 服务临时分享给外部访问。
trigger: 需要快速暴露本地开发服务、临时给他人查看页面或接口时使用。
---

# public-tunnel

## 定位

这是一个最小化脚本，不是通用隧道平台封装。当前仓库只实现:

- `./expose.sh <port>` 前台启动
- `./expose.sh <port> --daemon` 后台运行并自动重连
- `./expose.sh list|stop|log` 管理当前脚本自己启动的后台进程

## 技术方案

底层命令:

```bash
ssh \
  -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=60 \
  -o ServerAliveCountMax=3 \
  -o StrictHostKeyChecking=accept-new \
  -o UserKnownHostsFile=./known_hosts \
  -R 80:localhost:PORT \
  serveo.net
```

关键点:

- 不再使用 `StrictHostKeyChecking=no`
- 首次连接的主机指纹会落到项目目录下的 `known_hosts`
- 后台模式通过 `tunnel.pid` 记录守护进程，只停止自己的进程

## 使用方式

```bash
./expose.sh 3000
./expose.sh 3000 --daemon
./expose.sh list
./expose.sh stop
./expose.sh log
```

## 安全提醒

- 这是公网暴露，不带鉴权。
- 只适合临时分享低敏感 HTTP 服务。
- 不要用它暴露数据库、SSH、Redis 或任何管理后台。
- 如果远端主机指纹变化，SSH 会拒绝连接；需要你自行确认后再处理 `known_hosts`。

## 已知限制

- 只实现 Serveo 路径，没有集成 `ngrok`、`cloudflared`、`localtunnel`
- 公网地址提取依赖远端输出，不能保证 100% 自动识别
- 更适合演示和临时调试，不适合长期生产运行
