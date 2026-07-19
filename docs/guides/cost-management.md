# AWS Cost Management Guide

**Project:** End-to-End DevOps Pipeline on AWS EKS  
**Region:** `ap-south-1` (Mumbai)  
**Jenkins Instance:** `t3.small`  
**EKS Worker Nodes:** `t3.medium × 2`  
**Credit Budget:** $150

---

## Overview

This guide covers how to manage AWS costs across all 6 sprints by tearing down expensive resources between sprints and rebuilding them at the start of the next one.

**The single biggest saving:** destroy the EKS cluster at the end of each sprint. The control plane alone costs ~$0.10/hr (~$34 per idle 2-week period), and worker nodes add another ~$28 on top. Running the full stack 24/7 for 12 weeks would cost ~$510. With disciplined teardown/rebuild, the total project cost drops to **~$80–100**, well within your $150 credits.

---

## Pricing Reference (ap-south-1)

| Resource | Rate |
|----------|------|
| Jenkins EC2 t3.small | $0.023/hr |
| EKS Control Plane | $0.100/hr |
| EKS Node t3.medium | $0.0416/hr each |
| EKS Node t4g.medium (Graviton) | $0.0336/hr each |
| NAT Gateway | $0.045/hr + $0.045/GB egress |
| ALB | $0.008/hr + LCU charges |
| EBS gp3 | $0.0952/GB/month |
| ECR | $0.10/GB/month |
| S3 | $0.023/GB/month |
| DynamoDB | ~$0 (on-demand, minimal use) |

---

## First-Day Setup (Do This Before Sprint 1)

- [ ] Enable **AWS Cost Explorer** — takes 24 hrs to activate; do it on Day 1
- [ ] Create **AWS Budget alerts** at $50, $100, and $130 in the Budgets console
- [ ] Note your Jenkins EC2 instance ID after provisioning — you'll need it every sprint
- [ ] Assign an **Elastic IP** to the Jenkins instance so the public IP doesn't change on restart

```bash
# Allocate and associate an Elastic IP (run once after Jenkins EC2 is created)
aws ec2 allocate-address --domain vpc --region ap-south-1
aws ec2 associate-address --instance-id <jenkins-instance-id> --allocation-id <eip-alloc-id> --region ap-south-1
```

---

## Sprint-by-Sprint Cost Schedule

---

### Sprint 1 — Jenkins EC2 Only

**Active resources:** Jenkins EC2 (`t3.small`) + EBS 20GB

**Estimated cost (2 weeks, 24/7):** ~$9–10  
**Estimated cost (8 hrs/day workdays only):** ~$4

#### At Sprint End — Stop Jenkins
```bash
# Stop the instance (preserves EBS data, stops compute billing)
aws ec2 stop-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1
```

> EBS storage continues to bill at ~$0.95/2wks while stopped — that's fine, it's minimal and keeps your Jenkins config safe.

#### Before Sprint 2 — Start Jenkins
```bash
aws ec2 start-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1
```

Wait ~60 seconds, then verify Jenkins UI is accessible at its Elastic IP.

---

### Sprint 2 — Full Infrastructure Comes Online

**Active resources:** Jenkins EC2 + EKS (control plane + 2 nodes) + NAT Gateway + VPC + S3 + DynamoDB

**Estimated cost (2 weeks, 24/7):** ~$88–95  
**Estimated cost (8 hrs/day workdays only):** ~$40–45

> This is the biggest cost jump in the project. EKS + NAT Gateway together account for ~$80/month.

#### At Sprint End — Destroy EKS and NAT Gateway
Run these **after** the sprint review demo and after saving screenshots/logs.

```bash
# 1. Destroy EKS cluster and node groups (saves ~$67 per idle 2-week period)
terraform destroy -target=module.eks -auto-approve

# 2. Destroy NAT Gateway and VPC (saves ~$32 per idle 2-week period)
#    Skip this if your VPC module is complex to rebuild — NAT GW alone can be targeted
terraform destroy -target=module.vpc -auto-approve

# 3. Stop Jenkins EC2
aws ec2 stop-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1
```

> **Keep:** S3 bucket and DynamoDB table. Destroying them loses Terraform remote state.

#### Before Sprint 3 — Rebuild
```bash
# 1. Start Jenkins EC2
aws ec2 start-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1

# 2. Re-apply full infrastructure via Jenkins pipeline (or manually)
terraform apply -auto-approve
```

Expected rebuild time: **~15–20 minutes** for EKS cluster creation.

---

### Sprint 3 — Configuration Management (No New Resources)

