# syntax=docker/dockerfile:1

# GitHub CLI, built from the source of the official release with one change:
# golang.org/x/net is raised from v0.63.0 to v0.64.0. The released gh 2.107.0
# binary (latest on 2026-12-16) contains x/net v0.63.0 with two High findings
# fixed in v0.64.0 (CVE-2026-97044, CVE-2026-97047). The audit gate blocks
# High/Critical findings, and gh's trunk already uses v0.64.0. Once a gh release
# ships x/net >= v0.64.0, return to GitHub's signed apt repository (see
# docs/maintenance-validation.md) and drop this stage.
# The tag is checked against its commit, and go.sum (verified against the Go
# checksum database) pins every module.
FROM golang:1.27.5-trixie@sha256:0927a69e8e51ee2a7c8a9eebd81faf0dc9b363f3192a7e84f8c9b41635565f3c AS gh-build
ARG GH_VERSION=2.107.0
ARG GH_COMMIT=402901daf95f1035868ff9b3ca73ed4e5a9c9e5c
ARG GH_XNET_VERSION=v0.64.0
RUN git clone --quiet --depth 1 --branch "v$GH_VERSION" https://github.com/cli/cli /src/gh \
    && cd /src/gh \
    && test "$(git rev-parse HEAD)" = "$GH_COMMIT" \
    && go get "golang.org/x/net@$GH_XNET_VERSION" \
    && go mod tidy \
    && test "$(git diff --name-only | tr '\n' ' ')" = "go.mod go.sum " \
    && CGO_ENABLED=0 go build -trimpath \
        -ldflags "-s -w -X github.com/cli/cli/v2/internal/build.Version=$GH_VERSION" \
        -o /out/gh ./cmd/gh \
    && /out/gh --version \
    && go version -m /out/gh | grep -Eq "golang.org/x/net[[:space:]]+$GH_XNET_VERSION[[:space:]]"

FROM eclipse-temurin:25.0.5.1_2-jdk-noble@sha256:0538ad255ad3893e3598b0b46f0314ae258481d483428c28f0ec3743602ac210

ENV DEBIAN_FRONTEND=noninteractive

# The base image has no git, ssh, curl or less. libicu74, libkrb5-3 and
# libgssapi-krb5-2 are native libraries of the Live Share agent that the base
# image lacks (libssl3t64, zlib1g and libstdc++6 are already there).
RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
        bash-completion \
        ca-certificates \
        curl \
        git \
        jq \
        less \
        libgssapi-krb5-2 \
        libicu74 \
        libkrb5-3 \
        locales \
        nano \
        openssh-client \
        sudo \
        tzdata \
        unzip \
    && sed -i '/ja_JP.UTF-8/s/^# //g' /etc/locale.gen \
    && locale-gen ja_JP.UTF-8 \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*
# TZ here is only the image default; devcontainer.json passes the host's TZ.
ENV LANG=ja_JP.UTF-8 LANGUAGE=ja_JP:ja LC_ALL=ja_JP.UTF-8 TZ=Asia/Tokyo
RUN ln -snf /usr/share/zoneinfo/Asia/Tokyo /etc/localtime \
    && echo Asia/Tokyo > /etc/timezone

COPY --from=gh-build /out/gh /usr/local/bin/gh
RUN gh completion -s bash > /usr/share/bash-completion/completions/gh

COPY --chmod=644 shell/gitconfig /etc/gitconfig
COPY --chmod=644 shell/bashrc /etc/devcontainer/bashrc
# github.com host keys: no trust-on-first-use prompt, and no silent acceptance
# of another key. Keys of other hosts go to the user's ~/.ssh/known_hosts.
COPY --chmod=644 ssh/ssh_known_hosts /etc/ssh/ssh_known_hosts

ARG USER_UID=1000
ARG USER_GID=1000
# /commandhistory is the mount point of the shell-history volume. A new named
# volume copies this directory's mode. It is world-writable with the sticky bit
# (like /tmp) because Dev Containers may change the user's UID to match the
# host, and that change only re-owns the home directory.
# gitconfig-ssh is /etc/gitconfig without the rule that turns github.com SSH
# remotes into HTTPS; GIT_CONFIG_SYSTEM can point to it to keep SSH.
# COPY --chmod also applies to the directory it creates, hence the chmod.
RUN if id ubuntu >/dev/null 2>&1; then \
      usermod -l vscode -d /home/vscode -m ubuntu && groupmod -n vscode ubuntu; \
    else groupadd --gid "$USER_GID" vscode && useradd --uid "$USER_UID" --gid "$USER_GID" -m -s /bin/bash vscode; fi \
    && echo 'vscode ALL=(root) NOPASSWD:ALL' > /etc/sudoers.d/vscode \
    && chmod 0440 /etc/sudoers.d/vscode \
    && printf '\n# Dev Container shell additions (history volume, git aliases).\n[ -r /etc/devcontainer/bashrc ] && . /etc/devcontainer/bashrc\n' >> /home/vscode/.bashrc \
    && install -d -m 1777 /commandhistory \
    && chmod 755 /etc/devcontainer \
    && cp /etc/gitconfig /etc/devcontainer/gitconfig-ssh \
    && git config --file /etc/devcontainer/gitconfig-ssh --remove-section url.https://github.com/
ENV DEBIAN_FRONTEND=
USER vscode
WORKDIR /workspaces
