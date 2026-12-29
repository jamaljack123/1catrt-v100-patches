#!/bin/bash
# Builds the patched 1CatRT. Needs CUDA 12.8, cmake, ninja, g++ and Rust (rustup picks the right version).
# Usage: ./build.sh FOLDER [test]    "test" also runs the unit tests, which need no graphics card.
# JOBS=2 ./build.sh FOLDER           uses fewer processor cores.
set -euo pipefail
cd "${1:?give the folder that apply.sh made}"; jobs=${JOBS:-$(nproc)}
export PATH="$HOME/.cargo/bin:${CUDA_HOME:-/usr/local/cuda-12.8}/bin:$PATH"
cmake -S csrc/sm70 -B build/cpp -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_ARCHITECTURES=70
cmake --build build/cpp -j "$jobs" --target 1cat_sm70
export ONECAT_SM70_LIB_DIR="$PWD/build/cpp" LD_LIBRARY_PATH="$PWD/build/cpp:${LD_LIBRARY_PATH:-}"
cargo build --manifest-path crates/Cargo.toml --release --locked --bin onecat -j "$jobs"
if [ "${2:-}" = test ]; then
  cargo test --manifest-path crates/Cargo.toml --workspace --locked --no-fail-fast -j "$jobs"
fi
echo "Done: $PWD/crates/target/release/onecat (keep build/cpp on LD_LIBRARY_PATH)"
