#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cat > "$RUNNER_TEMP/notes" <<EOF
Unofficial [OpenRemote $TAG](https://github.com/pepedd864/open-remote/tree/$SHA) server for Linux AMD64 and ARM64.

OpenRemote Copyright (c) 2026 pepedd864. GPL-3.0-only. No warranty.

Download **corresponding-source.tar.gz** below for the full source, vendored Go dependencies, notices, packaging and installation files at no charge. The automatic GitHub source links only contain the packaging repository.

Use **deploy.tar.gz** for Compose. To load an offline image, run **docker load -i open-remote-linux-amd64.tar.gz** or use the arm64 archive. Each loads as **$IMAGE:$BUILD-ARCH**, with ARCH set to amd64 or arm64.
EOF
gh release create "$BUILD" dist/* --target "$GITHUB_SHA" --title "OpenRemote $TAG · build $GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT" --notes-file "$RUNNER_TEMP/notes" --latest=false
echo "$GH_TOKEN" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
trap 'docker logout ghcr.io' EXIT
for arch in amd64 arm64; do
  docker push "$IMAGE:$BUILD-$arch"
done
docker buildx imagetools create -t "$IMAGE:$BUILD" "$IMAGE:$BUILD-amd64" "$IMAGE:$BUILD-arm64"
docker buildx imagetools inspect "$IMAGE:$BUILD" --raw | jq -e '[.manifests[].platform | .os+"/"+.architecture] | sort == ["linux/amd64","linux/arm64"]'
docker buildx imagetools create -t "$IMAGE:$TAG" -t "$IMAGE:${TAG#v}" -t "$IMAGE:latest" "$IMAGE:$BUILD"
docker buildx imagetools inspect "$IMAGE:latest" | tee -a "$GITHUB_STEP_SUMMARY"
printf '\nPull with **docker pull %s:%s**\n\n<!-- Published upstream %s -->\n' "$IMAGE" "$BUILD" "$SHA" >> "$RUNNER_TEMP/notes"
gh release edit "$BUILD" --notes-file "$RUNNER_TEMP/notes" --latest
