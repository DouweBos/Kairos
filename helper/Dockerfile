# Kairos Helper: build with the Swift toolchain, run on plain Ubuntu with the Swift runtime linked in.
FROM swift:6.2-noble AS build
WORKDIR /build
COPY Package.swift Package.resolved ./
RUN swift package resolve
# The manifest declares the test target, so its folder has to exist for any build.
COPY Sources ./Sources
COPY Tests ./Tests
RUN swift build -c release --static-swift-stdlib --product kairos-helper \
    && cp "$(swift build -c release --show-bin-path)/kairos-helper" /kairos-helper

FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates tzdata curl \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /kairos-helper /usr/local/bin/kairos-helper
ENV UPLOAD_ROOT=/photos PORT=7459
VOLUME /photos
EXPOSE 7459
HEALTHCHECK --interval=60s --timeout=5s CMD curl -fs http://127.0.0.1:7459/health || exit 1
ENTRYPOINT ["kairos-helper"]
