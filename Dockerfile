FROM alpine:latest
LABEL maintainer="info@jfwenisch.com"
# Tor version to build, e.g. tor-0.4.9.18. Defaults to the content of .tor-version
ARG TORVERSION

# Add required build utilities, libraries and lyrebird (obfs4) for usage as bridge
RUN apk --no-cache add \
        gnupg \
        build-base \
        ca-certificates \
        gcc \
        wget \
        libcap-dev \
        libevent \
        libevent-dev \
        libressl \
        libressl-dev \
        libseccomp-dev \
        lyrebird \
        openssl \
        xz-libs \
        xz-dev \
        zlib \
        zlib-dev \
        zstd \
        zstd-libs \
        zstd-dev

# Build Tor from the official release tarball
COPY .tor-version /tmp/.tor-version
RUN set -eu; \
    version="${TORVERSION:-$(tr -d '\r\n' < /tmp/.tor-version)}"; \
    tarball="tor-${version#tor-}.tar.gz"; \
    echo "Building ${tarball}"; \
    mkdir /tmp/tor-src; \
    cd /tmp/tor-src; \
    for file in "$tarball" "$tarball.sha256sum"; do \
        wget -q "https://dist.torproject.org/$file" \
            || wget -q "https://archive.torproject.org/tor-package-archive/$file"; \
    done; \
    sha256sum -c "$tarball.sha256sum"; \
    tar -xzf "$tarball" --strip-components=1; \
    ./configure --disable-asciidoc; \
    make -j"$(nproc)"; \
    make install; \
    cd /; \
    rm -rf /tmp/tor-src /tmp/.tor-version

COPY torrc /etc/tor/torrc
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT [ "/bin/sh" , "/entrypoint.sh" ]
