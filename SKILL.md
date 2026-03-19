---
name: public-tunnel
description: 使用 SSH + Serveo 临时将本地 HTTP 服务暴露到公网。
trigger: 当用户需要临时分享本地开发服务、让他人访问本机网页或接口时使用。
---

# public-tunnel

## 何时使用

适用场景：

- 临时暴露本地 HTTP 服务
- 给他人演示本机页面
- 快速分享本地接口联调地址

不适用场景：

- 长期生产服务
- 需要鉴权、访问控制或固定域名的服务
- 数据库、SSH、Redis 等敏感端口暴露

## 能力边界

当前仓库只实现基于 `SSH + Serveo` 的最小能力：

- 前台启动单次隧道：`./expose.sh <port>`
- 后台运行并自动重连：`./expose.sh <port> --daemon`
- 查看当前脚本启动的后台隧道：`./expose.sh list`
- 停止当前脚本启动的后台隧道：`./expose.sh stop`
- 查看后台日志：`./expose.sh log`

当前仓库不包含：

- `ngrok`
- `cloudflared`
- `localtunnel`
- 应用层认证、密码保护、访问白名单

## 使用步骤

1. 确认本地 HTTP 服务已经监听目标端口。
2. 在项目目录执行 `./expose.sh <port>`，或者执行 `./expose.sh <port> --daemon` 进入后台模式。
3. 从终端输出或 `tunnel.log` 中获取公网地址。
4. 使用完成后执行 `./expose.sh stop` 关闭后台隧道。

## 工作方式

脚本底层执行的是远程端口转发：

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

设计约束：

- 使用 `StrictHostKeyChecking=accept-new`，不再静默接受所有主机指纹
- 首次连接的主机指纹会记录到项目目录下的 `known_hosts`
- 后台模式通过 `tunnel.pid` 记录守护进程，只管理当前脚本自己启动的进程

## 安全限制

- 这是公网暴露，不带鉴权。
- 只适合临时分享低敏感 HTTP 服务。
- 不要暴露数据库、SSH、Redis、管理后台或任何高敏感接口。
- 如果远端主机指纹变化，SSH 会拒绝连接，需要人工确认后再处理 `known_hosts`。

## 故障处理

- 没拿到公网地址：执行 `./expose.sh log`
- 启动失败：检查本地端口是否已监听、网络是否可连通 `serveo.net`
- 后台状态异常：执行 `./expose.sh list` 和 `./expose.sh stop`
- 主机指纹报错：检查 `known_hosts` 中记录的远端指纹是否仍然可信

## 相关文件

- `README.md`
- `expose.sh`
- `LICENSE`
