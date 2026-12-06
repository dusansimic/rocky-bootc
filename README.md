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

## Local development

Prerequisites: podman, mise, sudo, qemu (for `vm`).

```sh
mise install
mise run lint
mise run build --major 10      # or 9; image: localhost/rocky-bootc:<major>
cp disk_config/local.example.toml disk_config/local.toml   # add user and SSH key
mise run disk --major 10       # qcow2 in output/
mise run vm --major 10         # boot it with qemu/KVM
```

The local build uses the host network and leaves two CPU cores free.
RPM downloads are cached in `.cache/rpm-<major>-<arch>`.
The next builds reuse them.

## Verify signature

TODO

## Build

`.github/workflows/build.yml` runs on push to `main`, on pull requests, daily at 04:00 UTC and by hand.
It has two jobs:

1. `lint`: shellcheck, shfmt, actionlint and hadolint.
2. `build`: a matrix of Rocky 9 and 10 on amd64 and arm64 (native runners).
   Steps: restore RPM cache, build the image, save the RPM cache (not on pull requests),
   inspect, add OCI labels (`org.opencontainers.image.version` is `<VERSION_ID>.<YYYYMMDD>`),
   rechunk, and write a summary.

The workflow does not push images yet.
The RPM cache key is `rpm-<major>-<arch>-<hash of manifests>-<date>`.
A run falls back to the newest older cache of the same major and arch.

Manifests are in `manifests/`: `rocky-common.yaml` holds the shared Rocky fixes,
`rocky-9.yaml` and `rocky-10.yaml` set the release.

## Downstream contract

TODO
