#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
: "${TAG:?}" "${SHA:?}" "${IMAGE:?}" "${BUILD:?}"
mkdir -p image/legal dist deploy
cp upstream/{LICENSE,NOTICE,THIRD_PARTY.md} image/legal/
cp upstream/cmd/open-remote/licenses.txt image/legal/
source_url="https://github.com/$GITHUB_REPOSITORY/releases/download/$BUILD/corresponding-source.tar.gz"
printf 'OpenRemote Copyright (c) 2026 pepedd864\nFree corresponding source including packaging scripts\n%s\n' "$source_url" > image/legal/SOURCE.txt
cp upstream/deploy/{compose.yaml,.env.example,Caddyfile} deploy/
sed -i "s|^    build: \.\.$|    image: $IMAGE:$BUILD|" deploy/compose.yaml
test "$(grep -Fc "image: $IMAGE:$BUILD" deploy/compose.yaml)" = 2
sed -i "1i# Adapted $(date -u +%F) to use prebuilt images from $GITHUB_REPOSITORY" deploy/compose.yaml
cp image/legal/{LICENSE,NOTICE,THIRD_PARTY.md,SOURCE.txt} deploy/
docker compose -f deploy/compose.yaml --env-file deploy/.env.example config -q
tar -czf dist/deploy.tar.gz deploy
(
  cd upstream
  go mod download
  go mod verify
  go mod vendor
  git diff --exit-code -- go.mod go.sum
  for arch in amd64 arm64; do
    CGO_ENABLED=0 GOOS=linux GOARCH=$arch go build -mod=vendor -buildvcs=false -trimpath \
      -ldflags="-s -w -X main.buildVersion=${TAG#v} -X main.buildCommit=${SHA:0:12}" \
      -o "../image/open-remote-$arch" ./cmd/open-remote
  done
)
# Include full source, dependencies, build recipe and the exact deployment files.
mkdir -p packaging
git archive HEAD | tar -x -C packaging
printf 'TAG=%s\nSHA=%s\nIMAGE=%s\nBUILD=%s\nGITHUB_REPOSITORY=%s\nGITHUB_SHA=%s\n' \
  "$TAG" "$SHA" "$IMAGE" "$BUILD" "$GITHUB_REPOSITORY" "$GITHUB_SHA" > packaging/build.env
go version -m image/open-remote-amd64 > packaging/go-build-info.txt
tar --exclude=.git -czf dist/corresponding-source.tar.gz upstream packaging deploy
for arch in amd64 arm64; do
  ref="$IMAGE:$BUILD-$arch"
  docker buildx build --load --platform "linux/$arch" -f Dockerfile -t "$ref" \
    --label "org.opencontainers.image.source=https://github.com/$GITHUB_REPOSITORY" \
    --label "org.opencontainers.image.revision=$SHA" \
    --label "org.opencontainers.image.version=$TAG" \
    --label "org.opencontainers.image.licenses=GPL-3.0-only" \
    --label "org.opencontainers.image.description=Unofficial OpenRemote server. Corresponding source: $source_url" \
    --label "org.opencontainers.image.authors=OpenRemote Copyright (c) 2026 pepedd864" image
  docker run --rm --platform "linux/$arch" "$ref" version | grep -F "open-remote ${TAG#v} (${SHA:0:12}, linux/$arch)"
  docker run --rm --platform "linux/$arch" "$ref" licenses > "$RUNNER_TEMP/licenses-$arch"
  grep -Fq 'GNU GENERAL PUBLIC LICENSE' "$RUNNER_TEMP/licenses-$arch"
  # Use the upstream localhost test mode without exposing a broker or supplying production keys.
  cid=$(docker run -d --platform "linux/$arch" --network host "$ref" signal \
    -listen=127.0.0.1:18080 -account-dir=/var/lib/open-remote/accounts -check-updates=false)
  trap 'docker logs "$cid"; docker rm -f "$cid"' EXIT
  curl -fsS --retry 12 --retry-all-errors --retry-delay 1 --max-time 4 http://127.0.0.1:18080/healthz | grep -Fx ok
  docker rm -f "$cid"
  trap - EXIT
  docker save "$ref" | gzip -1 > "dist/open-remote-linux-$arch.tar.gz"
done
(cd dist && sha256sum *.tar.gz > SHA256SUMS)
