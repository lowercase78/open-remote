# SPDX-License-Identifier: GPL-3.0-only
# OpenRemote Copyright (c) 2026 pepedd864. Adapted 2026-12-30 for prebuilt binaries.
# Build with build.sh to populate the image context for both platforms.
FROM alpine:3.23
ARG TARGETARCH
RUN apk add --no-cache ca-certificates && \
    install -d -m 0700 -o 65532 -g 65532 /var/lib/open-remote/accounts
COPY open-remote-${TARGETARCH} /usr/local/bin/open-remote
COPY legal/ /usr/share/doc/open-remote/
USER 65532:65532
ENTRYPOINT ["/usr/local/bin/open-remote"]
