# syntax=docker/dockerfile:1

FROM eclipse-temurin:25.0.5.1_2-jdk-noble@sha256:0538ad255ad3893e3598b0b46f0314ae258481d483428c28f0ec3743602ac210

ENV DEBIAN_FRONTEND=noninteractive

# The GitHub CLI comes from GitHub's own apt repository because Ubuntu's gh is
# far behind. apt accepts that repository only when it is signed with this key.
# The key file is committed (source:
# https://cli.github.com/packages/githubcli-archive-keyring.gpg) and CI checks
# its SHA-256 against .devcontainer/apt/SHA256SUMS. The package ships the bash
# completion. From 2026-12-16 to 2026-12-22 gh was built from source instead,
# because gh 2.107.0 bundled golang.org/x/net v0.63.0 with two High findings;
# gh 2.108.0 ships x/net v0.64.0 (see docs/maintenance-validation.md).
COPY --chmod=644 apt/githubcli-archive-keyring.gpg /usr/share/keyrings/githubcli-archive-keyring.gpg

# The base image has no git, ssh, curl or less. libicu74, libkrb5-3 and
# libgssapi-krb5-2 are native libraries of the Live Share agent that the base
# image lacks (libssl3t64, zlib1g and libstdc++6 are already there).
RUN echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
        bash-completion \
        ca-certificates \
        curl \
        gh \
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
