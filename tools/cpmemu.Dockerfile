# avwohl/cpmemu (CP/M 2.2, Z80) — built from source, no official image exists.
# Source: https://github.com/avwohl/cpmemu (GPL-3.0). Run PPAS.COM directly:
#   docker run --rm -v "$PWD/work:/work" polypascal-cpmemu PPAS.COM < input
# Emulator chatter goes to stderr; guest output to stdout.
FROM debian:bookworm-slim AS build
RUN apt-get update && apt-get install -y --no-install-recommends build-essential ca-certificates git \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 https://github.com/avwohl/cpmemu.git /src \
    && make -C /src/src

FROM debian:bookworm-slim
COPY --from=build /src/src/cpmemu /usr/local/bin/cpmemu
ENTRYPOINT ["cpmemu"]
