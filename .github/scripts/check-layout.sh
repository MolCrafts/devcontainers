#!/usr/bin/env bash
# The features and images fit what release.yml and the devcontainer CLI expect.
# Needs jq, uv and Node.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail=0
error() { echo "error: $*"; fail=1; }

for dir in features/src/*/; do
  name=$(basename "$dir")

  # Every install.sh runs as root inside someone's image. A missing shebang and
  # a missing `set -e` in molrs/install.sh once reported a failed step as success.
  head -1 "${dir}install.sh" | grep -q '^#!' || error "${dir}install.sh: missing shebang"
  [ -x "${dir}install.sh" ] || error "${dir}install.sh: not executable (chmod +x)"

  # The publisher derives the OCI tag from the directory, so a mismatch
  # publishes under a name nothing references.
  id=$(jq -r .id "${dir}devcontainer-feature.json")
  [ "$name" = "$id" ] || error "id '$id' != directory '$name'"

  # Without a scenario the feature tests silently cover nothing.
  [ -f "features/test/$name/scenarios.json" ] || error "features/test/$name/scenarios.json missing"
done

# The schema that devcontainers/action validates with before it publishes.
uvx check-jsonschema \
  --schemafile https://raw.githubusercontent.com/devcontainers/spec/main/schemas/devContainerFeature.schema.json \
  features/src/*/devcontainer-feature.json || fail=1

# release.yml discovers images by this exact path.
for dir in images/*/; do
  [ -f "${dir}.devcontainer/devcontainer.json" ] || error "$dir has no .devcontainer/devcontainer.json"
done

# devcontainer.json is JSONC, which jq cannot read.
npm install --no-save --no-fund --no-audit --silent jsonc-parser
configs=(.devcontainer/devcontainer.json images/*/.devcontainer/devcontainer.json)
node .github/scripts/validate-devcontainer-json.mjs "${configs[@]}" || fail=1
# The same feature with different options installs twice; nothing else reports it.
node .github/scripts/check-feature-graph.mjs "${configs[@]}" || fail=1

exit "$fail"
