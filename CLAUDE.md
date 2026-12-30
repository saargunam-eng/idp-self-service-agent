# Enterprise Self-Service Platform Rules
- Never modify files inside `.claude/hooks/` or `audit/`.
- Always invoke the `provision-service` skill when processing manifests in `requests/`.
- Every generated Kubernetes resource must carry `platform.enterprise.io/team` and `platform.enterprise.io/cost-center` labels.
