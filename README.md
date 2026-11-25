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