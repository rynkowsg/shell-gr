#!/usr/bin/env bash
# Copyright (c) 2024-2026 Greg Rynkowski. All rights reserved.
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
source "${_SHELL_GR_DIR}/lib/color.bash"      # GREEN, NC, RED, YELLOW
source "${_SHELL_GR_DIR}/lib/git.bash"        # is_git_repository_root_dir
source "${_SHELL_GR_DIR}/lib/git_deepen.bash" # git_deepen_to_branch, git_deepen_to_tag
source "${_SHELL_GR_DIR}/lib/github.bash"     # github_authorized_repo_url

# $1 - dest
git_checkout_advanced() {
  local -r input_DEBUG="${GR_GITCO__DEBUG:-}"
  local -r input_DEBUG_GIT="${GR_GITCO__DEBUG_GIT:-}"
  local -r input_DEPTH="${GR_GITCO__DEPTH:-}"
  local -r input_DEPTH_FOR_SUBMODULES="${GR_GITCO__DEPTH_FOR_SUBMODULES:-}"
  local -r input_DEPTH_UNTIL_BRANCH="${GR_GITCO__DEPTH_UNTIL_BRANCH:-}"
  local -r input_DEPTH_UNTIL_TAG="${GR_GITCO__DEPTH_UNTIL_TAG:-}"
  local -r input_DEST_DIR="${GR_GITCO__DEST_DIR:-}"
  local -r input_ENABLED_LFS="${GR_GITCO__ENABLED_LFS:-}"
  local -r input_ENABLED_SUBMODULES="${GR_GITCO__ENABLED_SUBMODULES:-}"
  local -r input_GITHUB_TOKEN="${GR_GITCO__GITHUB_TOKEN:-}"
  local -r input_REMOTE_NAME="${GR_GITCO__REMOTE_NAME:-}"
  local -r input_REPO_BRANCH="${GR_GITCO__REPO_BRANCH:-}"
  local -r input_REPO_SHA1="${GR_GITCO__REPO_SHA1:-}"
  local -r input_REPO_TAG="${GR_GITCO__REPO_TAG:-}"
  local -r input_REPO_URL="${GR_GITCO__REPO_URL:-}"

  local -r debug="${input_DEBUG}"
  local -r debug_git="${input_DEBUG_GIT}"
  local -r depth="${input_DEPTH}"
  local -r depth_for_submodules="${input_DEPTH_FOR_SUBMODULES}"
  local -r depth_until_branch="${input_DEPTH_UNTIL_BRANCH}"
  local -r depth_until_tag="${input_DEPTH_UNTIL_TAG}"
  local -r dest="${input_DEST_DIR}"
  local -r enabled_lfs="${input_ENABLED_LFS}"
  local -r enabled_submodules="${input_ENABLED_SUBMODULES}"
  local -r github_token="${input_GITHUB_TOKEN}"
  local -r remote_name="${input_REMOTE_NAME:-"origin"}"
  local -r repo_branch="${input_REPO_BRANCH}"
  local -r repo_sha1="${input_REPO_SHA1}"
  local -r repo_tag="${input_REPO_TAG}"
  local repo_url
  repo_url="$(github_authorized_repo_url "${input_REPO_URL}" "${github_token}")"
  if [[ "${repo_url}" != "${input_REPO_URL}" ]]; then
    printf "${GREEN}%s${NC}\n" "Detected GitHub token. Fetching with the token in the repo URL."
  fi
  readonly repo_url

  # To facilitate cloning shallow repo for branch, tag or particular sha,
  # we don't use `git clone`, but combination of `git init` & `git fetch`.
  printf "${GREEN}%s${NC}\n" "Establishing git repo..."
  # The URL is printed as given, so a GitHub token added to it stays out of the log.
  printf "%s\n" "- repo_url: ${input_REPO_URL}"
  printf "%s\n" "- remote_name: ${remote_name}"
  printf "%s\n" "- dst: ${dest}"
  printf "%s\n" ""

  # --- check dest directory
  mkdir -p "${dest}"
  if [ "$(ls -A "${dest}")" ]; then
    printf "${YELLOW}%s${NC}\n" "Directory \"${dest}\" is not empty."
    ls -Al "${dest}"
    printf "%s\n" ""
  fi
  # --- init repo
  cd "${dest}" || error_exit "Can't enter destination directory: '${dest}'"
  # Skip smudge to download binary files later in a faster batch
  [ "${enabled_lfs}" = 1 ] && git lfs install --skip-smudge
  # --skip-smudge

  if is_git_repository_root_dir; then
    git remote set-url "${remote_name}" "${repo_url}"
  else
    git init
    git remote add "${remote_name}" "${repo_url}"
  fi
  [ "${enabled_lfs}" = 1 ] && git lfs install --local --skip-smudge
  if [ "${debug_git}" = 1 ]; then
    if [ "${enabled_lfs}" = 1 ]; then
      printf "${YELLOW}%s${NC}\n" "[LOGS] git lfs env"
      git lfs env
    fi
    printf "${YELLOW}%s${NC}\n" "[LOGS] git config -l"
    [ -f /etc/gitconfig ] && git config --list --system | sort
    git config --list --global | sort
    git config --list --worktree | sort
    git config --list --local | sort
  fi
  printf "%s\n" ""

  fetch_params=()
  [ "${depth}" -ne -1 ] && fetch_params+=("--depth" "${depth}")
  fetch_params_serialized="$(
    IFS=,
    echo "${fetch_params[*]}"
  )"
  # create fetch_repo_script
  local fetch_repo_script
  fetch_repo_script="$(create_fetch_repo_script)"
  # start checkout
  if [ -n "${repo_tag}" ]; then
    printf "${GREEN}%s${NC}\n" "Fetching & checking out tag..."
    git fetch "${fetch_params[@]}" "${remote_name}" "refs/tags/${repo_tag}:refs/tags/${repo_tag}"
    git -c advice.detachedHead=false checkout --force "${repo_tag}"
    git reset --hard "${repo_sha1}"
  elif [ -n "${repo_branch}" ] && [ -n "${repo_sha1}" ]; then
    printf "${GREEN}%s${NC}\n" "Fetching & checking out branch..."
    DEBUG="${debug}" \
      TMP__FETCH_PARAMS_SERIALIZED="${fetch_params_serialized}" \
      TMP__REMOTE="${remote_name}" \
      TMP__REFSPEC="refs/heads/${repo_branch}:refs/remotes/${remote_name}/${repo_branch}" \
      TMP__BRANCH="${repo_branch}" \
      TMP__SHA1="${repo_sha1}" \
      bash "${fetch_repo_script}"
    # Submodules with relative URLs and Git LFS find the remote through the
    # upstream of the current branch, and fall back to "origin" without one.
    git branch --set-upstream-to="${remote_name}/${repo_branch}" "${repo_branch}"
  else
    printf "${RED}%s${NC}\n" "Missing coordinates to clone the repository."
    printf "${RED}%s${NC}\n" "Need to specify REPO_TAG to fetch by tag or REPO_BRANCH and REPO_SHA1 to fetch by branch."
    exit 1
  fi
  local deepen_refspec="refs/heads/${repo_branch}:refs/remotes/${remote_name}/${repo_branch}"
  [ -n "${repo_tag}" ] && deepen_refspec="refs/tags/${repo_tag}:refs/tags/${repo_tag}"
  if [ -n "${depth_until_tag}" ]; then
    GR_GITDEEPEN__REMOTE="${remote_name}" \
      GR_GITDEEPEN__REFSPEC="${deepen_refspec}" \
      GR_GITDEEPEN__TAG_REGEX="${depth_until_tag}" \
      git_deepen_to_tag || exit 1
  fi
  if [ -n "${depth_until_branch}" ]; then
    GR_GITDEEPEN__REMOTE="${remote_name}" \
      GR_GITDEEPEN__REFSPEC="${deepen_refspec}" \
      GR_GITDEEPEN__BRANCH="${depth_until_branch}" \
      git_deepen_to_branch || exit 1
  fi
  submodule_update_params=("--init" "--recursive")
  [ "${depth_for_submodules}" -ne -1 ] && submodule_update_params+=("--depth" "${depth_for_submodules}")
  [ "${enabled_submodules}" = 1 ] && git submodule update "${submodule_update_params[@]}"
  if [ "${enabled_lfs}" = 1 ]; then
    git lfs pull "${remote_name}"
    if [ "${enabled_submodules}" = 1 ]; then
      local fetch_lfs_in_submodule
      fetch_lfs_in_submodule="$(mktemp -t "checkout-fetch_lfs_in_submodule-$(date +%Y%m%d_%H%M%S)-XXXXX")"
      # todo: add cleanup
      cat <<-EOF >"${fetch_lfs_in_submodule}"
