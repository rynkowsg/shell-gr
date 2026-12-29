#!/usr/bin/env bash
# Copyright (c) 2024-2026 Greg Rynkowski. All rights reserved.
# License: MIT License

# Function to mask the input with asterisks
mask() {
  local input="$1"
  local masked="${input//?/*}"
  echo "${masked}"
}

# Says whether a secret is set, without revealing its content or its length.
# Prints "<set>" for a non-empty value and nothing for an empty one.
mask_presence() {
  local input="${1}"
  if [ -n "${input}" ]; then
    echo "<set>"
  else
    echo ""
  fi
}
