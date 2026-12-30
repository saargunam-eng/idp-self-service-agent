# Self-Service Internal Developer Platform (IDP) with AI Agent Governance

A reference blueprint demonstrating how regulated enterprises can safely automate self-service Kubernetes provisioning using **Claude Code Skills, Deterministic Policy Hooks, FinOps Tagging, and Immutable Audit Logs**.

## Architecture & Zero-Trust Guardrails

```mermaid
flowchart LR
    Dev[Developer PR<br/>requests/service.yaml] --> Skill[Claude Code<br/>provision-service Skill]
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
1. `make cluster-up` — Spins up a local `kind` cluster and target namespace.
2. Run `claude` and prompt: `"Provision requests/ledger-worker.yaml using the provision-service skill"`.
3. `make deploy` — Applies validated manifests to `kind` and verifies pod rollout, NetworkPolicy, and PDB.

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
