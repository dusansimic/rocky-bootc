# rocky-bootc

A Rocky Linux bootc base image.

It uses the upstream bootc `standard` manifest tier plus Rocky fixes.
It is available for Rocky Linux 9 and 10, on x86_64 and aarch64.
Images are signed with cosign.

Note: Rocky 10 on x86_64 needs an x86-64-v3 CPU (Haswell or newer).
Use Rocky 9 on older x86 hardware.

## Image

```
ghcr.io/dusansimic/rocky-bootc
```

## Tags

| Tag | Meaning |
| --- | --- |
| `10` | Latest Rocky 10 build |
| `10.3` | Latest build of Rocky 10.3 |
| `10.3-YYYYMMDD` | Rocky 10.3 build on a date |
| `10-YYYYMMDD` | Rocky 10 build on a date |
| `10-sha-<7>` | Build of a Git commit (7 characters) |
| `latest` | Same as `10` |

The same scheme applies to Rocky 9 (`9`, `9.9`, and so on).

## Use

Use this image as a base for your own images:

```Containerfile
FROM ghcr.io/dusansimic/rocky-bootc:10
```

Pin a digest in your own repository if you want repeatable builds.
## Older minors (vault)

Rocky keeps only the latest minor of a major (9.9, 10.3) in its mirrors.
Older minors (for example 9.8 or 10.2) are in the vault:
`https://dl.rockylinux.org/vault/rocky/<minor>/`.
The image build can use a vault minor. Then the packages come from that minor,
and the repo files of the image point to the vault of that minor,
so `dnf` in derived images stays on it.

Supported range: see `vault.json` (`min` per major, `exclude` for minors that do not work).
The latest minor is not a vault build. It uses the normal build.

Build one locally:

```sh
mise run build --major 9 --minor 9.8   # image: localhost/rocky-bootc:9.8
```

The `MINOR` build argument is empty for the latest minor.
`build_files/vault-repos.sh <minor>` rewrites the repo files; the build runs it twice
(repo files for `build-rootfs`, and the repo files of the final image).

### Vault images in the registry

| Tag | Meaning |
| --- | --- |
| `<minor>` (for example `9.8`) | Newest build of that minor |
| `<minor>-<YYYYMMDD>` | Build of that minor on that date |
| `<minor>-sha-<7>` | Build of that minor from that commit |
| `<minor>-amd64`, `<minor>-arm64` | Per-arch images (parts of the signed list) |

Vault builds never get the `<major>` or `latest` tags.
The workflow `build-vault.yml` builds them for amd64 and arm64.
It runs every Monday at 05:00 UTC, on pushes to `main` that change build inputs, and by hand
(`workflow_dispatch`, optional `minors` input, for example `9.8,10.2`).
A pull request builds only the newest and oldest vault minor of each major, on amd64, and pushes nothing.

The plan job reads `https://dl.rockylinux.org/pub/rocky/` (latest minor of each major)
and `https://dl.rockylinux.org/vault/rocky/`. It builds the vault minors that are
older than the latest minor, not below `min` in `vault.json`, and not in `exclude`.
New vault minors are picked up with no change to the workflow.

How a minor moves to the vault: while a minor is the latest one (for example 9.9),
the normal build owns the tag `9.9` (it is also tagged `9`). When Rocky
releases the next minor and moves 9.9 to the vault, the plan job sees 9.9 in the vault
below the new latest and builds it as a vault image.
From then the vault build owns the tag `9.9`. The tags `9` and `latest` go to the new latest minor.

## Local development

Prerequisites: podman, mise, sudo, qemu (for `vm`).

```sh
mise install
mise run lint
mise run build --major 10      # or 9; image: localhost/rocky-bootc:<major>
# add --minor 10.2 for an older minor (see "Older minors")
cp disk_config/local.example.toml disk_config/local.toml   # add user and SSH key
mise run disk --major 10       # qcow2 in output/
mise run vm --major 10         # boot it with qemu/KVM
```

The local build uses the host network and leaves two CPU cores free.
RPM downloads are cached in `.cache/rpm-<major or minor>-<arch>`.
The next builds reuse them.

## Verify signature

Each release is a manifest list. It is signed with cosign (one key pair for this repository).
The public key is `cosign.pub` in this repository.
It is also in the image at `/etc/pki/containers/rocky-bootc.pub`.

