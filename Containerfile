# One ARG selects the Rocky major version and the manifest.
ARG MAJOR=10

# Build context files
FROM scratch AS ctx
COPY build_files /build_files
COPY system_files /system_files
COPY system_files_by_major /system_files_by_major

# Repo files and GPG keys of the target distribution
FROM quay.io/rockylinux/rockylinux:${MAJOR} AS repos

# Source of bootc-base-imagectl and the shared manifests
FROM quay.io/fedora/fedora-bootc:latest AS imagectl

# The builder runs the target distribution, so $basearch and rpm-ostree match
FROM repos AS builder
ARG MAJOR
RUN dnf -y install rpm-ostree selinux-policy-targeted python3 bootc \
 && dnf clean all
COPY --from=imagectl /usr/share/doc/bootc-base-imagectl/ /usr/share/doc/bootc-base-imagectl/
COPY --from=imagectl /usr/libexec/bootc-base-imagectl /usr/libexec/bootc-base-imagectl
COPY manifests/rocky-common.yaml manifests/rocky-${MAJOR}.yaml /usr/share/doc/bootc-base-imagectl/manifests/
RUN find /usr/share/doc/bootc-base-imagectl/manifests -maxdepth 1 -name '*.yaml' ! -name rocky-common.yaml ! -name "rocky-${MAJOR}.yaml" -delete \
 && ln -s "rocky-${MAJOR}.yaml" /usr/share/doc/bootc-base-imagectl/manifests/default.yaml
# /run/rpm-cache is an optional volume from "podman build -v"
RUN --mount=type=bind,from=repos,src=/,dst=/repos,rw \
    /usr/libexec/bootc-base-imagectl build-rootfs --reinject \
      --cachedir /run/rpm-cache \
      --manifest="rocky-${MAJOR}" /repos /target-rootfs

FROM scratch
ARG MAJOR
COPY --from=builder /target-rootfs/ /
LABEL containers.bootc=1 ostree.bootable=1
ENV container=oci
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]
RUN --mount=type=bind,from=ctx,src=/,dst=/ctx \
    --mount=type=tmpfs,dst=/tmp \
    MAJOR="${MAJOR}" /ctx/build_files/base.sh
RUN bootc container lint --fatal-warnings
