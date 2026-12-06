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

Prerequisites: podman, mise, sudo.

```sh
mise install
mise run lint
```

## Verify signature

TODO

## Build

TODO

## Downstream contract

TODO
