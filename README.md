# OpenRemote server containers

[![Build status](https://github.com/lowercase78/open-remote/actions/workflows/container.yml/badge.svg)](https://github.com/lowercase78/open-remote/actions/workflows/container.yml) · [Download images and matching source](https://github.com/lowercase78/open-remote/releases/latest) · [Upstream self-hosting guide](https://github.com/pepedd864/open-remote/blob/master/docs/SELF_HOSTING.md)

Unofficial builds of [pepedd864/open-remote](https://github.com/pepedd864/open-remote) for **Linux AMD64 and ARM64**. The same image runs the signaling server (`signal`) and TURN/STUN relay (`relay`) as separate services. The optional Flutter web client is a separate build.

## Download without a registry login

On a Linux host with Docker and Compose, download the image for your CPU and the matching Compose files into an empty directory. The commands verify both archives before loading the image and tag it locally for Compose.

~~~sh
set -eu
case "$(uname -m)" in
  x86_64) arch=amd64 ;;
  aarch64|arm64) arch=arm64 ;;
  *) echo 'Expected Linux AMD64 or ARM64' >&2; exit 1 ;;
esac
base=https://github.com/lowercase78/open-remote/releases/latest/download
archive="open-remote-linux-$arch.tar.gz"
for file in SHA256SUMS deploy.tar.gz "$archive"; do
  curl -fLsS "$base/$file" -o "$file"
done
grep -E "  (deploy|open-remote-linux-$arch)\.tar\.gz$" SHA256SUMS > selected.sha256
test "$(wc -l < selected.sha256)" -eq 2
sha256sum -c selected.sha256
tar -xzf deploy.tar.gz
image=$(awk '/^    image: ghcr.io\// {print $2; exit}' deploy/compose.yaml)
docker load -i "$archive"
docker tag "$image-$arch" "$image"
docker run --rm "$image" version
~~~

## Pull from GitHub Container Registry

With registry access, Docker automatically selects the platform. Use the build tag in the release for a specific build, or use `latest` for the most recent successful build. Version tags such as `v0.5.1` and `0.5.1` track rebuilds of that version.

~~~sh
docker pull ghcr.io/lowercase78/open-remote:latest
docker run --rm ghcr.io/lowercase78/open-remote:latest version
~~~

For a private package, first sign in to GHCR using an account with package read access. The public release archives above work without signing in.

## Deploy with HTTPS

Use the extracted `deploy/` folder. If using the registry, download and extract just [deploy.tar.gz](https://github.com/lowercase78/open-remote/releases/latest/download/deploy.tar.gz). The bundle uses the exact build tag for both services and includes Caddy for HTTPS.

~~~sh
cd deploy
umask 077
cp -n .env.example .env
docker compose run --rm --no-deps signal generate-secret
docker compose run --rm --no-deps signal generate-secret
~~~

Put the two different values into `OPENREMOTE_HOST_KEY` and `OPENREMOTE_TURN_SECRET`. Set both DNS names, the public IPv4 address, SMTP settings and administrator emails in `.env`. Keep it private. Review [firewall ports and DNS requirements](https://github.com/pepedd864/open-remote/blob/master/docs/SELF_HOSTING.md) before starting. Use HTTPS for any public deployment.

~~~sh
docker compose config -q
docker compose up -d
docker compose ps
~~~

## Updates and source

[GitHub Actions](https://github.com/lowercase78/open-remote/actions/workflows/container.yml) checks stable upstream tags daily at 04:23 UTC. A scheduled run skips an already published commit. Changes to build files on main and **Run workflow** trigger a rebuild. Changes to the upstream license or attribution notice stop the build for review. Publishing a new build does not upgrade a running server.

Each release includes **[corresponding-source.tar.gz](https://github.com/lowercase78/open-remote/releases/latest/download/corresponding-source.tar.gz)** at no charge. For an older image use the matching [release](https://github.com/lowercase78/open-remote/releases) or the source URL in its image description. The archive contains the original tree, vendored Go modules, build scripts, build variables and deployment files. See `packaging/build.sh` for the compile and test commands. The workflow checks the version, license output and signaling server health on both platforms before publishing. ARM64 tests run under QEMU.

**OpenRemote Copyright (c) 2026 pepedd864**. Distributed under [GPL-3.0-only](LICENSE), without warranty. See [NOTICE](NOTICE) and the bundled third-party notices. Packaging changes from December 30, 2026 include cross-compilation, license files in the container and prebuilt image references in Compose. The original application source is unchanged.
