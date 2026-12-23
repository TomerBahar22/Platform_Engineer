# Self-Service Dev Environments on EKS

A small internal developer platform. A developer fills in a web form with an image, a network mode, an optional database, secrets and a time limit, and gets an isolated environment on Kubernetes. It is deleted automatically when the time is up.

## Architecture

```mermaid
flowchart LR
    dev[Developer] --> ui["Web UI (Flask)"]
    ui -- "values.yaml" --> git[(GitHub repo)]
    ui -- secrets --> vault[(Vault)]
    git --> argo["Argo CD<br/>ApplicationSet"]
    argo -- Helm chart --> env
    subgraph env["one namespace per environment"]
        app[App]
        db[("PostgreSQL<br/>(optional)")]
        app --> db
    end
    vault -- Vault Secrets Operator --> app
    reaper["Reaper CronJob"] -- "deletes expired envs" --> git
    reaper --> vault
```

## Stack and design decisions

Terraform, EKS, Argo CD, Helm, Vault, Vault Secrets Operator, CloudNativePG, AWS Load Balancer Controller, ExternalDNS, Python (Flask).

| Decision | Why |
|---|---|
| The UI writes to Git and never calls Kubernetes | Git stays the source of truth, and the UI needs no cluster permissions |
| ApplicationSet with a Git file generator | Adding a values file creates an environment, and deleting it removes the environment |
| One namespace per environment | Each gets its own ResourceQuota, LimitRange and NetworkPolicies |
| Default-deny network with three modes | `none`, `internal` (only the platform can reach the app) or `ingress` (public through a shared ALB) |
| Secrets go to Vault, not Git | The operator syncs them into the namespace, and the UI logs in with a short-lived ServiceAccount token |
| TTL enforced by a CronJob | It reads `expiresAt` from Git and is safe to run repeatedly |
| Spot nodes, one NAT gateway and one shared ALB | Lower cost |

## Layout

```
terraform/       VPC, EKS, Pod Identity, ALB controller, Argo CD
gitops/          Argo CD applications, the platform and webui charts, one folder per environment
webui/           Flask UI and the TTL reaper (same image)
```

## Run

You need an AWS account, a Route 53 zone, Terraform, `kubectl` and a fork of this repo. Replace the repo URLs, the image and the domain in `gitops/` with your own.

```bash
# 1. Infrastructure
cd terraform/main
terraform init
terraform apply -var domain_name=<domain> -var admin_principal_arn=<your IAM ARN>
$(terraform output -raw kubeconfig_command)
cd ../..

# 2. A fine-grained GitHub token with Contents: read and write on this repo
kubectl create namespace platform
kubectl create secret generic webui-github -n platform --from-literal=token='<token>'

# 3. Build and push the UI image
docker build -t <registry>/platform-webui:0.1.0 webui
docker push <registry>/platform-webui:0.1.0

# 4. Everything else
kubectl apply -f gitops/root_app.yaml
```

Vault then needs its Kubernetes auth method enabled and two roles:

- `webui`: write access to `secret/data/envs/*` and delete access to `secret/metadata/envs/*`
- `env`: each environment may read only its own `secret/data/envs/<name>`

This setup is done by hand, and its script is not in the repo.

Open the UI at http://localhost:8080:

```bash
kubectl port-forward -n platform svc/webui 8080:80
```

## Tear down

Delete all environments in the UI and wait for Argo CD to remove them, so that the shared ALB and the database volumes are deleted too. Then run `terraform destroy` in `terraform/main` with the same variables.

## Status

**Built:** the infrastructure, the web UI, environment creation and deletion, the TTL reaper, the three network modes, PostgreSQL databases and secrets from Vault.

**Known limits:**

- PostgreSQL environments need a `gp3` StorageClass, which you have to create yourself.
- Terraform state is stored locally.
- Vault runs in **dev mode** (in memory, fixed root token), so it is for demos only.
- The UI has no login and little input validation, so it is reached only by port-forward.

**Planned:** the StorageClass and the Vault setup in code, production-mode Vault, a login for the UI, and MySQL and Redis as database options.
