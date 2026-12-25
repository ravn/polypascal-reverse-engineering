# Z80 assembler (pasmo) for hand-written Z80 probes and round-trip
# checks of analysis/runtime-disasm.asm. uasm:latest is x86-only
# (Open Watcom lineage; .z80 is a syntax error), so Z80 assembly
# uses pasmo instead. Build once:
#   docker build -t pasmo:latest -f tools/pasmo.Dockerfile .
# Usage (from the repo root or any dir with the .asm):
#   docker run --rm -v "$PWD":/work pasmo pasmo /work/in.asm /work/out.bin
FROM alpine:3.20
# configure's config.guess predates aarch64 ("cannot guess build
# type"), so compile the .cxx sources directly instead.
RUN apk add --no-cache build-base git \
    && git clone --depth 1 https://github.com/compilersoftware/pasmo.git /src \
    && cd /src && g++ -O2 -DVERSION='"0.6.0"' -o /usr/local/bin/pasmo $(ls *.cxx | grep -v '^test_') \
    && rm -rf /src
