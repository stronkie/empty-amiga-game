#!/bin/sh
# Builds the vbcc C cross-compiler (vbcc + vasm + vlink) for Amiga 68000 into $1 (default /home/claude/vbcc).
# No questions asked: the dtgen answers (host type sizes, x86-64 Linux) are already in dt.h / dt.c.
# Use:  sh $AMIGA_TK/vbcc/build.sh ; export VBCC=/home/claude/vbcc PATH=$VBCC/bin:$PATH
set -e
DEST=${1:-/home/claude/vbcc}
HERE=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d)
tar xzf "$HERE/vbcc-src.tar.gz" -C "$W"
cd "$W/vbcc"
mkdir -p bin
gcc datatypes/dtgen.c -o bin/dtgen -Idatatypes
touch machines/m68k/dt.h machines/m68k/dt.c      # newer than dtgen: make won't ask again
cd "$W"
make all > "$W/build.log" 2>&1 < /dev/null || { tail -20 "$W/build.log"; exit 1; }
make install INSTALL_DIR="$DEST" > /dev/null
echo "vbcc ready in $DEST  (export VBCC=$DEST PATH=\$VBCC/bin:\$PATH)"
