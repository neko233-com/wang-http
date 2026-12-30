#!/usr/bin/env bash
# Optional independent maintainer fixture: exact public source snapshot, NOT typed-cache acceptance.
set -euo pipefail
umask 077
repo="$(cd "$(dirname "$0")/../.." && pwd)"
pin="${1:-}"
[[ "$pin" =~ ^[0-9a-f]{40}$ && "${CWANG-}" == 0 ]] || { echo 'need explicit CWANG=0 and reviewed full source commit' >&2; exit 2; }
[[ -z "${WANG_TLS_STATIC_ARCHIVE+x}" && -z "${WANG_TLS_UNWIND_ARCHIVE+x}" ]] || { echo 'external archives forbidden in stock fixture' >&2; exit 2; }
: "${WANG_GATE_COMPILER:?reviewed absolute compiler path}"
: "${WANG_GATE_COMPILER_SHA256:?exact compiler SHA256}"
: "${WANG_GATE_PEER:?reviewed prebuilt independent Linux amd64 Go peer}"
: "${WANG_GATE_PEER_SHA256:?exact reviewed peer SHA256}"
for path in "$WANG_GATE_COMPILER" "$WANG_GATE_PEER"; do [[ "$path" == /* && -f "$path" && -x "$path" ]] || exit 2; done
[[ "$WANG_GATE_COMPILER_SHA256" =~ ^[0-9a-f]{64}$ && "$WANG_GATE_PEER_SHA256" =~ ^[0-9a-f]{64}$ ]] || exit 2
[[ "$(shasum -a256 "$WANG_GATE_COMPILER" | cut -d' ' -f1)" == "$WANG_GATE_COMPILER_SHA256" ]] || exit 2
[[ "$(shasum -a256 "$WANG_GATE_PEER" | cut -d' ' -f1)" == "$WANG_GATE_PEER_SHA256" ]] || exit 2
scratch=$(mktemp -d /tmp/wang-http-direct-stock.XXXXXX)
trap 'rm -rf -- "$scratch"' EXIT HUP INT TERM
mkdir "$scratch/source" "$scratch/app" "$scratch/run" "$scratch/home"
# Source acquisition separate from clean compiler build. Local archive pin, no fetch.
git -C "$repo" archive "$pin" src wang.toml https/src https/wang.toml https/tests/NativeGate.wang | tar -x -C "$scratch/source"
cp "$scratch/source/https/tests/NativeGate.wang" "$scratch/app/Main.wang"
python3 -B - "$scratch/source/https/wang.toml" <<'PY'
import sys,pathlib
p=pathlib.Path(sys.argv[1]);s=p.read_text();old='WangHttp = { git = "https://github.com/neko233-com/wang-http", branch = "main" }';assert s.count(old)==1;p.write_text(s.replace(old,'WangHttp = { path = ".." }'))
PY
cat > "$scratch/app/wang.toml" <<'MANIFEST'
[package]
name="wang-http-direct-stock-proof"
version="0.1.0"
entry="Main.wang"
[dependencies]
WangHttps={path="../source/https"}
MANIFEST
env -i CWANG=0 PATH= HOME="$scratch/home" "$WANG_GATE_COMPILER" check "$scratch/app"
env -i CWANG=0 PATH= HOME="$scratch/home" "$WANG_GATE_COMPILER" build-bin "$scratch/app" --no-plugins --target x86_64-unknown-linux-musl -o "$scratch/run/client"
[[ "$(shasum -a256 "$WANG_GATE_COMPILER" | cut -d' ' -f1)" == "$WANG_GATE_COMPILER_SHA256" ]] || exit 2
shasum -a256 "$scratch/run/client/wang-http-direct-stock-proof"
cp "$WANG_GATE_PEER" "$scratch/run/peer"
[[ "$(shasum -a256 "$scratch/run/peer" | cut -d' ' -f1)" == "$WANG_GATE_PEER_SHA256" ]] || exit 2
cd "$scratch/run"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 -sha256 -subj '/CN=Ephemeral HTTPS Gate CA' -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout ca.key -out ca.pem >/dev/null 2>&1
openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj '/CN=localhost' -keyout server.key -out server.csr >/dev/null 2>&1
printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\nsubjectAltName=DNS:localhost,IP:127.0.0.1\n' > server.ext
openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -set_serial 1 -days 1 -sha256 -extfile server.ext -out server.pem >/dev/null 2>&1
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 -sha256 -subj '/CN=Ephemeral Wrong CA' -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout wrong.key -out wrong.pem >/dev/null 2>&1
openssl x509 -in ca.pem -outform DER -out ca.der
openssl x509 -in wrong.pem -outform DER -out wrong.der
rm -- ca.key ca.pem wrong.key wrong.pem server.csr server.ext
[[ -z "$(docker --context kiri ps -q)" ]]; sleep 2; [[ -z "$(docker --context kiri ps -q)" ]]
docker --context kiri run --rm --pull=never --platform linux/amd64 --network none --memory 256m --cpus 1 --pids-limit 128 -e CWANG=0 --mount type=bind,src="$scratch/run",dst=/bench,readonly --workdir /bench ubuntu:24.04 timeout -k 3s 40s /bench/peer /bench/client/wang-http-direct-stock-proof