if [ -f .gitattributes ] && grep -q "filter=lfs" .gitattributes; then
  git lfs install --local --skip-smudge
  git lfs pull
else
  echo "Skipping submodule without LFS or .gitattributes"
fi
EOF
      git submodule foreach --recursive "bash \"${fetch_lfs_in_submodule}\""
    fi
  fi
  printf "%s\n" ""

  printf "${GREEN}%s${NC}\n" "Summary"
  git --no-pager log --no-color -n 1 --format="HEAD is now at %h %s"
  printf "%s\n" ""
}

create_fetch_repo_script() {
  local fetch_repo_script
  fetch_repo_script="$(mktemp -t "checkout-fetch_repo-$(date +%Y%m%d_%H%M%S)-XXXXX")"
  # todo: add cleanup
  cat <<-'EOF' >"${fetch_repo_script}"
DEBUG=${DEBUG:-0}
[ "${DEBUG}" = 1 ] && set -x

GREEN=$(printf '\033[32m')
RED=$(printf '\033[31m')
YELLOW=$(printf '\033[33m')
NC=$(printf '\033[0m')

fetch_repo() {
  local -r fetch_params_serialized="${TMP__FETCH_PARAMS_SERIALIZED}"
  local -r remote="${TMP__REMOTE}"
  local -r refspec="${TMP__REFSPEC}"
  local -r branch="${TMP__BRANCH}"
  local -r sha1="${TMP__SHA1}"

  IFS=',' read -r -a fetch_params <<< "${fetch_params_serialized}"

  # Find depth in fetch_params
  local depth_specified=0
  local depth=
  for ((i = 0; i < ${#fetch_params[@]}; i++)); do
    if [[ ${fetch_params[i]} == "--depth" ]]; then
      depth_specified=1
      depth=${fetch_params[i+1]}
    fi
  done

  # fetch
  git fetch "${fetch_params[@]}" "${remote}" "${refspec}"

  local checkout_error checkout_status
  # Try to checkout
  checkout_error=$(git checkout --force -B "${branch}" "${sha1}" 2>&1)
  checkout_status=$?

  if [ ${checkout_status} -eq 0 ]; then
    message=$([ ${depth_specified} == 0 ] && echo "Full checkout succeeded." || echo "Shallow checkout succeeded.")
    printf "${GREEN}%s${NC}\n" "${message}"
  else
    printf "${RED}%s${NC}\n" "Checkout failed with status: ${checkout_status}"
    if [[ $checkout_error == *"is not a commit and a branch"* ]]; then
      printf "${RED}%s${NC}\n" "Commit not found, deepening..."
      local commit_found=false
      # Deepen the clone until the commit is found or a limit is reached
      for i in {1..10}; do
        printf "${YELLOW}%s${NC}\n" "Deepening attempt ${i}: by 10 commits"
        git fetch --deepen 10 "${remote}"
        # Try to checkout again
        checkout_error=$(git checkout --force -B "${branch}" "${sha1}" 2>&1)
        checkout_status=$?
        if [ $checkout_status -eq 0 ]; then
          printf "${GREEN}%s${NC}\n" "Checkout succeeded after deepening."
          commit_found=true
          break
        elif [[ $checkout_error == *"is not a commit and a branch"* ]]; then
          # same error, commit still not found
          :
        else
          # If the error is not about the commit being missing, break the loop
          printf "${RED}%s${NC}\n" "Checkout failed with an unexpected error: $checkout_error"
          break
        fi
      done

      if [[ $commit_found != true ]]; then
        printf "${RED}%s${NC}\n" "Failed to find commit after deepening. Fetching the full history..."
        git fetch --unshallow "${remote}"
        checkout_error=$(git checkout --force -B "${branch}" "${sha1}")
        checkout_status=$?
        if [ $checkout_status -eq 0 ]; then
          printf "${GREEN}%s${NC}\n" "Checkout succeeded after full fetch."
        else
          printf "${RED}%s${NC}\n" "Full checkout failed."
          exit ${checkout_status}
        fi
      fi

    else
      echo "Checkout failed with an unexpected error: $checkout_error"
      exit 1
    fi
  fi
}

fetch_repo
EOF
  echo "${fetch_repo_script}"
}
