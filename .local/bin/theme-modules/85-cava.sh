#!/usr/bin/env bash
set -euo pipefail
pkill -USR1 -x cava 2>/dev/null || true
