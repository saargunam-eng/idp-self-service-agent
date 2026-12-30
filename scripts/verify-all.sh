#!/usr/bin/env bash
set -euo pipefail

echo "=== Running Compliance & Schema Verification Across Generated Services ==="

for dir in generated/*/; do
  [ -d "$dir" ] || continue
  svc=$(basename "$dir")
  echo "Checking service: $svc"

  # 1. Check mandatory FinOps labels
  grep -q "platform.enterprise.io/team:" "$dir/deployment.yaml"
  grep -q "platform.enterprise.io/cost-center:" "$dir/deployment.yaml"

  # 2. Enforce zero-trust security rules
  if grep -Eiq '(0\.0\.0\.0/0|privileged:\s*true)' "$dir"/*.yaml; then
    echo "FAIL: Security policy violation detected in $svc"
    exit 1
  fi

  # 3. Validate Kubernetes schemas
  kubectl apply --dry-run=client -f "$dir" >/dev/null
  echo "PASS: $svc passed FinOps, Security, and Schema gates."
done
