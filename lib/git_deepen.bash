#!/usr/bin/env bash
# Copyright (c) 2026 Greg Rynkowski. All rights reserved.
# License: MIT License

# Path Initialization
if [ -n "${SHELL_GR_DIR:-}" ]; then
  _SHELL_GR_DIR="${SHELL_GR_DIR}"
elif [ -z "${_SHELL_GR_DIR:-}" ]; then
  _SCRIPT_PATH_1="${BASH_SOURCE[0]:-$0}"
  _SCRIPT_PATH="$([[ ! "${_SCRIPT_PATH_1}" =~ /bash$ ]] && readlink -f "${_SCRIPT_PATH_1}" || exit 1)"
  _SCRIPT_DIR="$(cd "$(dirname "${_SCRIPT_PATH}")" && pwd -P || exit 1)"
  _ROOT_DIR="$(cd "${_SCRIPT_DIR}/.." && pwd -P || exit 1)"
  _SHELL_GR_DIR="${_ROOT_DIR}"
fi
# Library Sourcing
source "${_SHELL_GR_DIR}/lib/color.bash" # GREEN, NC, RED, YELLOW

# Prints the remote and the refspec of the upstream of the current branch,
# separated by a space. Prints nothing for a detached HEAD or a branch without
# an upstream.
_git_deepen_upstream() {
  # Without a ref, for-each-ref would list every ref, so a detached HEAD is
  # checked first.
  local head_ref
  head_ref="$(git symbolic-ref -q HEAD || true)"
  if [ -z "${head_ref}" ]; then
    return 0
  fi
  local upstream_remote upstream_remote_ref upstream_tracking_ref
  read -r upstream_remote upstream_remote_ref upstream_tracking_ref \
    <<<"$(git for-each-ref --format="%(upstream:remotename) %(upstream:remoteref) %(upstream)" "${head_ref}")"
  if [ -z "${upstream_remote_ref}" ]; then
    return 0
  fi
  # The refspec names only the branch of HEAD, since a bare
  # `git fetch <remote>` takes every branch the remote has.
  printf "%s %s\n" "${upstream_remote}" "${upstream_remote_ref}:${upstream_tracking_ref}"
}

# Succeeds when some commit of HEAD since the given commit is on the shallow
# boundary, so its parents are not fetched yet.
# $1 - commit, e.g. the commit of a tag
_git_deepen_cut_since() {
  local -r since="${1}"
  [ "$(git rev-parse --is-shallow-repository)" = "true" ] || return 1
  # grep reads all its input, so rev-list never gets SIGPIPE under pipefail.
  git rev-list HEAD --not "${since}" \
    | grep -F -x -f "$(git rev-parse --git-path shallow)" >/dev/null
}

