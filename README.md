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

### unknown - connecting the UI to the cluster  
jenkins , operator and crd , git and argoCD

## order to build 
> terraform: VPC + EKS + Pod identity -->  the CRD/Jenkins/argoCD --> UI --> vault and all the other extras