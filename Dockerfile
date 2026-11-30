# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
# renovate: datasource=github-tags depName=ItalyPaleAle/traefik-forward-auth versioning=semver
ARG APP_VERSION=v4.16.0
ARG APP_COMMIT=0000000000000000000000000000000000000001

# Stage 1: fetch the pinned upstream source and fail unless the tag still resolves to APP_COMMIT.
# (The upstream tag signature and attestation are verified by .github/workflows/verify-upstream.yml: no DHI image ships ssh-keygen.)
FROM dhi.io/golang:1.27-dev@sha256:9a8a57d2e4e8b8539d502f819a8fd9d2827b2fe9da344b0d9a10ecff708165cf AS src
ARG APP_VERSION
ARG APP_COMMIT
WORKDIR /src
RUN git clone --depth 1 --branch "${APP_VERSION}" https://github.com/ItalyPaleAle/traefik-forward-auth.git . \
 && test "$(git rev-parse HEAD)" = "${APP_COMMIT}" \
 && git show -s --format=%cI HEAD > /commit-date

# Stage 2: the embedded client assets (upstream does not commit client/dist). npm ci is frozen (every package-lock
# integrity hash is verified) and runs no install scripts. Upstream's own client/build.sh then runs unmodified; the only
# addition is a gzip shim on PATH, because the DHI -dev images have no gzip (scripts/gzip).
FROM dhi.io/node:26-dev@sha256:2d3072ac40464edf4a088e5eda3be5a2fe270c429da0abb94d7b666bdd87b64b AS web
WORKDIR /src/client
COPY --from=src /src/client/ ./
COPY scripts/gzip /shim/gzip
RUN npm ci --ignore-scripts --no-audit --no-fund \
 && PATH="/shim:${PATH}" ./build.sh \
 && mkdir -p /out/licenses \
 && find node_modules -type f \( -iname 'LICENSE*' -o -iname 'LICENCE*' -o -iname 'NOTICE*' -o -iname 'COPYING*' \) > /tmp/lics \
 && while read -r f; do install -D -m 0444 "${f}" "/out/licenses/${f}"; done < /tmp/lics \
 && test -s dist/manifest.json && test -n "$(ls dist/style.*.css)"

# Stage 3: the static Go binary with the client assets embedded. Flags mirror upstream's release build (scripts/build-binaries.sh
# and the BUILD_LDFLAGS in .github/workflows/build-and-publish.yaml), including Production=1.
FROM src AS build
ARG APP_VERSION
ARG APP_COMMIT
ENV CGO_ENABLED=0 GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOPROXY=https://proxy.golang.org GONOSUMDB=
COPY --from=web /src/client/dist/ /src/client/dist/
RUN go mod download \
 && date="$(cat /commit-date)" \
 && pkg="github.com/italypaleale/traefik-forward-auth/pkg/buildinfo" \
 && go build -trimpath \
    -ldflags "-s -X ${pkg}.Production=1 -X ${pkg}.AppVersion=${APP_VERSION#v} -X ${pkg}.BuildId=${APP_VERSION#v} -X ${pkg}.BuildDate=${date} -X ${pkg}.CommitHash=$(printf '%.7s' "${APP_COMMIT}") -buildid=${APP_VERSION#v}" \
    -o /out/traefik-forward-auth ./cmd/traefik-forward-auth \
 && test -s /out/traefik-forward-auth
# Licence notices of everything linked into the binary (STANDARD 9.1): each Go module's licence files, the Go runtime's
# BSD-3 text (the DHI toolchain image ships no GOROOT/LICENSE; its vendored golang.org/x/sys carries the same Go Authors text),
# and (from the web stage) each npm build package's licence files.
RUN mkdir -p /out/licenses \
 && go list -deps -f '{{with .Module}}{{if not .Main}}{{.Path}} {{.Dir}}{{end}}{{end}}' ./cmd/traefik-forward-auth > /tmp/mods \
 && sort -u -o /tmp/mods /tmp/mods \
 && while read -r path dir; do \
      for f in "${dir}"/LICENSE* "${dir}"/COPYING* "${dir}"/NOTICE*; do \
        if [ -f "${f}" ]; then install -D -m 0444 "${f}" "/out/licenses/${path}/$(basename "${f}")"; fi; \
      done; \
    done < /tmp/mods \
 && install -D -m 0444 "$(go env GOROOT)/src/cmd/vendor/golang.org/x/sys/LICENSE" /out/licenses/golang-go/LICENSE

FROM dhi.io/static:20250419@sha256:a8b4393a4c9022a9cd165ccb713bb5bb9cd6c847e5e93015c9b37c82cd6ef83c
ARG APP_VERSION
ARG APP_COMMIT
LABEL org.opencontainers.image.source="https://github.com/D10Scot/forward-auth-hardened" \
      org.opencontainers.image.title="forward-auth" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${APP_COMMIT}"
COPY --from=build --chown=65532:65532 --chmod=0555 /out/traefik-forward-auth /bin/traefik-forward-auth
COPY --from=build --chown=65532:65532 /src/LICENSE.md /usr/share/doc/forward-auth/LICENSE.md
COPY --from=build --chown=65532:65532 /out/licenses/ /usr/share/doc/forward-auth/third-party/
COPY --from=web --chown=65532:65532 /out/licenses/ /usr/share/doc/forward-auth/third-party-build/
COPY --from=web --chown=65532:65532 /src/client/package-lock.json /usr/share/doc/forward-auth/client/package-lock.json
COPY --chown=65532:65532 notices/NOTICE.md /usr/share/doc/forward-auth/NOTICE.md
# Smoke-test fixture only (placeholders, no secrets). Nothing reads it unless TFA_CONFIG points at it; the image has no default config.
COPY --chown=65532:65532 tests/smoke-config.yaml /usr/share/doc/forward-auth/smoke/config.yaml
USER 65532:65532
EXPOSE 4181
ENTRYPOINT ["/bin/traefik-forward-auth"]
HEALTHCHECK --interval=60s --timeout=10s --start-period=5s --retries=3 CMD ["/bin/traefik-forward-auth", "healthcheck"]
