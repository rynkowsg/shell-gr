# Changelog

## [Unreleased]

[Unreleased]: https://github.com/rynkowsg/shell-gr/compare/v0.10.0..main

## [0.10.0](https://github.com/rynkowsg/shell-gr/commits/v0.10.0) (2026-12-29)

- **ssh**: Group `known_hosts` entries by forge and give `github.com` and `ssh.github.com` one shared entry per key
- **ssh**: Add `GR_SSH__VALIDATE_HOST` to validate the SSH identity against a given host, e.g. `codeberg.org`; GitHub stays the default
- **ssh**: Fail the validation only when `ssh` itself fails (exit code 255), and report its real exit code
- **ssh**: Add Codeberg host keys to `known_hosts`
- **checkout**: Keep the GitHub token out of the printed repo URL
- **git**: Add `git_url_ssh_host` to get the host of an SSH repo URL
- **mask**: Add `mask_presence` to log whether a secret is set without its content or length

## [0.9.1](https://github.com/rynkowsg/shell-gr/commits/v0.9.1) (2026-12-16)

- **checkout**: Deepen with `GR_GITCO__DEPTH_UNTIL_TAG` until every commit since the tag is fetched, so the commits of a branch merged since the tag are counted too, e.g. by GitVersion

## [0.9.0](https://github.com/rynkowsg/shell-gr/commits/v0.9.0) (2026-11-24)

- **checkout**: Replace `GR_GITCO__DEPTH_UNTIL_LAST_TAG` with `GR_GITCO__DEPTH_UNTIL_TAG`, which deepens until a tag whose name matches the given regex (breaking change)
- **checkout**: Add `GR_GITCO__DEPTH_UNTIL_BRANCH` to fetch the base branch and deepen it with HEAD until they share history, so tools like GitVersion find the merge base
- **checkout**: Fail the checkout when deepening fails

## [0.8.0](https://github.com/rynkowsg/shell-gr/commits/v0.8.0) (2026-11-23)

- **checkout**: Reuse an existing repo in the destination only when the destination is its root, so a checkout into a subdirectory leaves the outer repo untouched
- **checkout**: Add `GR_GITCO__REMOTE_NAME` to name the remote, "origin" by default, and set the upstream of the checked out branch
- **checkout**: Add `GR_GITCO__DEPTH_UNTIL_LAST_TAG` to deepen a shallow checkout until it reaches the last tag

## [0.7.0](https://github.com/rynkowsg/shell-gr/commits/v0.7.0) (2026-09-10)

- **path**: Add `path_prepend` to put a directory in front of a PATH-like string unless it is already there
- **format**: Name the missing file when a pre/post-format patch is not found
- **format**: Report a failed `git apply` under `set -e`, which used to exit without printing the reason
- **format**: Apply the pre-format patch once per run, so formatting more than one shell dialect no longer fails

## [0.6.0](https://github.com/rynkowsg/shell-gr/commits/v0.6.0) (2026-08-27)

- **install**: Add fns to install [circleci-cli](https://github.com/CircleCI-Public/circleci-cli)
- **install**: Fail the download on an HTTP error instead of saving the error page as the archive

## [0.5.1](https://github.com/rynkowsg/shell-gr/commits/v0.5.1) (2026-08-27)

- **install**: Correct 'xarg' typo to 'xargs' in dependency lists
- **install**: Document why jet download skips checksum verification

## [0.5.0](https://github.com/rynkowsg/shell-gr/commits/v0.5.0) (2026-05-30)

- **mask**: Add `mask` function to mask sensitive values with asterisks
- **checksum**: Improve checksum verification
- **checksum**: Fix 'bad substitution' error on MacOS (`${var,,}` syntax requires Bash 4.0+)
- **color**: Fix missing shellcheck disable comments

## [0.4.0](https://github.com/rynkowsg/shell-gr/commits/v0.4.0) (2024-06-24)

- **install**: Fix installation on Apple M1
- **install**: Add fns to install [jet](https://github.com/borkdude/jet)
- **install**: Show curl progress bar when installing clj-kondo & garden-cli

## [0.3.0](https://github.com/rynkowsg/shell-gr/commits/v0.3.0) (2024-04-18)

- **install**: Add fns to install [clj-kondo](https://github.com/clj-kondo/clj-kondo)
- **install**: Add fns to install [garden-cli](https://github.com/nextjournal/garden-cli)
- **normalize**: Add function to unset overridden `cd`

## [0.2.2](https://github.com/rynkowsg/shell-gr/commits/v0.2.2) (2024-03-26)

BREAKING CHANGES:

- **error**: Restore 'set -e' state immediately in `run_with_unset_e`

## [0.2.1](https://github.com/rynkowsg/shell-gr/commits/v0.2.1) (2024-03-25)

FIXES:

- **asdf**: Fix path initialization when `SHELL_GR_DIR` not defined
- **text:** Fix `append_if_not_exists` for non-existing files

## [0.2.0](https://github.com/rynkowsg/shell-gr/commits/v0.2.0) (2024-03-23)

FIXES:
- Fix `SHELL_GR_DIR` for `$0=/usr/local/bin/bash`
- Fix `BASH_SOURCE[0]: unbound variable` (2024-03-18)

NEW:
- **circleci:** Add `fix_home_in_old_images` & `print_common_debug_info`
- **error:** Add `error_exit` & `assert_command_exist`
- **git_checkout_advanced:** Add `git_checkout_advanced`
- **git_lfs:** Add `setup_git_lfs`
- **github:** Add `github_authorized_repo_url`
- **ssh**: Add `setup_ssh`
- **temp:** Add `temp_file` & `temp_dir`

List of changes: [`v0.1.0..v0.2.0`](https://github.com/rynkowsg/shell-gr/commit/v0.1.0..v0.2.0)

## [0.1.0](https://github.com/rynkowsg/shell-gr/commits/v0.1.0) (2024-03-15)

The initial version contain following libraries:
```text
% tree lib
lib
├── color.bash
├── dict.bash
├── error.bash
├── fs.bash
├── install
│   ├── asdf.bash
│   └── asdf_circleci.bash
├── install_common.bash
├── log.bash
├── log_detailed.bash
├── log_utils.bash
├── text.bash
├── tool
│   ├── format.bash
│   └── lint.bash
└── trap.bash
```
