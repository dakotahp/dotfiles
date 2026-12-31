#!/bin/bash

set -euo pipefail

git -C "$CHEZMOI_WORKING_TREE" config hooks.prePush script/pre-push
