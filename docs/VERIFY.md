# Verifying this image

The signer is the central reusable workflow, called from this repository's `main` branch.

Expected identity (what the commands below check):

- Certificate SAN: `https://github.com/D10Scot/hardened-images/.github/workflows/publish-image.yml@<40-hex commit>`, the central commit pinned in `.github/workflows/build.yml` when the digest was built.
- Issuer: `https://token.actions.githubusercontent.com`
- Source repository: `D10Scot/forward-auth-hardened`
- Source ref: `refs/heads/main`
- Runner: GitHub-hosted (`--deny-self-hosted-runners`)

```bash
IMAGE=ghcr.io/d10scot/forward-auth
DIGEST=$(docker buildx imagetools inspect "$IMAGE:latest" --format '{{json .Manifest}}' | jq -r .digest)

# 1. Signature: signer = central reusable workflow, called from this repo's main branch
cosign verify "$IMAGE@$DIGEST" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github\.com/D10Scot/hardened-images/\.github/workflows/publish-image\.yml@[0-9a-f]{40}$' \
  --certificate-github-workflow-repository D10Scot/forward-auth-hardened \
  --certificate-github-workflow-ref refs/heads/main

# 2. SLSA provenance (L3 shape: signer workflow differs from source repo)
gh attestation verify "oci://$IMAGE@$DIGEST" \
  --repo D10Scot/forward-auth-hardened \
  --signer-workflow D10Scot/hardened-images/.github/workflows/publish-image.yml \
  --source-ref refs/heads/main \
  --deny-self-hosted-runners

# 3. SBOM (per platform digest)
P=$(docker buildx imagetools inspect "$IMAGE@$DIGEST" --format '{{json .Manifest}}' | jq -r '.manifests[]|select(.platform.architecture=="amd64").digest')
gh attestation verify "oci://$IMAGE@$P" --repo D10Scot/forward-auth-hardened \
  --signer-workflow D10Scot/hardened-images/.github/workflows/publish-image.yml \
  --predicate-type https://spdx.dev/Document/v2.3
```
(Identity strings are PROVISIONAL until sampled from a published digest; see the central STANDARD 8.2.)

To verify a DHI base one level down, see the `verify-bases` job summary of any build, or run
`cosign verify dhi.io/<repo>@<attestation digest> --key keys/dhi.pub` using the key committed in
`D10Scot/hardened-images`.

## Verifying the upstream binding (before the build)

The image is built from source, so the link to upstream is checked in `.github/workflows/verify-upstream.yml` (required
check `verify-upstream`) on every pull request, every push to `main` and weekly. You can repeat it by hand:

```bash
V=v4.16.0                                   # the APP_VERSION in the Dockerfile
C=251866ed7217bff8b011b208310a7207f33a9415  # the APP_COMMIT in the Dockerfile
# 1. Upstream's SSH-signed annotated tag, against the key committed in keys/allowed_signers
git init -q /tmp/up && git -C /tmp/up fetch -q --depth 1 https://github.com/ItalyPaleAle/traefik-forward-auth.git "refs/tags/$V:refs/tags/$V"
git -C /tmp/up -c gpg.ssh.allowedSignersFile="$PWD/keys/allowed_signers" verify-tag "$V"
test "$(git -C /tmp/up rev-parse "$V^{commit}")" = "$C"
# 2. Upstream's own build attestation for the same commit (SLSA provenance, GitHub-hosted runner)
gh attestation verify "oci://ghcr.io/italypaleale/traefik-forward-auth:${V#v}" --repo ItalyPaleAle/traefik-forward-auth \
  --signer-workflow ItalyPaleAle/traefik-forward-auth/.github/workflows/build-and-publish.yaml \
  --source-ref "refs/tags/$V" --source-digest "$C" --deny-self-hosted-runners
```