**Active resources:** Same as Sprint 2 (Ansible runs on existing Jenkins EC2, no new infra)

**Estimated cost (2 weeks, 24/7):** ~$88–95  
**Incremental cost vs Sprint 2:** ~$0

> Ansible is free — it runs on the existing Jenkins EC2. Do not provision extra EC2 instances for Ansible target testing; use existing EKS worker nodes.

#### At Sprint End — Same as Sprint 2
```bash
terraform destroy -target=module.eks -auto-approve
terraform destroy -target=module.vpc -auto-approve

aws ec2 stop-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1
```

> Commit all Ansible playbooks and inventory files to Git before teardown.

#### Before Sprint 4 — Rebuild + Reconfigure
```bash
# 1. Start Jenkins EC2
aws ec2 start-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1

# 2. Re-apply infrastructure
terraform apply -auto-approve

# 3. Re-run Ansible to configure fresh nodes (also validates idempotency)
ansible-playbook -i inventory/hosts.ini playbooks/configure.yml
```

---

### Sprint 4 — Full Deployment (ALB + ECR Added)

**Active resources:** Everything from Sprint 3 + ALB + ECR

**Estimated cost (2 weeks, 24/7):** ~$98–105  
**New costs this sprint:** ALB (~$5/2wks), ECR (~$0.50/2wks)

#### Graviton Saving (Task 4.7 — recommended)
Switch worker nodes from `t3.medium` to `t4g.medium` (Graviton 2) for ~20% compute saving:

| Node type | $/hr each | 2 nodes × 2 weeks |
|-----------|-----------|-------------------|
| t3.medium | $0.0416 | ~$27.90 |
| t4g.medium | $0.0336 | ~$22.60 |
| **Saving** | | **~$5.30/sprint** |

Update your Terraform node group config:
```hcl
instance_types = ["t4g.medium"]
ami_type       = "AL2_ARM_64"
```

#### At Sprint End — Full Teardown
```bash
# 1. Delete K8s Ingress first (releases ALB)
kubectl delete ingress --all -n voting-app

# 2. Destroy EKS
terraform destroy -target=module.eks -auto-approve

# 3. Destroy VPC/NAT Gateway
terraform destroy -target=module.vpc -auto-approve

# 4. Stop Jenkins EC2
aws ec2 stop-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1
```

> **Before teardown:** take screenshots of the running app (HTTP 200 response), Jenkins pipeline green stages, `kubectl get pods`, and `kubectl get hpa`. These are your Sprint 6 presentation backup.

#### Before Sprint 5 — Full Rebuild
```bash
# 1. Start Jenkins EC2
aws ec2 start-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1

# 2. Re-apply infrastructure
terraform apply -auto-approve

# 3. Re-run Ansible
ansible-playbook -i inventory/hosts.ini playbooks/configure.yml

# 4. Re-deploy application (trigger Jenkins pipeline or run manually)
kubectl apply -f k8s/
```

Expected full rebuild time: **~20–25 minutes**.

---

### Sprint 5 — Monitoring Stack (Prometheus Storage Added)

**Active resources:** Everything from Sprint 4 + Prometheus EBS volume (50GB gp3)

**Estimated cost (2 weeks, 24/7):** ~$105–112  
**New costs this sprint:** EBS 50GB gp3 (~$4.75/2wks)

> Prometheus and Grafana run inside the EKS cluster — no new EC2 instances. The only new cost is the persistent EBS volume for Prometheus metrics storage.

#### Keep Prometheus Storage Small
For a capstone project, 20–30GB is sufficient for Prometheus retention:
```yaml
# In your Prometheus Helm values or manifest
storage:
  volumeClaimTemplate:
    spec:
      resources:
        requests:
          storage: 20Gi   # not 50Gi — saves ~$1.90/2wks
```

#### At Sprint End — Full Teardown
```bash
# 1. Delete monitoring stack (releases EBS PVC)
helm uninstall prometheus -n monitoring
# or
kubectl delete -f monitoring/ -n monitoring

# 2. Delete K8s Ingress
kubectl delete ingress --all -n voting-app

# 3. Destroy EKS
terraform destroy -target=module.eks -auto-approve

# 4. Destroy VPC/NAT Gateway
terraform destroy -target=module.vpc -auto-approve

# 5. Stop Jenkins EC2
aws ec2 stop-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1
```

> **Before teardown:** export Grafana dashboard JSON files (`Dashboard → Share → Export`) and save alert rule configs to Git. This lets you re-import dashboards quickly in Sprint 6.

