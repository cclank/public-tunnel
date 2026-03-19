# public-tunnel

一个尽量简单的本地端口公网暴露脚本。当前版本只实现基于 `SSH + Serveo` 的 HTTP 暴露，适合临时分享本机上的开发服务，不适合作为生产级入口。

## 当前能力

- 只依赖系统自带的 `ssh`
- 前台启动单次隧道
- 后台运行并自动重连
- 只管理当前脚本自己启动的后台进程
- 将首次见到的 SSH 主机指纹保存到本项目的 `known_hosts`

## 不包含的能力

- 没有内置 `ngrok`、`cloudflared`、`localtunnel`
- 没有认证、访问控制、密码保护
- 没有固定域名保证
- 不建议暴露数据库、SSH、Redis 等敏感端口

## 文件结构

```text
public-tunnel/
├── README.md
├── LICENSE
└── expose.sh
```

运行过程中会额外生成:

```text
tunnel.log
tunnel.pid
known_hosts
```

## 前提

- Linux、macOS 或 WSL
- 本机已安装 `ssh`
- 目标服务已经监听在 `localhost:<port>`
- 当前网络可以连通 `serveo.net`

## 快速开始

前台启动:

```bash
./expose.sh 3000
```

后台启动并自动重连:

```bash
./expose.sh 3000 --daemon
```

查看状态:

```bash
./expose.sh list
```

停止后台隧道:

```bash
./expose.sh stop
```

查看日志:

```bash
./expose.sh log
```

## 工作方式

脚本本质上执行的是远程端口转发:

```bash
ssh \
  -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=60 \
  -o ServerAliveCountMax=3 \
  -o StrictHostKeyChecking=accept-new \
  -o UserKnownHostsFile=./known_hosts \
  -R 80:localhost:3000 \
  serveo.net
```

与 `StrictHostKeyChecking=no` 不同，当前实现使用 `accept-new`:

- 首次连接时接受新主机指纹并写入本地 `known_hosts`
- 后续如果主机指纹变化，SSH 会报错而不是静默接受

## 安全边界

- 这是公开暴露，本地服务会直接暴露到公网。
- 任何没有鉴权的调试页面、管理后台、Webhook 接口都可能被扫描到。
- 这个脚本不提供访问控制，也不替你加 HTTPS 以外的应用层安全。
- 只建议临时暴露低敏感服务，用完立即关闭。

## 常见问题

### 1. 为什么没有显示公网地址？

Serveo 的输出格式并不稳定。脚本会尽量从日志里提取 `https://...` 地址，但不能保证每次都能自动抓到。抓不到时直接执行:

```bash
./expose.sh log
```

### 2. 后台模式会不会误杀别的隧道进程？

不会。当前版本只记录并停止自己启动的后台守护进程，不再用全局 `pkill`。

### 3. 适合长期运行吗？

不适合。它更像一个临时分享脚本。长期运行建议换成你自己控制的入口方案。

## 发布说明

当前版本: `1.1.0`

本项目没有测试套件；发布前至少应手工验证:

1. 本地起一个 HTTP 服务，比如 `python3 -m http.server 3000`
2. 执行 `./expose.sh 3000`
3. 确认 SSH 连接建立，并拿到可访问的公网地址

## License

MIT，见 [LICENSE](./LICENSE)。
