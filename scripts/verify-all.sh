#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd -- "$SCRIPT_DIR/.." && pwd)
cd "$REPO_ROOT"

bash -n scripts/verify-all.sh

for section in \
  '## Architecture & Zero-Trust Guardrails' \
  '## Enterprise Controls Built In' \
  '## Quickstart (Local `kind` Cluster)' \
  '## Production Evolution (Enterprise Scale)' \
  '## Scenario Verification' \
  '## Vendor-Neutral Agent Skills'; do
  grep -Fq "$section" README.md
 done

echo "=== Running Repository Compliance & Schema Verification ==="

for link in .claude/skills .gemini/skills .github/skills; do
  test -L "$link"
  test "$(readlink "$link")" = "../../.agents/skills"
done

test -f .agents/skills/provision-service/SKILL.md
test -f .agents/skills/deploy-and-publish/SKILL.md

if grep -Eir '(0\.0\.0\.0/0|privileged:\s*true)' generated --include='*.yaml'; then
  echo "FAIL: Open-CIDR or privileged configuration detected"
  exit 1
fi

shopt -s nullglob
manifest_dirs=(generated/*/)
if (( ${#manifest_dirs[@]} == 0)); then
  echo "FAIL: No generated service manifests found"
  exit 1
fi

for dir in "${manifest_dirs[@]}"; do
  [ -d "$dir" ] || continue
  svc=$(basename "$dir")
  echo "Checking service: $svc"

  grep -q "platform.enterprise.io/team:" "$dir/deployment.yaml"
  grep -q "platform.enterprise.io/cost-center:" "$dir/deployment.yaml"
  grep -q "platform.enterprise.io/tier:" "$dir/deployment.yaml"

  kubectl apply --dry-run=client -f "$dir" >/dev/null

  if [[ -f "$dir/pdb.yaml" ]] && ! grep -q 'minAvailable: 1' "$dir/pdb.yaml"; then
    echo "FAIL: $svc PDB must use minAvailable: 1"
    exit 1
  fi

  echo "PASS: $svc passed repository, FinOps, Security, and Schema gates."
done
