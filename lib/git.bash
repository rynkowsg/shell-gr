#!/usr/bin/env bash
# Copyright (c) 2024-2026 Greg Rynkowski. All rights reserved.
# License: MIT License

is_git_repository() {
  git rev-parse --git-dir >/dev/null 2>&1
}

# Succeeds when the current directory is the root of a repo, not just somewhere inside one.
is_git_repository_root_dir() {
  is_git_repository && [ "$(git rev-parse --show-toplevel)" = "$(pwd -P)" ]
}

# Prints the host of an SSH repo URL, e.g. "codeberg.org" for "git@codeberg.org:owner/repo.git"
# or "host" for "ssh://git@host:2222/owner/repo.git". The port is left out.
# Prints nothing for a URL that does not go over SSH, like "https://...".
git_url_ssh_host() {
  local url="${1}"
  local host
  case "${url}" in
    ssh://*)
      host="${url#ssh://}"
      host="${host%%/*}"
      host="${host#*@}"
      host="${host%%:*}"
      echo "${host}"
      ;;
    *://*)
      echo ""
      ;;
    *@*:*)
      host="${url#*@}"
      host="${host%%:*}"
      echo "${host}"
      ;;
    *)
      echo ""
      ;;
  esac
}
