# Z80 assembler (sjasmplus) for disasm/PPAS.ASM
FROM alpine:3.20
RUN apk add --no-cache build-base git \
    && git clone --depth 1 https://github.com/z00m128/sjasmplus.git /src \
    && cd /src && make USE_LUA=0 -j$(nproc) \
    && install -m 755 sjasmplus /usr/local/bin/sjasmplus \
    && rm -rf /src
