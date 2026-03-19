#!/bin/bash
set -euo pipefail

VERSION="1.1.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="$SCRIPT_DIR/tunnel.log"
PID_FILE="$SCRIPT_DIR/tunnel.pid"
KNOWN_HOSTS_FILE="$SCRIPT_DIR/known_hosts"
REMOTE_HOST="${REMOTE_HOST:-serveo.net}"

print_help() {
    cat <<EOF
public-tunnel v$VERSION

用法:
  $0 <端口> [--daemon]
  $0 list
  $0 stop
  $0 log
  $0 help

说明:
  当前脚本只实现基于 SSH + Serveo 的 HTTP 端口暴露。
  默认使用 StrictHostKeyChecking=accept-new，将首次看到的主机指纹写入:
  $KNOWN_HOSTS_FILE

选项:
  --daemon    后台运行并自动重连

示例:
  $0 19000
  $0 3000 --daemon
  $0 list
  $0 stop
EOF
}

is_pid_running() {
    local pid="$1"
    kill -0 "$pid" 2>/dev/null
}

read_pid() {
    if [ -f "$PID_FILE" ]; then
        tr -d '[:space:]' < "$PID_FILE"
    fi
}

ensure_valid_port() {
    local port="$1"

    if ! [[ "$port" =~ ^[0-9]+$ ]]; then
        echo "错误: 端口必须是数字" >&2
        exit 1
    fi

    if [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
        echo "错误: 端口必须在 1-65535 之间" >&2
        exit 1
    fi
}

ssh_base_args() {
    printf '%s\n' \
        "-o" "ExitOnForwardFailure=yes" \
        "-o" "ServerAliveInterval=60" \
        "-o" "ServerAliveCountMax=3" \
        "-o" "StrictHostKeyChecking=accept-new" \
        "-o" "UserKnownHostsFile=$KNOWN_HOSTS_FILE"
}

run_ssh() {
    local port="$1"
    local -a args

    mapfile -t args < <(ssh_base_args)
    ssh "${args[@]}" -R "80:localhost:$port" "$REMOTE_HOST"
}

extract_public_url() {
    if [ -f "$LOG_FILE" ]; then
        grep -Eo 'https://[^[:space:]]+' "$LOG_FILE" | tail -1 || true
    fi
}

list_tunnels() {
    local pid
    pid="$(read_pid)"

    if [ -z "$pid" ]; then
        echo "没有由当前脚本启动的后台隧道。"
        exit 0
    fi

    if is_pid_running "$pid"; then
        echo "后台隧道运行中:"
        ps -p "$pid" -o pid=,ppid=,etime=,command=
        local url
        url="$(extract_public_url)"
        if [ -n "$url" ]; then
            echo "公网地址: $url"
        else
            echo "公网地址: 日志中暂未发现，查看 $LOG_FILE"
        fi
    else
        echo "检测到过期 PID 文件，已清理。"
        rm -f "$PID_FILE"
    fi
}

stop_tunnel() {
    local pid
    pid="$(read_pid)"

    if [ -z "$pid" ]; then
        echo "没有由当前脚本启动的后台隧道。"
        exit 0
    fi

    if is_pid_running "$pid"; then
        kill "$pid"
        echo "已停止后台隧道进程: $pid"
    else
        echo "后台隧道已不在运行。"
    fi

    rm -f "$PID_FILE"
}

show_log() {
    if [ -f "$LOG_FILE" ]; then
        tail -f "$LOG_FILE"
    else
        echo "日志文件不存在，请先启动后台隧道。"
        exit 1
    fi
}

start_daemon() {
    local port="$1"
    local existing_pid

    existing_pid="$(read_pid)"
    if [ -n "$existing_pid" ] && is_pid_running "$existing_pid"; then
        echo "后台隧道已在运行，PID: $existing_pid" >&2
        exit 1
    fi

    : > "$LOG_FILE"

    (
        trap 'exit 0' TERM INT
        while true; do
            {
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] starting tunnel for localhost:$port"
                run_ssh "$port"
                exit_code=$?
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] tunnel exited with code $exit_code"
            } >>"$LOG_FILE" 2>&1
            sleep 3
        done
    ) &

    local daemon_pid=$!
    echo "$daemon_pid" > "$PID_FILE"
    sleep 2

    echo "后台隧道已启动，PID: $daemon_pid"
    echo "日志文件: $LOG_FILE"

    local url
    url="$(extract_public_url)"
    if [ -n "$url" ]; then
        echo "公网地址: $url"
    else
        echo "公网地址: 日志中暂未发现，使用 '$0 log' 查看。"
    fi
}

main() {
    if [ "$#" -eq 0 ]; then
        print_help
        exit 0
    fi

    case "${1:-}" in
        list)
            list_tunnels
            ;;
        stop)
            stop_tunnel
            ;;
        log)
            show_log
            ;;
        help|-h|--help)
            print_help
            ;;
        *)
            local port="$1"
            local daemon_mode=0

            ensure_valid_port "$port"

            if [ "${2:-}" = "--daemon" ]; then
                daemon_mode=1
            elif [ "$#" -gt 1 ]; then
                echo "错误: 不支持的参数 '${2:-}'" >&2
                print_help
                exit 1
            fi

            if [ "$daemon_mode" -eq 1 ]; then
                start_daemon "$port"
            else
                run_ssh "$port"
            fi
            ;;
    esac
}

main "$@"
