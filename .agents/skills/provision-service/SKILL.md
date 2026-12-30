---
name: provision-service
description: Translates a ServiceRequest YAML manifest into compliant, FinOps-tagged, zero-trust Kubernetes manifests.
---

# Golden-Path Service Provisioning Runbook

When asked to provision a `ServiceRequest` from `requests/<service>.yaml`:

1. **Validate Request Metadata:** Ensure `metadata.team` and `metadata.costCenter` exist. If missing, stop and ask the user. Also ensure `spec.port` is set and is `1024` or higher (containers run as non-root); if not, stop and ask the user.
2. **Generate Manifests in `generated/<service>/`:** Create separate files named `deployment.yaml`, `service.yaml`, `networkpolicy.yaml`, and, only when `spec.replicas >= 2`, `pdb.yaml`.
3. **Mandatory FinOps and Governance Labels:** Apply `app.kubernetes.io/name`, `platform.enterprise.io/team`, `platform.enterprise.io/cost-center`, and `platform.enterprise.io/tier` to every resource and to the Deployment pod template.
4. **Security and Reliability Standards:**
   - Pod `securityContext`: `runAsNonRoot: true`, `runAsUser: 101`, `seccompProfile.type: RuntimeDefault`.
   - Container `securityContext`: `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`, and `capabilities.drop: ["ALL"]`.
   - Define CPU and memory requests and limits.
   - Set `containerPort` to `spec.port` and configure HTTP liveness and readiness probes on that port.
   - Mount an `emptyDir` at each path the image must write to. For `nginxinc/nginx-unprivileged`, mount `/tmp`.
   - Service: `ClusterIP` port `80` targeting `spec.port`.
   - NetworkPolicy: default-deny ingress. Allow only `ingress-nginx` namespace traffic when `publicIngress: true`; otherwise allow only pods in the same namespace. Restrict traffic to `spec.port`.
   - PodDisruptionBudget: create only when `spec.replicas >= 2`, with `minAvailable: 1`.
5. **Confirm Schema:** Every generated file must pass `kubectl --context kind-idp-agent apply --dry-run=server -f <file>`. Server-side dry-run creates nothing. If the cluster is unavailable, report that validation was not run; do not silently fall back to client-side dry-run.
