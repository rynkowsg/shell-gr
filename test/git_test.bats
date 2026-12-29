#!/usr/bin/env bats
# Copyright (c) 2024-2026 Greg Rynkowski. All rights reserved.
# License: MIT License

# Path Initialization
_SCRIPT_PATH=$([[ $0 =~ /(bats-exec-(file|test)|bats-gather-tests)$ ]] && echo "${BATS_TEST_FILENAME}" || echo "${BASH_SOURCE[0]:-$0}")
_TEST_DIR="$(cd "$(dirname "${_SCRIPT_PATH}")" && pwd -P || exit 1)"
_ROOT_DIR="$(cd "${_TEST_DIR}/.." && pwd -P || exit 1)"
_SHELL_GR_DIR="${_ROOT_DIR}"
# Library Sourcing
source "${_SHELL_GR_DIR}/lib/bats_assert.bash" # assert_equal
source "${_SHELL_GR_DIR}/lib/git.bash"         # git_url_ssh_host

git_url_ssh_host_github() { # @test
  result="$(git_url_ssh_host "git@github.com:owner/repo.git")"
  assert_equal "github.com" "${result}"
}

git_url_ssh_host_github_over_https_port() { # @test
  result="$(git_url_ssh_host "ssh://git@ssh.github.com:443/owner/repo.git")"
  assert_equal "ssh.github.com" "${result}"
}

git_url_ssh_host_codeberg() { # @test
  result="$(git_url_ssh_host "git@codeberg.org:owner/repo.git")"
  assert_equal "codeberg.org" "${result}"
}

git_url_ssh_host_ssh_scheme_with_port() { # @test
  result="$(git_url_ssh_host "ssh://git@git.example.com:2222/owner/repo.git")"
  assert_equal "git.example.com" "${result}"
}

git_url_ssh_host_ssh_scheme_without_user() { # @test
  result="$(git_url_ssh_host "ssh://git.example.com/owner/repo.git")"
  assert_equal "git.example.com" "${result}"
}

git_url_ssh_host_https() { # @test
  result="$(git_url_ssh_host "https://github.com/owner/repo.git")"
  assert_equal "" "${result}"
}
