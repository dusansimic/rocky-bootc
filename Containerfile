# One ARG selects the Rocky major version and the manifest.
ARG MAJOR=10
# Empty: latest minor of the major. "9.8": vault minor (repos and image point to the vault).
ARG MINOR=

# Build context files
FROM scratch AS ctx
COPY build_files /build_files
COPY system_files /system_files
COPY system_files_by_major /system_files_by_major

# Repo files and GPG keys of the target distribution.
# The rockylinux image of a minor has the repo files and keys of that minor
FROM quay.io/rockylinux/rockylinux:${MINOR:-${MAJOR}} AS repos
ARG MINOR
RUN --mount=type=bind,from=ctx,src=/build_files,dst=/ctx \
    if [ -n "${MINOR}" ]; then bash /ctx/vault-repos.sh "${MINOR}"; fi

# Source of bootc-base-imagectl and the shared manifests
FROM quay.io/fedora/fedora-bootc:latest AS imagectl

# The builder always runs the latest minor, so rpm-ostree and bootc are current
FROM quay.io/rockylinux/rockylinux:${MAJOR} AS builder
ARG MAJOR
ARG MINOR
RUN dnf -y install rpm-ostree selinux-policy-targeted python3 bootc \
 && dnf clean all
COPY --from=imagectl /usr/share/doc/bootc-base-imagectl/ /usr/share/doc/bootc-base-imagectl/
COPY --from=imagectl /usr/libexec/bootc-base-imagectl /usr/libexec/bootc-base-imagectl
COPY manifests/rocky-common.yaml manifests/rocky-${MAJOR}.yaml /usr/share/doc/bootc-base-imagectl/manifests/
RUN find /usr/share/doc/bootc-base-imagectl/manifests -maxdepth 1 -name '*.yaml' ! -name rocky-common.yaml ! -name "rocky-${MAJOR}.yaml" -delete \
 && ln -s "rocky-${MAJOR}.yaml" /usr/share/doc/bootc-base-imagectl/manifests/default.yaml
# /run/rpm-cache is an optional volume from "podman build -v"
# dnf-bootc exists since Rocky 9.6 (Rocky 10 has it in all minors).
# A manifest package cannot be excluded, so it is installed here, except in old minors.
# ${dnf_bootc} must split into words
# hadolint ignore=SC2086
RUN --mount=type=bind,from=repos,src=/,dst=/repos,rw \
    dnf_bootc="--install dnf-bootc"; \
    case "${MAJOR}-${MINOR}" in 9-9.[0-5]) dnf_bootc="" ;; esac; \
    /usr/libexec/bootc-base-imagectl build-rootfs --reinject \
      --cachedir /run/rpm-cache ${dnf_bootc} \
      --manifest="rocky-${MAJOR}" /repos /target-rootfs
# Old bootc cannot lint its own image (see the last step): use the newer bootc of the builder
RUN case "${MAJOR}-${MINOR}" in \
      9-9.[0-5]) bootc container lint --rootfs /target-rootfs --fatal-warnings ;; \
    esac

FROM scratch
ARG MAJOR
ARG MINOR
COPY --from=builder /target-rootfs/ /
LABEL containers.bootc=1 ostree.bootable=1
ENV container=oci
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]
RUN --mount=type=bind,from=ctx,src=/,dst=/ctx \
    --mount=type=tmpfs,dst=/tmp \
    MAJOR="${MAJOR}" MINOR="${MINOR}" /ctx/build_files/base.sh
# Rocky 9.5 and older: the image bootc cannot lint (no --fatal-warnings, or it refuses
# to run), so the builder bootc linted the rootfs. All other builds lint here.
RUN case "${MAJOR}-${MINOR}" in \
      9-9.[0-5]) echo "linted in the builder stage" ;; \
      *) bootc container lint --fatal-warnings ;; \
    esac
