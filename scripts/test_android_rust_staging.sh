#!/usr/bin/env bash
set -euo pipefail

# Run a complete script copy against a fake cargo/ELF fixture. No native app
# files, Rust compilation, signing configuration or personal stores are touched.
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fixture="$(mktemp -d "${TMPDIR:-/tmp}/jm-staging-XXXXXX")"
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/app/scripts" "$fixture/crate" "$fixture/bin" "$fixture/launch"
cp "$script_dir/build_android_rust_jnilibs.sh" "$fixture/app/scripts/"
touch "$fixture/crate/Cargo.toml"
cat > "$fixture/bin/cargo" <<'CARGO'
#!/usr/bin/env bash
set -euo pipefail
if [ "$*" = 'ndk --version' ]; then exit 0; fi
test "$1" = ndk
test "$2" = -t
abi="$3"
test "$4" = -o
out="$5"
case "$out" in /*) ;; *) echo 'staging is not absolute' >&2; exit 8;; esac
mkdir -p "$out/$abi"
printf '\177ELF\002\001\001\000\000\000\000\000\000\000\000\000\003\000\267\000' > "$out/$abi/librust_lib_jasmine.so"
CARGO
chmod +x "$fixture/bin/cargo"
cd "$fixture/launch"
PATH="$fixture/bin:$PATH" RUST_BACKEND_RUST_DIR="$fixture/crate" \
RUST_ANDROID_JNILIBS_SOURCE='relative staging' RUST_ANDROID_ABIS=arm64-v8a \
RUST_ALLOW_PARTIAL_JNILIB_CHANGE=true ANDROID_NDK_HOME='' FLUTTER_ROOT='' \
bash "$fixture/app/scripts/build_android_rust_jnilibs.sh"
cmp 'relative staging/arm64-v8a/librust_lib_jasmine.so' "$fixture/app/android/app/src/main/jniLibs/arm64-v8a/librust.so"
test ! -e "$fixture/crate/relative staging"
echo 'Relative staging regression passed.'
