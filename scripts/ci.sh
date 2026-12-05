#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

echo "== build"
alr -n build

echo "== build tests and demo"
(cd tests && alr -n build)

echo "== prove"
(cd tests && alr -n exec -- gnatprove -P ../axl.gpr -j0 --level=2 --checks-as-errors=on \
    -u axl-wire.ads)

if ldd tests/bin/axl_demo | grep -qE 'libX11|libxcb'; then
    echo "axl_demo links against libX11/libxcb" >&2
    exit 1
fi

echo "== test"
if command -v Xvfb >/dev/null; then
    Xvfb :99 -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 &
    xvfb=$!
    trap 'kill $xvfb 2>/dev/null' EXIT
    sleep 1
    AXL_TEST_DISPLAY=:99 tests/bin/test_main
else
    tests/bin/test_main
fi
