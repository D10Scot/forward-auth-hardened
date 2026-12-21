# Verifying the upstream binding

This is the check made before the build. It is separate from [VERIFY.md](VERIFY.md), which verifies the published image.

The image is built from source, so the link to upstream is checked in `.github/workflows/verify-upstream.yml` (required
check `verify-upstream`) on every pull request, every push to `main` and weekly. You can repeat it by hand from the root
of this repository. `V` and `C` must match `APP_VERSION` and `APP_COMMIT` in the `Dockerfile`; they are written here by
hand, so check them first.

```bash
V=v4.16.0
C=251866ed7217bff8b011b208310a7207f33a9415

# 1. The SSH-signed annotated tag of upstream, against the key committed in keys/allowed_signers
git init -q /tmp/up && git -C /tmp/up fetch -q --depth 1 https://github.com/ItalyPaleAle/traefik-forward-auth.git "refs/tags/${V}:refs/tags/${V}"
git -C /tmp/up -c gpg.ssh.allowedSignersFile="${PWD}/keys/allowed_signers" verify-tag "${V}"
test "$(git -C /tmp/up rev-parse "${V}^{commit}")" = "${C}" && echo "tag matches the pinned commit"

# 2. The build attestation of upstream for the same commit: SLSA provenance, GitHub-hosted runner
gh attestation verify "oci://ghcr.io/italypaleale/traefik-forward-auth:${V#v}" --repo ItalyPaleAle/traefik-forward-auth \
  --signer-workflow ItalyPaleAle/traefik-forward-auth/.github/workflows/build-and-publish.yaml \
  --source-ref "refs/tags/${V}" --source-digest "${C}" --deny-self-hosted-runners
```
