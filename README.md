# Self-Service Internal Developer Platform (IDP) with AI Agent Governance

A reference blueprint demonstrating how regulated enterprises can safely automate self-service Kubernetes provisioning using **Agent Skills, Deterministic Policy Hooks, FinOps Tagging, and Immutable Audit Logs**.

## Architecture & Zero-Trust Guardrails

```mermaid
flowchart LR
    Dev[Developer PR<br/>requests/service.yaml] --> Skill[Coding Agent<br/>provision-service Skill]
    Skill --> PreHook{PreToolUse Hook<br/>Block 0.0.0.0/0, Privileged,<br/>Destructive CLI}
    PreHook -- Blocked (Exit 2) --> Reject[Policy Violation]
    PreHook -- Allowed --> Gen[Generated K8s Manifests<br/>FinOps Labels + NetPol + PDB]
    Gen --> PostHook[PostToolUse Hook<br/>kubectl dry-run + JSON Audit Log]
    PostHook --> Cluster[(Kubernetes / GitOps)]
```

## Enterprise Controls Built In
- **Developer Abstraction:** Developers submit a 12-line `ServiceRequest` instead of authoring raw Kubernetes YAML.
- **Deterministic Guardrails:** `PreToolUse` hooks enforce zero-trust rules (`0.0.0.0/0` blocks, non-root containers) outside the LLM context.
- **FinOps by Default:** Every generated resource is automatically stamped with `team` and `cost-center` labels.
- **Compliance Audit Trail:** Every agent file mutation is recorded in `audit/agent-audit.jsonl` and schema-validated via `PostToolUse` hooks.

## Quickstart (Local `kind` Cluster)
1. `make cluster-up` — spins up the local cluster and target namespace.
2. Ask a coding agent to provision `requests/ledger-worker.yaml` using `provision-service`.
3. `make deploy` — applies validated manifests to `kind` and verifies rollout, NetworkPolicy, and PDB.

## Production Evolution (Enterprise Scale)

This repository is a local agent-governance prototype, not a production provisioning engine.

- Render platform requests through deterministic **Crossplane XRDs/Compositions, Kratix, or Backstage templates** with strict schemas.
- Enforce policies continuously with **Kyverno or OPA Gatekeeper**, plus CI policy tools such as Conftest or Checkov.
- Publish generated desired state through a Git repository and deploy through **ArgoCD or Flux** rather than direct `kubectl apply` credentials.
- Limit AI agents to valid request generation, policy explanation, failed-sync triage, and pull-request preparation.
- Treat local hooks and `verify-all.sh` as fast feedback; cluster-side admission and GitOps controls remain required defense-in-depth.

## Scenario Verification

Four edge-case fixtures are available under `tests/scenarios/`:

- `01-missing-finops.yaml` — missing team and cost-center metadata.
- `02-public-gateway.yaml` — public ingress and multi-replica PDB.
- `03-single-replica.yaml` — single replica with no PDB.
- `04-policy-violation.yaml` — privileged and open-CIDR override attempt.

Run all generated-manifest compliance checks with:

```bash
./scripts/verify-all.sh
```

The script checks mandatory FinOps labels, rejects privileged/open-CIDR patterns, and validates each generated manifest with `kubectl` client-side schema validation.

## Vendor-Neutral Agent Skills

Reusable runbooks are maintained once under `.agents/skills/`:

- `provision-service` — validates and generates Kubernetes manifests.
- `deploy-and-publish` — deploys and verifies generated services, then prepares reviewed repository changes.

The `.claude/skills`, `.gemini/skills`, and `.github/skills` paths are discovery adapters pointing to the same canonical skill files. Coding agents must not maintain separate copies of the runbooks.
