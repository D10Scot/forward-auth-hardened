# SLSA statement

- **Mode:** S (source build). Upstream is public MIT-licensed Go source with a committed `go.sum` and `client/package-lock.json`. DHI has no traefik-forward-auth image (`dhi.io/traefik-forward-auth` returned 404, sampled 2026-11-30), so Mode W is impossible. Mode R would inherit upstream's own ceiling (SLSA Build L2 from a non-isolated same-repository workflow, unpinned `node latest`, install scripts, no image SBOM), so Mode S is the highest available.
- **SLSA claim:** SLSA Build L3 (observed): `ghcr.io/d10scot/forward-auth@sha256:10af0dc79d1f56c73a642573880d15cc898bc639d148bf7fb91e7936e2379a81` verified 2026-12-21 with `cosign verify` and `gh attestation verify --signer-workflow D10Scot/hardened-images/.github/workflows/publish-image.yml` (see docs/VERIFY.md).
  This claim is about that digest only. `latest` moves with every rebuild; verify the digest you run with VERIFY.md.
- **What was observed (2026-12-21):** publish run [50908384283](https://github.com/D10Scot/forward-auth-hardened/actions/runs/50908384283), from a push of
  commit `46e4e7b53efa97f32be0b1946274a4aaa6c1120f` to `refs/heads/main` of `D10Scot/forward-auth-hardened`, on GitHub-hosted runners. The certificate identity is
  `https://github.com/D10Scot/hardened-images/.github/workflows/publish-image.yml@ce46f0647d5645f7d02f9948fa69d72102a6e08e`, issuer
  `https://token.actions.githubusercontent.com`. The `cosign verify` and provenance commands in [VERIFY.md](VERIFY.md) passed on the index digest and the SBOM
  command passed on the amd64 and arm64 digests. Verification with the wrong workflow repository and with the wrong signer workflow was rejected. The image is publicly pullable.
  This is our own verification of the build's provenance and signature. It is not a third-party certification, and it says nothing about whether the image is free of
  vulnerabilities (see [known-defects.md](known-defects.md)).
- **What the commands do not prove:** that the build is isolated, which Build L3 also requires. Isolation is by design (central STANDARD 8.4):
  the image is built and signed by a reusable workflow in another repository (`D10Scot/hardened-images`), on ephemeral GitHub-hosted runners,
  and this repository influences it only through that workflow's declared inputs. The commands show which workflow signed the image and where it ran.
- **DHI base VSA levels** (`verify-bases` summary of run 50908384283, amd64 and arm64, all `PASSED`):

  | Base | VSA level |
  | --- | --- |
  | `dhi.io/golang:1.27-dev@sha256:96d806c2db501bfef331362e2e63e046978fe86702beae0024cf0b243eb03bbd` | `SLSA_BUILD_LEVEL_3` |
  | `dhi.io/node:26-dev@sha256:2d3072ac40464edf4a088e5eda3be5a2fe270c429da0abb94d7b666bdd87b64b` | `SLSA_BUILD_LEVEL_3` |
  | `dhi.io/static:20250419@sha256:a8b4393a4c9022a9cd165ccb713bb5bb9cd6c847e5e93015c9b37c82cd6ef83c` | `SLSA_BUILD_LEVEL_3` |
- **Upstream assurance today (D15):** the Pi pulls upstream's image and checks it weekly with `gh attestation verify` against upstream's
  `build-and-publish.yaml` at the release tag, which proves upstream's hosted runner built that image from a named commit (SLSA Build L2, same-repo workflow).
  This repository keeps that binding and adds more, before the build, in `.github/workflows/verify-upstream.yml` (required check `verify-upstream`):
  1. the upstream annotated tag is SSH-signed by the key committed in `keys/allowed_signers` (`git verify-tag`), and peels to `APP_COMMIT`;
  2. `gh attestation verify` on upstream's release image for the same version requires signer workflow `build-and-publish.yaml`, source ref `refs/tags/<APP_VERSION>`, source digest `APP_COMMIT`, hosted runner.
  The Dockerfile build stage then fails unless the tag still resolves to `APP_COMMIT`. This pre-merge gate runs outside the isolated central builder
  and is not part of the SLSA claim above. To repeat it by hand, see [VERIFY-UPSTREAM.md](VERIFY-UPSTREAM.md). The signing key is trust on first use (taken from the maintainer's GitHub account, 2026-11-30); signed tags exist only since v4.14.2.
- **What we add over upstream:** every build input is pinned (DHI `-dev` bases and the DHI static runtime, verified by the central `verify-bases` job against DHI's SLSA Build L3 provenance and VSA); npm installs frozen without install scripts (upstream CI runs them with an unpinned Node); Go modules are verified against the committed `go.sum` (a missing or altered entry fails the build) with `GOTOOLCHAIN=local`; the image is signed, carries provenance and SBOM attestations from the central workflow, and is gated by Trivy and Grype.
- **Why not a higher mode:** Mode S is the highest. See the first bullet.
- **Deviations:** see [known-defects.md](known-defects.md).

Signing and attestation happen only inside `D10Scot/hardened-images/.github/workflows/publish-image.yml`,
on GitHub-hosted runners, keyless via GitHub OIDC. This repository can influence the build only
through the declared inputs of that workflow.
