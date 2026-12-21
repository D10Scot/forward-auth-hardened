#!/usr/bin/env bash
# Extra smoke probe (STANDARD 9.3). Runs after the central probe, with IMAGE, CONTAINER and PORTS set, and no secrets.
# The image carries no default configuration: with no TFA_CONFIG and no mounted config file, the app must exit non-zero
# under the same hardened flags. This proves a forgotten config mount fails closed instead of starting on the test fixture.
set -uo pipefail
: "${IMAGE:?}"

out="$(docker run --rm --name "${CONTAINER:-smoke}-noconfig" \
  --read-only --cap-drop ALL --security-opt no-new-privileges=true --user 65532:65532 \
  --pids-limit 512 --memory 1g "${IMAGE}" 2>&1)"
rc=$?
echo "${out}" | tail -5
if [ "${rc}" -eq 0 ]; then
  echo "FAIL: the app started (exit 0) with no configuration file" >&2
  exit 1
fi
if ! echo "${out}" | grep -q "Could not find a configuration file"; then
  echo "FAIL: no-config run exited ${rc} but not with the missing-configuration error" >&2
  exit 1
fi
echo "OK: without a config the app exits ${rc} with the missing-configuration error"

# The healthcheck subcommand must work in the shell-less image against the running container.
if ! docker exec "${CONTAINER}" /bin/traefik-forward-auth healthcheck; then
  echo "FAIL: the in-image healthcheck command failed against the running container" >&2
  exit 1
fi
echo "OK: in-image healthcheck passes"
