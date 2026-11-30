# SLSA statement

- **Mode:** S (source build). Upstream is public MIT-licensed Go source with a committed `go.sum` and `client/package-lock.json`. DHI has no traefik-forward-auth image (`dhi.io/traefik-forward-auth` returned 404, sampled 2026-11-30), so Mode W is impossible. Mode R would inherit upstream's own ceiling (SLSA Build L2 from a non-isolated same-repository workflow, unpinned `node latest`, install scripts, no image SBOM), so Mode S is the highest available.
- **SLSA claim:** Designed for L3, not observed: no image has been published and verified yet.
  Publishing runs only from `main`, so nothing is observable until the first pull request merges.
- **Upstream assurance today (D15):** the Pi pulls upstream's image and checks it weekly with `gh attestation verify` against upstream's
  `build-and-publish.yaml` at the release tag, which proves upstream's hosted runner built that image from a named commit (SLSA Build L2, same-repo workflow).
  This repository keeps that binding and adds more, before the build, in `.github/workflows/verify-upstream.yml` (required check `verify-upstream`):
  1. the upstream annotated tag is SSH-signed by the key committed in `keys/allowed_signers` (`git verify-tag`), and peels to `APP_COMMIT`;
  2. `gh attestation verify` on upstream's release image for the same version requires signer workflow `build-and-publish.yaml`, source ref `refs/tags/<APP_VERSION>`, source digest `APP_COMMIT`, hosted runner.
  The Dockerfile build stage then fails unless the tag still resolves to `APP_COMMIT`. This pre-merge gate runs outside the isolated central builder
  and is not part of the SLSA claim above. The signing key is trust on first use (taken from the maintainer's GitHub account, 2026-11-30); signed tags exist only since v4.14.2.
- **What we add over upstream:** every build input is pinned (DHI `-dev` bases and the DHI static runtime, verified by the central `verify-bases` job against DHI's SLSA Build L3 provenance and VSA); npm installs frozen without install scripts (upstream CI runs them with an unpinned Node); Go modules install frozen from `go.sum` with the checksum database on and `GOTOOLCHAIN=local`; the image is signed, carries provenance and SBOM attestations from the central workflow, and is gated by Trivy and Grype.
- **Why not a higher mode:** Mode S is the highest. See the first bullet.
- **Deviations:** see [known-defects.md](known-defects.md).

Signing and attestation happen only inside `D10Scot/hardened-images/.github/workflows/publish-image.yml`,
on GitHub-hosted runners, keyless via GitHub OIDC. This repository can influence the build only
through the declared inputs of that workflow.
