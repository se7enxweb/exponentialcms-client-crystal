#!/usr/bin/env bash
# Generates src/exponentialcms_client/models.cr and operations.cr from schema/exponential-core.openapi.json
# (scripts/generate.py) and formats them with crystal tool format.
# Never edit the generated files: change the generator and run this again.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/generate.py
crystal tool format src/exponentialcms_client/models.cr src/exponentialcms_client/operations.cr
