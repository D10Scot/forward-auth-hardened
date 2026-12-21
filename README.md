# forward-auth-hardened

- **Mode:** S (source build)
- **SLSA claim:** SLSA Build L3 (observed): `ghcr.io/d10scot/forward-auth@sha256:10af0dc79d1f56c73a642573880d15cc898bc639d148bf7fb91e7936e2379a81` verified 2026-12-21 with `cosign verify` and `gh attestation verify --signer-workflow D10Scot/hardened-images/.github/workflows/publish-image.yml` (see docs/VERIFY.md).
- **Image:** `ghcr.io/d10scot/forward-auth`

Hardened, rebuilt-from-source packaging of [ItalyPaleAle/traefik-forward-auth](https://github.com/ItalyPaleAle/traefik-forward-auth)
(a Traefik `forwardAuth` sidecar for OIDC providers such as Entra ID), built by the central pipeline in
[D10Scot/hardened-images](https://github.com/D10Scot/hardened-images). Drop-in for the upstream image: same entrypoint
(`/bin/traefik-forward-auth`), port 4181 and UID 65532, on a read-only root filesystem with all capabilities dropped.

## Run

The app needs a config file (there is no environment-only configuration). Mount it at
`/etc/traefik-forward-auth/config.yaml`, as with the upstream image.

```bash
docker run -d --name forward-auth \
  --read-only \
  -v "$PWD/config.yaml:/etc/traefik-forward-auth/config.yaml:ro" \
  --cap-drop ALL \
  --security-opt no-new-privileges=true \
  --user 65532:65532 \
  ghcr.io/d10scot/forward-auth:latest
```

```yaml
services:
  forward-auth:
    image: ghcr.io/d10scot/forward-auth@sha256:<digest>   # pin by digest; verify first (docs/VERIFY.md)
    read_only: true
    user: "65532:65532"
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
    volumes:
      - ./config.yaml:/etc/traefik-forward-auth/config.yaml:ro
    expose: ["4181"]
```

No writable path is needed (a `/tmp` tmpfs is harmless but unused). Port 4181 is for the Traefik network only; do not publish it.
Verify before running: [docs/VERIFY.md](docs/VERIFY.md). Run its commands in bash, not zsh: pasted into zsh, the signature check
does not run while the later commands still pass.
To repeat the check of the upstream source made before the build, see [docs/VERIFY-UPSTREAM.md](docs/VERIFY-UPSTREAM.md).

## How patches arrive

Renovate (shared preset `renovate/image.json`) opens pull requests for base digests, the upstream
version (tag and commit together) and GitHub Actions after a 7-day minimum release age. Patch automation is inactive until the central self-hosted Renovate runs. Once it does, base digest and patch bumps are intended to automerge
once the required checks are green, including `verify-upstream` (upstream's signed tag and build attestation must match the new commit);
minor, major and Action bumps wait for review. A weekly rebuild and rescan covers the gaps between bumps.

## Differences from the upstream image

- Built from source at a pinned, verified commit, not repackaged from upstream's binary; the base is `dhi.io/static` instead of distroless.
- Platforms: linux/amd64 and linux/arm64 (DHI bases do not ship armv7, which upstream also publishes).
- No port 2112 (upstream exposes it but nothing listens). Healthcheck is the same (`traefik-forward-auth healthcheck`).
- The image contains a placeholder config under `/usr/share/doc/forward-auth/smoke/` for the smoke test only; nothing reads it by default.

## Licence

The packaging in this repository is MIT licensed ([LICENSE](LICENSE)).

Upstream [ItalyPaleAle/traefik-forward-auth](https://github.com/ItalyPaleAle/traefik-forward-auth) is MIT licensed (Copyright (c) 2018
Thom Seddon & Contributors, (c) 2023 Alessandro Segala & Contributors). MIT has no source-offer obligation; its one obligation is that the
copyright and permission notice travel with copies, which this image satisfies by shipping upstream's `LICENSE.md` at
`/usr/share/doc/forward-auth/LICENSE.md`. The binary statically links Go modules and the Go runtime (permissive licences) and embeds
Tailwind/Terser build output and Font Awesome Free icons (CC BY 4.0). Their licence files, the client `package-lock.json` and a
`NOTICE.md` are shipped under `/usr/share/doc/forward-auth/`. The corresponding source is this repository plus the upstream tag in the image labels.