# Deepens a shallow repo until the history of HEAD reaches a tag whose name
# matches a regex, and until every commit since that tag is fetched, then
# fetches the matching tags found in that history. --deepen counts commits from
# the tip, so a branch merged since the tag can still be cut off when the tag
# shows up. Tools like GitVersion count every commit since the tag.
# Each round deepens twice as much as the one before. When no matching tag
# shows up within these rounds, or the remote has none, it fetches the full
# history. A repo with the full history is not deepened, but it still gets the
# matching tags in that history when they were not fetched.
# Works in the current directory.
# Inputs:
# GR_GITDEEPEN__REMOTE    - remote name, e.g. origin
# GR_GITDEEPEN__REFSPEC   - refspec to deepen, e.g. refs/heads/main:refs/remotes/origin/main
# GR_GITDEEPEN__TAG_REGEX - extended regex (ERE) the tag name has to match,
#                           e.g. ^v[0-9]+\.[0-9]+\.[0-9]+$; empty matches any tag
# The remote and the refspec left empty are taken from the upstream of the
# current branch. When they are neither given nor found there, the function
# fails.
git_deepen_to_tag() {
  local remote="${GR_GITDEEPEN__REMOTE:-}"
  local refspec="${GR_GITDEEPEN__REFSPEC:-}"
  local -r tag_regex="${GR_GITDEEPEN__TAG_REGEX:-}"
  local -r max_rounds=6

  printf "${GREEN}%s${NC}\n" "Deepening to a tag..."
  printf "%s\n" "- tag regex: ${tag_regex}"
  # Bash returns 2 from =~ when the regex itself is invalid.
  local regex_status=0
  # shellcheck disable=SC2319 # the status of the =~ test is the one needed here
  [[ "" =~ ${tag_regex} ]] || regex_status=$?
  if [ "${regex_status}" -eq 2 ]; then
    printf "${RED}%s${NC}\n" "Can not deepen: the tag regex is invalid."
    return 1
  fi
  local local_tag
  local_tag="$(git for-each-ref --merged HEAD --sort=-creatordate --format="%(refname:strip=2)" refs/tags \
    | grep -E -m 1 -e "${tag_regex}" || true)"
  if [ -n "${local_tag}" ]; then
    printf "%s\n" "- tag already in history: ${local_tag}"
    printf "%s\n" ""
    return 0
  fi

  local upstream_remote upstream_refspec
  read -r upstream_remote upstream_refspec <<<"$(_git_deepen_upstream)"
  remote="${remote:-"${upstream_remote}"}"
  refspec="${refspec:-"${upstream_refspec}"}"
  if [ -z "${remote}" ] || [ -z "${refspec}" ]; then
    printf "${RED}%s${NC}\n" "Can not deepen: the remote or the refspec is neither given nor found in the upstream of HEAD."
    return 1
  fi
  readonly remote refspec
  printf "%s\n" "- remote: ${remote}"
  printf "%s\n" "- refspec: ${refspec}"

  # Map each matching remote tag to the commit it points to. An annotated tag
  # is listed twice, and its line ending with "^{}" holds the commit, so that
  # line wins.
  local -A tag_commits=()
  local sha ref name
  while read -r sha ref; do
    name="${ref#refs/tags/}"
    [[ "${name%"^{}"}" =~ ${tag_regex} ]] || continue
    if [[ "${name}" == *"^{}" ]]; then
      tag_commits["${name%"^{}"}"]="${sha}"
    elif [ -z "${tag_commits["${name}"]:-}" ]; then
      tag_commits["${name}"]="${sha}"
    fi
  done < <(git ls-remote --tags "${remote}")
  # Turn it around to look up tags by commit. Ref names cannot hold spaces, so
  # the names of tags on one commit are kept in one space separated string.
  local -A commit_tags=()
  for name in "${!tag_commits[@]}"; do
    commit_tags["${tag_commits["${name}"]}"]+="${name} "
  done

  local step=10
  local round=0
  local found_sha
  local -a found_names found_refspecs names
  while true; do
    found_sha=""
    found_names=()
    found_refspecs=()
    if [ ${#commit_tags[@]} -gt 0 ]; then
      # grep streams the history, so even a long one is never held in memory.
      # rev-list starts from HEAD, so the first tag found is the nearest one.
      while read -r sha; do
        found_sha="${found_sha:-"${sha}"}"
        read -r -a names <<<"${commit_tags["${sha}"]}"
        for name in "${names[@]}"; do
          found_names+=("${name}")
          found_refspecs+=("refs/tags/${name}:refs/tags/${name}")
        done
      done < <(git rev-list HEAD | grep -F -x -f <(printf "%s\n" "${!commit_tags[@]}"))
    fi
    if [ ${#found_refspecs[@]} -gt 0 ]; then
      if ! _git_deepen_cut_since "${found_sha}"; then
        git fetch --no-tags "${remote}" "${found_refspecs[@]}"
        printf "%s\n" "- found tag: ${found_names[0]}"
        printf "%s\n" ""
        return 0
      fi
      printf "%s\n" "- found tag ${found_names[0]}, but some commits since it are not fetched yet"
    fi
    if [ "$(git rev-parse --is-shallow-repository)" != "true" ]; then
      printf "${YELLOW}%s${NC}\n" "- no matching tag in the history of HEAD"
      printf "%s\n" ""
      return 0
    fi
    round=$((round + 1))
    if [ ${#commit_tags[@]} -eq 0 ] || [ "${round}" -gt "${max_rounds}" ]; then
      printf "%s\n" "- fetching the full history"
      git fetch --no-tags --unshallow "${remote}" "${refspec}"
    else
      printf "%s\n" "- deepening by ${step} commits"
      git fetch --no-tags --deepen "${step}" "${remote}" "${refspec}"
      step=$((step * 2))
    fi
  done
}

# Fetches the tip of a branch and deepens it together with HEAD until their
# histories meet, so `git merge-base HEAD <remote>/<branch>` works.
# The branch lands in refs/remotes/<remote>/<branch>.
# Each round deepens twice as much as the one before. When the histories do
# not meet within these rounds, it fetches the full history of both.
# Works in the current directory.
# Inputs:
# GR_GITDEEPEN__REMOTE  - remote name, e.g. origin
# GR_GITDEEPEN__REFSPEC - refspec of HEAD to deepen, e.g. refs/heads/feature:refs/remotes/origin/feature
# GR_GITDEEPEN__BRANCH  - branch name on the remote, e.g. main
# The remote and the refspec left empty are taken from the upstream of the
# current branch. When they are neither given nor found there, or the branch is
# not given, the function fails.
git_deepen_to_branch() {
  local remote="${GR_GITDEEPEN__REMOTE:-}"
  local head_refspec="${GR_GITDEEPEN__REFSPEC:-}"
  local -r branch="${GR_GITDEEPEN__BRANCH:-}"
  local -r max_rounds=6

  printf "${GREEN}%s${NC}\n" "Deepening to a branch..."
  local upstream_remote upstream_refspec
  read -r upstream_remote upstream_refspec <<<"$(_git_deepen_upstream)"
  remote="${remote:-"${upstream_remote}"}"
  head_refspec="${head_refspec:-"${upstream_refspec}"}"
  if [ -z "${remote}" ] || [ -z "${head_refspec}" ]; then
    printf "${RED}%s${NC}\n" "Can not deepen: the remote or the refspec is neither given nor found in the upstream of HEAD."
    return 1
  fi
  if [ -z "${branch}" ]; then
    printf "${RED}%s${NC}\n" "Can not deepen: the branch is not given."
    return 1
  fi
  readonly remote head_refspec
  local -r tracking_ref="refs/remotes/${remote}/${branch}"
  local -r branch_refspec="refs/heads/${branch}:${tracking_ref}"
  printf "%s\n" "- remote: ${remote}"
  printf "%s\n" "- refspec: ${head_refspec}"
  printf "%s\n" "- branch: ${branch}"

  local tip
  tip="$(git ls-remote "${remote}" "refs/heads/${branch}" | cut -f 1)"
  if [ -z "${tip}" ]; then
    printf "${RED}%s${NC}\n" "Can not deepen: the branch is not found on the remote."
    return 1
  fi
  if git cat-file -e "${tip}^{commit}" 2>/dev/null; then
    # The tip is already here, so only the ref is missing. A fetch with
    # --depth would mark the tip as shallow and cut the history of HEAD below it.
    git update-ref "${tracking_ref}" "${tip}"
  elif [ "$(git rev-parse --is-shallow-repository)" = "true" ]; then
    # The tip is a new commit, so with --depth 1 only that commit becomes
    # shallow and the history of HEAD stays as it is.
    git fetch --no-tags --depth 1 "${remote}" "${branch_refspec}"
  else
    git fetch --no-tags "${remote}" "${branch_refspec}"
  fi

  # Both histories are deepened, since the fork point can be missing on either
  # side.
  local step=10
  local round=0
  while true; do
    if git merge-base HEAD "${tracking_ref}" >/dev/null 2>&1; then
      printf "%s\n" "- found merge base: $(git merge-base HEAD "${tracking_ref}")"
      printf "%s\n" ""
      return 0
    fi
    if [ "$(git rev-parse --is-shallow-repository)" != "true" ]; then
      printf "${YELLOW}%s${NC}\n" "- no common history with HEAD"
      printf "%s\n" ""
      return 0
    fi
    round=$((round + 1))
    if [ "${round}" -gt "${max_rounds}" ]; then
      printf "%s\n" "- fetching the full history"
      git fetch --no-tags --unshallow "${remote}" "${head_refspec}" "${branch_refspec}"
    else
      printf "%s\n" "- deepening by ${step} commits"
      git fetch --no-tags --deepen "${step}" "${remote}" "${head_refspec}" "${branch_refspec}"
      step=$((step * 2))
    fi
  done
}
