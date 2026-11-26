#!/usr/bin/env bash
set -euo pipefail
sudo apt-get update
sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev libglu1-mesa