```sh
cosign verify --key cosign.pub ghcr.io/dusansimic/rocky-bootc:10
```

The signatures use the old cosign bundle format, because `containers/image` (podman, bootc)
cannot read the new one yet. `cosign verify` (3.x) needs no extra flag for them.

## Install or switch

Run this on a system that already runs rocky-bootc.
The image has the signature policy and the key:

```sh
sudo bootc switch --enforce-container-sigpolicy ghcr.io/dusansimic/rocky-bootc:10
```

A different bootc system (not rocky-bootc) does not have the policy and the key yet.
Add them first, then switch:

```sh
sudo install -D -m 0644 cosign.pub /etc/pki/containers/rocky-bootc.pub
# Add this entry to transports.docker in /etc/containers/policy.json:
#   "ghcr.io/dusansimic/rocky-bootc": [{"type": "sigstoreSigned",
#     "keyPath": "/etc/pki/containers/rocky-bootc.pub",
#     "signedIdentity": {"type": "matchRepository"}}]
# Set the top-level "default" to [{"type": "reject"}] and allow other images
# explicitly, e.g. transports.docker."" = [{"type": "insecureAcceptAnything"}]
# Add system_files/etc/containers/registries.d/rocky-bootc.yaml to /etc/containers/registries.d/
```

Without `--enforce-container-sigpolicy`, bootc does not check the signature.
With it, bootc refuses a policy whose top-level `default` is `insecureAcceptAnything`.

## Signature policy files

- `system_files/etc/pki/containers/rocky-bootc.pub`: copy of `cosign.pub`. Lint fails if they differ.
- `system_files_by_major/<major>/etc/containers/policy.json`: full policy file.
  It is the default file of the Rocky release plus the entry for this repository.
  The top-level default is `reject`; every transport and other registries get an explicit
  `insecureAcceptAnything` entry, so only rocky-bootc images need a signature.
  The defaults differ (Rocky 9 uses GPG keys for Red Hat registries, Rocky 10 uses sigstore keys),
  so each major has its own file. Rocky 10 ships its default in `/usr/share/containers/`.
- `system_files/etc/containers/registries.d/rocky-bootc.yaml`: reads signatures from the registry.

## Build

`.github/workflows/build.yml` runs on push to `main`, on pull requests, daily at 04:00 UTC and by hand.
It has three jobs:

1. `lint`: shellcheck, shfmt, [arbitre](https://arbitre.jdx.dev) and hadolint.
2. `build`: a matrix of Rocky 9 and 10 on amd64 and arm64 (native runners).
   Steps: restore RPM cache, build the image, save the RPM cache (not on pull requests),
   inspect, add OCI labels (`org.opencontainers.image.version` is `<VERSION_ID>.<YYYYMMDD>`),
   rechunk, push the per-arch image, and write a summary.
3. `manifest`: manifest list, tags, signature (not on pull requests).

On pushes to `main`, schedule and manual runs (not pull requests) it also publishes:
the `build` job pushes `<major>-<arch>` and saves a metadata artifact,
the `manifest` job (per major) creates the manifest list, pushes all tags,
signs the list with cosign and verifies it.
`.github/workflows/cleanup.yml` runs weekly (Sunday 03:00 UTC).
It deletes untagged package versions older than 14 days
with `dataaxiom/ghcr-cleanup-action`. That tool keeps the per-arch children of kept manifest lists
and the cosign signatures of kept images. Manual runs have a `dry-run` input (default on).

The secret `SIGNING_SECRET` holds the cosign private key. The key has no password.
The RPM cache key is `rpm-<major>-<arch>-<hash of manifests>-<date>`.
A run falls back to the newest older cache of the same major and arch.

Manifests are in `manifests/`: `rocky-common.yaml` holds the shared Rocky fixes,
`rocky-9.yaml` and `rocky-10.yaml` set the release.

## Downstream contract

A downstream repository:

- starts with `FROM ghcr.io/dusansimic/rocky-bootc:<major>`;
- uses its own cosign key pair (never this repository's key);
- ships its own public key (for example `/etc/pki/containers/<name>.pub`)
  and its own `policy.json` entry for its own image path.
  It can keep or remove the rocky-bootc entry (the base policy already has it);
- adds a `registries.d` file with `use-sigstore-attachments: true` for its image path;
- builds its own disk images (ISO, qcow2) if it needs them.
