#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
  cat <<'USAGE'
Usage: scripts/benchmark.sh [-t THREADS] [-c CONNECTIONS] [-d DURATION] [wrk options]
       scripts/benchmark.sh THREADS CONNECTIONS DURATION
Benchmark GET / on the local Roc account server (127.0.0.1:18084 by default).
Defaults: 2 threads, 32 connections, 15 seconds, latency distribution.
The server is built only if .cache/benchmark/account-server is missing or unusable.
Set RESTFUL_PORT to use a different local port.
Example: scripts/benchmark.sh -t 4 -c 64 -d 30s
The forms -t4 -c64 -d30s and --threads=4 --connections=64 --duration=30s also work.
USAGE
  exit 0
fi

threads=2
connections=32
duration=15s
wrk_options=()

if [[ $# -eq 3 && $1 != -* && $2 != -* && $3 != -* ]]; then
  threads=$1
  connections=$2
  duration=$3
  shift 3
fi

while (( $# > 0 )); do
  option=$1
  shift
  case "$option" in
    -t|-c|-d|--threads|--connections|--duration)
      if [[ $# -eq 0 || $1 == -* ]]; then
        echo "Missing value for $option." >&2
        exit 2
      fi
      value=$1
      shift
      ;;
    --threads=*|--connections=*|--duration=*)
      value=${option#*=}
      option=${option%%=*}
      ;;
    -t?*|-c?*|-d?*)
      value=${option:2}
      option=${option:0:2}
      ;;
    -H|-s|--header|--script|--timeout)
      if (( $# == 0 )); then
        echo "Missing value for $option." >&2
        exit 2
      fi
      wrk_options+=("$option" "$1")
      shift
      continue
      ;;
    *)
      wrk_options+=("$option")
      continue
      ;;
  esac
  case "$option" in
    -t|--threads) threads=$value ;;
    -c|--connections) connections=$value ;;
    -d|--duration) duration=$value ;;
  esac
done

if [[ ! $threads =~ ^[1-9][0-9]*$ || ! $connections =~ ^[1-9][0-9]*$ || ! $duration =~ ^[1-9][0-9]*[smh]?$ ]]; then
  echo "Threads and connections must be positive integers. Duration must be positive (for example 30s)." >&2
  exit 2
fi

for tool in curl wrk; do
  if ! command -v "$tool" >/dev/null; then
    echo "Missing benchmark dependency: $tool" >&2
    exit 1
  fi
done

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
port=${RESTFUL_PORT:-18084}
if [[ ! $port =~ ^[0-9]{1,5}$ ]] || (( 10#$port < 1 || 10#$port > 65535 )); then
  echo "RESTFUL_PORT must be between 1 and 65535." >&2
  exit 1
fi
port=$((10#$port))
url="http://127.0.0.1:$port/"
cd "$project_dir"

if curl --noproxy '*' --silent --max-time 1 "$url" -o /dev/null; then
  echo "Port $port is already serving HTTP." >&2
  exit 1
fi

cache_dir="$project_dir/.cache/benchmark"
server_bin="$cache_dir/account-server"
mkdir -p "$cache_dir"
runtime_dir=$(mktemp -d "$cache_dir/run.XXXXXX")
server_pid=
cleanup() {
  if [[ -n $server_pid ]]; then
    kill "$server_pid" 2>/dev/null || true
    for (( attempt = 0; attempt < 20; attempt++ )); do
      kill -0 "$server_pid" 2>/dev/null || break
      sleep 0.1
    done
    kill -KILL "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
  fi
  rm -rf -- "$runtime_dir"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ ! -f $server_bin || ! -x $server_bin ]]; then
  (
    flock 9
    if [[ ! -f $server_bin || ! -x $server_bin ]]; then
      roc build --output="$runtime_dir/account-server" examples/account-server/main.roc
      mv -T -- "$runtime_dir/account-server" "$server_bin"
    fi
  ) 9>"$cache_dir/build.lock"
fi

RESTFUL_PORT="$port" RESTFUL_DB="$runtime_dir/accounts.sqlite" "$server_bin" >/dev/null 2>&1 &
server_pid=$!

for (( attempt = 0; attempt < 100; attempt++ )); do
  if ! kill -0 "$server_pid" 2>/dev/null; then
    echo "The Roc benchmark server exited before becoming ready on port $port." >&2
    exit 1
  fi
  if curl --noproxy '*' --silent --fail --max-time 1 "$url" -o /dev/null &&
    kill -0 "$server_pid" 2>/dev/null; then
    wrk -t "$threads" -c "$connections" -d "$duration" --latency "${wrk_options[@]}" "$url"
    exit
  fi
  sleep 0.1
done

echo "The Roc benchmark server did not become ready on port $port." >&2
exit 1
