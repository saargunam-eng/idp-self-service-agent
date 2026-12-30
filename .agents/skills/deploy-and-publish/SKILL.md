---
name: deploy-and-publish
description: Deploys generated Kubernetes manifests, verifies rollout health, updates documentation, and publishes reviewed repository changes.
---

# Cluster Rollout and Publish Runbook

When asked to deploy and publish a provisioned service `<service>` (default: `ledger-worker`) in namespace `<namespace>` (default: `payments-core`):

1. **Ensure the target namespace exists:**
   ```sh
   kubectl create namespace <namespace> --dry-run=client -o yaml | kubectl apply -f -
   ```
2. **Apply and verify the live rollout:**
   - Apply `generated/<service>/` into `<namespace>`.
   - Run `kubectl rollout status deployment/<service> -n <namespace> --timeout=60s`.
   - Run `kubectl get all,networkpolicy,pdb -n <namespace>`.
   - If a pod is in `CrashLoopBackOff`, `ImagePullBackOff`, or fails readiness checks, inspect it with `kubectl describe` and correct the manifest before proceeding.
3. **Verify documentation:** Ensure `README.md` contains the architecture diagram, governance controls, quickstart instructions, and scenario verification workflow.
4. **Prepare repository changes:**
   - Check `git status`.
   - Ensure no secrets or environment files are staged.
   - Run `scripts/verify-all.sh`.
   - Use a conventional commit such as `feat: provision and verify <service>`.
5. **Publish only with explicit intent:**
   - Push only after the user confirms the destination remote and branch.
   - Never push credentials or assume a production cluster is a deployment target.
