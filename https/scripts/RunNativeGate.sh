#!/usr/bin/env bash
# Offline native Linux x64 acceptance; ephemeral CA, no service/network dependency.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
wangroot="$(cd "${WANG_ROOT:-../../wang}" && pwd)"
tlsdir="$wangroot/crates/wang-tls-runtime"
scratch=$(mktemp -d /tmp/wang-http-https.XXXXXX)
trap 'rm -rf "$scratch"' EXIT HUP INT TERM
cp -c "$wangroot/target/debug/wang" "$scratch/wang"
shasum -a 256 "$scratch/wang"
"$scratch/wang" check tests/NativeGate.wang --ownership
CC_x86_64_unknown_linux_musl="$tlsdir/cc-musl" AR_x86_64_unknown_linux_musl="$tlsdir/ar-musl" \
 CARGO_TARGET_DIR="$scratch/target" cargo build --manifest-path "$tlsdir/Cargo.toml" --locked --offline --release --target x86_64-unknown-linux-musl -j2
export WANG_TLS_STATIC_ARCHIVE="$scratch/target/x86_64-unknown-linux-musl/release/libwang_tls_static_proof.a"
export WANG_TLS_UNWIND_ARCHIVE="$(rustc --print target-libdir --target x86_64-unknown-linux-musl)/self-contained/libunwind.a"
mkdir "$scratch/run"
"$scratch/wang" build-bin tests/NativeGate.wang --backend native --no-plugins --target x86_64-unknown-linux-musl -o "$scratch/run/client"
file "$scratch/run/client/wang-http-https"
shasum -a 256 "$scratch/run/client/wang-http-https" "$WANG_TLS_STATIC_ARCHIVE"
GOOS=linux GOARCH=amd64 CGO_ENABLED=0 GOTOOLCHAIN=local go build -o "$scratch/run/https-gate" tests/NativeGate.go
cd "$scratch/run"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 -sha256 -subj '/CN=Ephemeral HTTPS Gate CA' \
 -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout ca.key -out ca.pem >/dev/null 2>&1
openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj '/CN=localhost' -keyout server.key -out server.csr >/dev/null 2>&1
printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\nsubjectAltName=DNS:localhost,IP:127.0.0.1\n' > server.ext
openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -set_serial 1 -days 1 -sha256 -extfile server.ext -out server.pem >/dev/null 2>&1
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 -sha256 -subj '/CN=Ephemeral Wrong CA' \
 -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout wrong.key -out wrong.pem >/dev/null 2>&1
openssl x509 -in ca.pem -outform DER -out ca.der
openssl x509 -in wrong.pem -outform DER -out wrong.der
rm ca.key ca.pem wrong.key wrong.pem server.csr server.ext
# The fixture controls only its private loopback listener/processes. No host port.
docker --context kiri run --rm --pull=never --platform linux/amd64 --network none --memory 256m --cpus 1 --pids-limit 128 \
 --mount type=bind,src="$scratch/run",dst=/bench,readonly --workdir /bench ubuntu:24.04 \
 timeout -k 3s 40s /bench/https-gate /bench/client/wang-http-https
shasum -a 256 "$scratch/wang"
du -sh "$scratch/target"