#### Before Sprint 6 — Full Rebuild
```bash
# 1. Start Jenkins EC2
aws ec2 start-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1

# 2. Re-apply infrastructure
terraform apply -auto-approve

# 3. Re-run Ansible
ansible-playbook -i inventory/hosts.ini playbooks/configure.yml

# 4. Re-deploy application
kubectl apply -f k8s/

# 5. Re-deploy monitoring stack
helm install prometheus prometheus-community/kube-prometheus-stack \
  -n monitoring --create-namespace \
  -f monitoring/values.yml
```

---

### Sprint 6 — Validation, Hardening & Offboarding

**Active resources:** Same as Sprint 5 (full stack for final demo)

**Estimated cost (2 weeks, 24/7):** ~$105–112

#### Final Teardown — After Viva/Presentation
Once the project is submitted and presented, tear down **all** resources to stop all billing.

```bash
# 1. Delete all K8s resources
kubectl delete namespace voting-app
kubectl delete namespace monitoring

# 2. Destroy entire infrastructure
terraform destroy -auto-approve

# 3. Terminate Jenkins EC2 (full termination, not stop)
aws ec2 terminate-instances \
  --instance-ids <jenkins-instance-id> \
  --region ap-south-1

# 4. Delete ECR images
aws ecr list-images --repository-name <repo-name> --region ap-south-1 \
  --query 'imageIds[*]' --output json | \
  xargs -I{} aws ecr batch-delete-image \
    --repository-name <repo-name> \
    --image-ids {} \
    --region ap-south-1

# 5. Empty and delete S3 bucket (optional — keep if you want Terraform state for portfolio)
aws s3 rm s3://<your-tfstate-bucket> --recursive
aws s3 rb s3://<your-tfstate-bucket>

# 6. Delete DynamoDB table
aws dynamodb delete-table \
  --table-name <terraform-lock-table> \
  --region ap-south-1
```

After cleanup, verify in **AWS Cost Explorer** that all resources show $0 and no unexpected charges appear in the next billing cycle.

---

## Cumulative Cost Summary

| Sprint | Resources Active | Cost (24/7) | Cost (8hr/day workdays) |
|--------|-----------------|-------------|------------------------|
| Sprint 1 | Jenkins EC2 only | ~$10 | ~$4 |
| Sprint 2 | + EKS + NAT GW | ~$90 | ~$42 |
| Sprint 3 | Same as Sprint 2 | ~$90 | ~$42 |
| Sprint 4 | + ALB + ECR | ~$100 | ~$47 |
| Sprint 5 | + Prometheus EBS | ~$110 | ~$52 |
| Sprint 6 | Same as Sprint 5 | ~$110 | ~$52 |
| **Total (24/7)** | | **~$510** | |
| **Total (8hr/day + teardown between sprints)** | | | **~$80–100** |

---

## Quick Reference — Common Commands

```bash
# Stop Jenkins (preserves data)
aws ec2 stop-instances --instance-ids <id> --region ap-south-1

# Start Jenkins
aws ec2 start-instances --instance-ids <id> --region ap-south-1

# Destroy EKS only
terraform destroy -target=module.eks -auto-approve

# Destroy VPC/NAT GW only
terraform destroy -target=module.vpc -auto-approve

# Full destroy
terraform destroy -auto-approve

# Check current running costs (requires Cost Explorer enabled)
aws ce get-cost-and-usage \
  --time-period Start=$(date -d "7 days ago" +%Y-%m-%d),End=$(date +%Y-%m-%d) \
  --granularity DAILY \
  --metrics "UnblendedCost" \
  --region us-east-1
```

> Note: `aws ce` commands always target `us-east-1` regardless of your working region — this is expected behaviour for Cost Explorer.

---

## Cost Optimization Checklist (for Sprint 6 Viva)

- [ ] AWS Budget alerts configured at $50 / $100 / $130
- [ ] EKS destroyed between sprints (saves ~$67 per idle 2-week period)
- [ ] Single NAT Gateway used (not one per AZ) — saves ~$32/mo
- [ ] Graviton nodes (`t4g.medium`) used instead of `t3.medium` — saves ~20% on compute
- [ ] Prometheus storage capped at 20–30GB — saves ~$1–2/sprint vs 50GB
- [ ] ECR images cleaned up after each sprint
- [ ] Cost Explorer data exported to `/docs/cost-analysis/` for before/after comparison
- [ ] Final AWS bill verified at $0 after teardown

---

*Last updated: [Date] by [Name]*
