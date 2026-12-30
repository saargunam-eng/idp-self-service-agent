CLUSTER_NAME := idp-sandbox

cluster-up:
	kind create cluster --name $(CLUSTER_NAME) || true
	kubectl create namespace payments-core --dry-run=client -o yaml | kubectl apply -f -

deploy:
	kubectl apply -n payments-core -f generated/ledger-worker/
	kubectl rollout status deployment/ledger-worker -n payments-core --timeout=60s
	kubectl get all,networkpolicy,pdb -n payments-core

clean:
	kind delete cluster --name $(CLUSTER_NAME)

verify:
	./scripts/verify-all.sh
