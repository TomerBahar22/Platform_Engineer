# Platform_Engineer

## components 

### terraform
1. vpc module: public and private subnets, a NAT gateway (use only one, to save money)
2. eks module: managed node group, plus the eks-pod-identity-agent addon
3. Pod Identity associations: the operator gets ECR read access, Jenkins gets ECR push and EKS access
4. Jenkins: either an EC2 instance from Terraform or Helm inside the cluster. In-cluster with the Kubernetes agents plugin is easier to manage
5. ECR repositories for user images 

### inside the cluster
1. platform: UI, operator
2. vault: Vault (Helm, dev mode is fine for the project)
3. jenkins: if it runs in-cluster
4. dev-envs (or one namespace per environment): what users create. One namespace per environment gives you isolation, and NetworkPolicy and ResourceQuota are easier

### a python webserver ui a
1. DB: a StatefulSet with a PVC per environment. For a nicer option, use the CloudNativePG operator and have your operator create a Cluster CR
2. Network: none (NetworkPolicy deny-all), internal (ClusterIP only), ingress (Ingress / ALB with a generated hostname)
3. TTL: handled by the operator timer
4. Env vars via Vault: the operator adds Vault Agent Injector annotations, or creates a VaultStaticSecret (Vault Secrets Operator) / ExternalSecret (External Secrets Operator). ESO is the most common choice in industry 

### Unknown - connecting the UI to the cluster  
jenkins , operator and crd , git and argoCD

## order to build 
> terraform: VPC + EKS + Pod identity -->  the CRD/Jenkins/argoCD --> UI --> vault and all the other extras

## what questions 
> what kind of DB i provide how does the DB tables looks 
> ENV var what kind of var i will provide to inject why use vault 
> connection to the UI to the cluster how does operator/crd works , how does git argoCD works.

# Answers : 
> DB i will give an empty database that and the app will create the table 
the DB are : postgreSQL , MySQL , Redis
> the developer enter is secrets like API_KEY , JWT_secret also the platform generate secrets 
> i will create an helm chart of the platform and the UI will give me the values to use . the TTL solution i do with using a cron that delete from git 

# premissions
## connect ArgoCD to repo 
in github create a fine graind token with context read only    
in argocd Settings -> repositories -> connect repo -> enter name , url , username , password(token)

## vault 
I have a Vault pod (the store) and a VSO operator (the worker). Each env gets a ServiceAccount (its identity), a VaultAuth (how the operator logs in to Vault as that SA), and a VaultStaticSecret (which Vault path the operator syncs into which Kubernetes Secret). The app pod just reads that Kubernetes Secret as env vars.

## env permissions
**vault**: only read on its own path `secret/data/envs/<own-name>`. No access to other envs, no write/list/delete.
The VSO operator logs in as the env's `vault-secrets` ServiceAccount (1h token) and syncs the secret
into a K8s Secret; the app pod itself never talks to Vault.

**network**: in every mode, pods inside the env (app <-> DB) can talk to each other and use DNS. Envs can never reach each other.
1. `none` - nothing in or out of the env
2. `internal` - reachable only from the platform UI (`platform` namespace, on the app port) + can go out to the internet
3. `ingress` - same as `internal` + reachable from the internet through the shared ALB (`<name>.tomerbahar.click`)

# setup: web UI + TTL reaper
The UI (`webui/`) writes env files to GitHub and secrets to Vault; it never talks to Kubernetes.
The TTL reaper is a CronJob in the same chart (`gitops/charts/webui`) that deletes expired envs.
Do the steps in order, so the pods don't start before their credentials exist.

## 1. Vault: give the UI write access
Add to the Vault setup script and run it:
```bash
kubectl exec -n vault vault-0 -- sh -c '
export VAULT_TOKEN=root
vault policy write webui - <<EOF
path "secret/data/envs/*"     { capabilities = ["create", "update"] }
path "secret/metadata/envs/*" { capabilities = ["delete"] }
EOF
vault write auth/kubernetes/role/webui \
  bound_service_account_names=webui bound_service_account_namespaces=platform \
  audience=vault policies=webui ttl=15m
'
```

## 2. GitHub: the UI's write token
In GitHub create a fine-grained token for this repo with **Contents: Read and write**
(a separate token from Argo CD's read-only one). Never commit it.
```bash
kubectl create namespace platform
kubectl create secret generic webui-github -n platform --from-literal=token='<github_pat_...>'
```

## 3. Build and push the image to GHCR
Log in with a classic token that has `write:packages`:
```bash
cd webui
echo '<ghp_...>' | docker login ghcr.io -u TomerBahar22 --password-stdin
docker build -t ghcr.io/tomerbahar22/platform-webui:0.1.0 .
docker push ghcr.io/tomerbahar22/platform-webui:0.1.0
```
Then in GitHub: profile -> Packages -> `platform-webui` -> Package settings -> visibility **Public**,
so the nodes can pull it without credentials.

## 4. Push and open the UI
```bash
git add webui gitops && git commit -m "webui + ttl reaper" && git push origin main
kubectl get pods -n platform
kubectl port-forward -n platform svc/webui 8080:80     # open http://localhost:8080
```

## troubleshooting
- `kubectl logs -n platform deploy/webui`
- Vault `403` -> check step 1 (`vault read auth/kubernetes/role/webui`)
- GitHub `401` / `404` -> check the token and its repo access in step 2
- reaper runs: `kubectl get jobs -n platform`, logs: `kubectl logs -n platform job/<job-name>`
