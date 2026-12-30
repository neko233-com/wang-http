#!/usr/bin/env bash
# Exact public HTTP same-snapshot graph, compiler-owned stock provider by default; no build
# of framework or TLS archive. Disposable credentials and local-only peer.
set -euo pipefail
umask 077
script_root="$(cd "$(dirname "$0")/.." && pwd)"
pin="${1:-}"
[[ "$pin" =~ ^[0-9a-f]{40}$ ]] || { echo "usage: $0 <reviewed HTTP full commit>"; exit 2; }
: "${WANG_GATE_COMPILER:?set reviewed compiler absolute path}"
[[ "$WANG_GATE_COMPILER" == /* && -x "$WANG_GATE_COMPILER" ]] || { echo "need absolute executable reviewed compiler" >&2; exit 2; }
mode="${CWANG-0}"
case "$mode" in
 0) [[ -z "${WANG_TLS_STATIC_ARCHIVE+x}" && -z "${WANG_TLS_UNWIND_ARCHIVE+x}" ]] || { echo "stock0 rejects external TLS archives" >&2; exit 2; };;
 1) : "${WANG_TLS_STATIC_ARCHIVE:?set exact trusted transitional archive absolute path}"; : "${WANG_TLS_UNWIND_ARCHIVE:?set exact trusted transitional libunwind absolute path}";
    [[ "$WANG_TLS_STATIC_ARCHIVE" == /* && -f "$WANG_TLS_STATIC_ARCHIVE" && "$WANG_TLS_UNWIND_ARCHIVE" == /* && -f "$WANG_TLS_UNWIND_ARCHIVE" ]] || exit 2;;
 *) echo "CWANG must be 0 or explicit transitional 1" >&2; exit 2;;
esac
# Optional independent peer preparation is explicit, never a fallback.
prepare_peer="${WANG_GATE_PREPARE_PEER-0}"
case "$prepare_peer" in
 0) : "${WANG_GATE_PEER:?optional independent gate needs exact prebuilt Linux amd64 peer; maintainer may explicitly select WANG_GATE_PREPARE_PEER=1}"
    : "${WANG_GATE_PEER_SHA256:?set exact reviewed prebuilt peer SHA256}"
    [[ "$WANG_GATE_PEER" == /* && -f "$WANG_GATE_PEER" && -x "$WANG_GATE_PEER" && "$WANG_GATE_PEER_SHA256" =~ ^[0-9a-f]{64}$ ]] || exit 2
    [[ "$(shasum -a256 "$WANG_GATE_PEER" | cut -d' ' -f1)" == "$WANG_GATE_PEER_SHA256" ]] || { echo "independent peer hash mismatch" >&2; exit 2; };;
 1) [[ -z "${WANG_GATE_PEER+x}" && -z "${WANG_GATE_PEER_SHA256+x}" ]] || exit 2;;
 *) echo "invalid independent peer preparation mode" >&2; exit 2;;
esac
export CWANG=0 # Pure source acquisition/check never uses a hosted native compiler.
compiler_hash="$(shasum -a256 "$WANG_GATE_COMPILER")"
scratch=$(mktemp -d /tmp/wang-http-fixed-continue-gate.XXXXXX)
trap 'rm -rf -- "$scratch"' EXIT HUP INT TERM
mkdir "$scratch/app" "$scratch/run" "$scratch/home" "$scratch/git-only"
# User permits external Git solely for exact package custody; no C toolchain in compiler PATH.
git_path="${WANG_GATE_GIT:-$(command -v git)}"
[[ "$git_path" == /* && -x "$git_path" ]] || { echo "configured Git unavailable" >&2; exit 2; }
ln -s "$git_path" "$scratch/git-only/git"
env -i PATH="$scratch/git-only" HOME="$scratch/home" GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 git --version
shasum -a256 "$git_path"
export WANG_HOME="$scratch/cache" GIT_TERMINAL_PROMPT=0
cp "$script_root/tests/NativeFixedContinueGate.wang" "$scratch/app/Main.wang"
cat > "$scratch/app/wang.toml" <<'MANIFEST'
[package]
name = "wang-http-fixed-continue-gate"
version = "0.1.0"
entry = "Main.wang"
[dependencies]
WangHttp = { git = "https://github.com/neko233-com/wang-http", branch = "main" }
WangHttps = { git_package = { origin = "https://github.com/neko233-com/wang-http", branch = "main", subdir = "https" } }
MANIFEST
env -u WANG_TLS_STATIC_ARCHIVE -u WANG_TLS_UNWIND_ARCHIVE python3 -B - "$WANG_GATE_COMPILER" "$scratch/app" "$pin" <<'PY'
import os,signal,subprocess,sys,tomllib
compiler,app,pin=sys.argv[1:]
p=subprocess.Popen([compiler,"get",app,"--install","WangHttps","--commit",pin,"--reachable"],start_new_session=True)
try: code=p.wait(timeout=60)
except subprocess.TimeoutExpired:
 os.killpg(p.pid,signal.SIGKILL);p.wait();raise SystemExit(124)
if code:raise SystemExit(code)
with open(app+"/wang.lock","rb") as f: lock=tomllib.load(f)
rows={r["name"]:r for r in lock["packages"]}
assert lock["version"]==3 and set(rows)=={"WangHttp","WangHttps"}
assert all(rows[k]["commit"]==pin for k in ("WangHttp","WangHttps"))
assert rows["WangHttps"]["subdir"]=="https"
PY
lock_hash="$(shasum -a256 "$scratch/app/wang.lock")"
if [[ "$mode" == 0 ]]; then
 # Installed typed graph checks may invoke Git for custody. Only Git is on PATH.
 env -i CWANG=0 PATH="$scratch/git-only" HOME="$scratch/home" WANG_HOME="$scratch/cache" GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 "$WANG_GATE_COMPILER" check "$scratch/app"
 env -i CWANG=0 PATH="$scratch/git-only" HOME="$scratch/home" WANG_HOME="$scratch/cache" GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 "$WANG_GATE_COMPILER" build-bin "$scratch/app" --backend native --no-plugins --target x86_64-unknown-linux-musl -o "$scratch/run/client"
else
 env -u WANG_TLS_STATIC_ARCHIVE -u WANG_TLS_UNWIND_ARCHIVE "$WANG_GATE_COMPILER" check "$scratch/app"
 echo "TRANSITIONAL ONLY: explicit CWANG=1 external archive, not stock acceptance" >&2
 CWANG=1 "$WANG_GATE_COMPILER" build-bin "$scratch/app" --backend native --no-plugins --target x86_64-unknown-linux-musl -o "$scratch/run/client"
fi
[[ "$(shasum -a256 "$scratch/app/wang.lock")" == "$lock_hash" ]] || { echo "source lock changed during gate" >&2; exit 2; }
[[ "$(shasum -a256 "$WANG_GATE_COMPILER")" == "$compiler_hash" ]] || { echo "compiler changed during gate" >&2; exit 2; }
file "$scratch/run/client/wang-http-fixed-continue-gate"
shasum -a256 "$WANG_GATE_COMPILER" "$scratch/run/client/wang-http-fixed-continue-gate"
if [[ "$mode" == 1 ]]; then shasum -a256 "$WANG_TLS_STATIC_ARCHIVE" "$WANG_TLS_UNWIND_ARCHIVE"; fi
if [[ "$prepare_peer" == 1 ]]; then
 echo "MAINTAINER ONLY: preparing independent synthetic Go peer (no dependency downloads)" >&2
 GOOS=linux GOARCH=amd64 CGO_ENABLED=0 GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off go build -o "$scratch/run/peer" "$script_root/tests/NativeFixedContinueGate.go"
else
 cp "$WANG_GATE_PEER" "$scratch/run/peer"
 [[ "$(shasum -a256 "$scratch/run/peer" | cut -d' ' -f1)" == "$WANG_GATE_PEER_SHA256" ]] || exit 2
fi
shasum -a256 "$scratch/run/peer"
cd "$scratch/run"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 -sha256 -subj '/CN=Ephemeral HTTP Fixed Continue CA' -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout ca.key -out ca.pem >/dev/null 2>&1
openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj '/CN=localhost' -keyout server.key -out server.csr >/dev/null 2>&1
printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\nsubjectAltName=DNS:localhost,IP:127.0.0.1\n' > server.ext
openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -set_serial 1 -days 1 -sha256 -extfile server.ext -out server.pem >/dev/null 2>&1
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 -sha256 -subj '/CN=Ephemeral Wrong CA' -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout wrong.key -out wrong.pem >/dev/null 2>&1
openssl x509 -in ca.pem -outform DER -out ca.der
openssl x509 -in wrong.pem -outform DER -out wrong.der
rm ca.key ca.pem wrong.key wrong.pem server.csr server.ext
[[ -z "$(docker --context kiri ps -q)" ]];sleep 2;[[ -z "$(docker --context kiri ps -q)" ]]
docker --context kiri run --rm -e CWANG="$mode" --pull=never --platform linux/amd64 --network none --memory 256m --cpus 1 --pids-limit 128 --mount type=bind,src="$scratch/run",dst=/bench,readonly --workdir /bench ubuntu:24.04 timeout -k 3s 35s /bench/peer /bench/client/wang-http-fixed-continue-gate
