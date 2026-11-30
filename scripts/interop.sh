#!/usr/bin/env bash
set -euo pipefail

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
build_only=0
if [[ ${1:-} == --build-only ]]; then
  build_only=1
  shift
fi
if (( $# > 1 )); then
  echo "Usage: $0 [--build-only] [jrestful-directory]" >&2
  exit 2
fi
reference_dir=$(realpath "${1:-$project_dir/../jrestful}")
cd "$project_dir"
mkdir -p .cache
runtime_dir=$(mktemp -d "$project_dir/.cache/interop.XXXXXX")
echo "Interoperability logs: $runtime_dir"

java_pid=
roc_pid=
cleanup() {
  for pid in "$roc_pid" "$java_pid"; do
    if [[ -n $pid ]]; then
      kill "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
    fi
  done
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

java_port=${JAVA_PORT:-18082}
roc_port=8000 # AccountRestClient.runLongExample() uses this port.
java_url="http://127.0.0.1:$java_port"
roc_url="http://127.0.0.1:$roc_port"

wait_for_server() {
  local url=$1 pid=$2 log=$3
  for (( attempt = 0; attempt < 100; attempt++ )); do
    if ! kill -0 "$pid" 2>/dev/null; then
      cat "$log" >&2
      return 1
    fi
    if curl --noproxy '*' --silent --fail --max-time 1 "$url/" -o /dev/null; then
      return 0
    fi
    sleep 0.1
  done
  echo "Server did not become ready at $url" >&2
  cat "$log" >&2
  return 1
}

run_java() { java -cp "$interop_cp" Interop "$@"; }
run_roc_client() {
  local url=$1 log=$2
  RESTFUL_ENTRY_POINT="$url" "$runtime_dir/roc-account-client" >"$log" 2>&1 || {
    cat "$log" >&2
    return 1
  }
  grep -Fx ROC_CLIENT_OK "$log"
}
check_head() {
  local expected=$1 path=$2
  shift 2
  local status
  status=$(curl --noproxy '*' --silent --show-error --max-time 5 --ignore-content-length \
    -X HEAD -H 'Connection: close' "$@" -o "$runtime_dir/head-$expected.body" \
    -w '%{http_code}' "$roc_url$path")
  if [[ $status != "$expected" || -s $runtime_dir/head-$expected.body ]]; then
    echo "HEAD $path returned status $status or a non-empty body (expected $expected and an empty body)" >&2
    return 1
  fi
}

echo "Tools: $(roc version)"
(cd "$reference_dir" && sha256sum --quiet -c "$project_dir/tests/fixtures/jrestful-sources.sha256")
roc check examples/account-server/main.roc
roc test examples/account-server/main.roc
roc check examples/account-client/main.roc
roc test examples/account-client/main.roc
roc build --output="$runtime_dir/roc-account-server" examples/account-server/main.roc
roc build --output="$runtime_dir/roc-account-client" examples/account-client/main.roc

mvn -B -q -f tests/interop/pom.xml "-Djrestful.dir=$reference_dir" package \
  dependency:build-classpath "-Dmdep.outputFile=$runtime_dir/classpath.txt"
interop_cp="$project_dir/tests/interop/target/classes:$(cat "$runtime_dir/classpath.txt")"
run_java decode core/java-api.json
if (( build_only )); then
  echo "Build and offline interoperability checks passed."
  exit 0
fi

keytool -genkeypair -alias jrestful -keyalg RSA -keysize 2048 -validity 3650 \
  -dname CN=localhost -storetype PKCS12 -keystore "$runtime_dir/keystore.pkcs12" \
  -storepass jrestful_secret_pass -keypass jrestful_secret_pass -noprompt \
  >"$runtime_dir/keytool.log" 2>&1
(cd "$runtime_dir" && exec java -cp "$interop_cp" Interop server "$java_port") \
  >"$runtime_dir/java-server.log" 2>&1 &
java_pid=$!
RESTFUL_PORT="$roc_port" RESTFUL_DB="$runtime_dir/accounts.sqlite" "$runtime_dir/roc-account-server" \
  >"$runtime_dir/roc-server.log" 2>&1 &
roc_pid=$!
startup_failed=0
wait_for_server "$roc_url" "$roc_pid" "$runtime_dir/roc-server.log" || startup_failed=1
wait_for_server "$java_url" "$java_pid" "$runtime_dir/java-server.log" || startup_failed=1
if (( startup_failed )); then
  exit 1
fi

run_java capture "$java_url" "$runtime_dir/java-api.json"
cmp "$runtime_dir/java-api.json" core/java-api.json
run_java capture "$roc_url" "$runtime_dir/roc-api.json"
check_head 200 /auth/account -H 'Authorization: Basic YWRtaW46eHh4' -H 'Accept: application/List[Account]+json'
check_head 401 /auth/account
check_head 404 /missing -H 'Authorization: Basic YWRtaW46eHh4'
run_roc_client "$java_url" "$runtime_dir/roc-to-java.log"
run_roc_client "$roc_url" "$runtime_dir/roc-to-roc.log"
run_java client "$roc_url" >"$runtime_dir/java-to-roc.log" 2>&1 || {
  cat "$runtime_dir/java-to-roc.log" >&2
  exit 1
}
run_java original-example >"$runtime_dir/original-example.log" 2>&1 || {
  cat "$runtime_dir/original-example.log" >&2
  exit 1
}
grep -Fx JAVA_CLIENT_OK "$runtime_dir/java-to-roc.log"
grep -Fx JAVA_ORIGINAL_EXAMPLE_OK "$runtime_dir/original-example.log"
echo "All interoperability checks passed."
