
# Spec: Jenkins EC2 Provisioning for CI/CD Pipeline

**Task ID:** 1.3
**Sprint:** 1
**Component:** CI/CD (Jenkins)
**Priority:** High
**Effort:** 6 hours
**Status:** ⬜ Not Started

---

## Overview

Provision a Jenkins server on AWS EC2 with Docker, AWS CLI, and Kubernetes plugins.
The server orchestrates the CI/CD pipeline for the voting application on AWS EKS across
7 stages: Source Code → Build/Test → Push to ECR → Terraform → Ansible → EKS Deploy → Monitoring.

---

## Functional Requirements

| ID   | Requirement                                                 | Priority |
|------|-------------------------------------------------------------|----------|
| FR-1 | Jenkins accessible via web UI on port 8080                  | High     |
| FR-2 | Docker Engine accessible by jenkins user (no sudo)          | High     |
| FR-3 | AWS CLI v2 using IAM role — no static credentials           | High     |
| FR-4 | kubectl and eksctl installed for EKS management             | High     |
| FR-5 | Jenkins Kubernetes plugin for EKS integration               | High     |
| FR-6 | Jenkins Docker plugin for container builds                  | High     |
| FR-7 | Jenkins AWS Credentials plugin for AWS service access       | High     |
| FR-8 | Helm installed for Kubernetes package management            | Medium   |

---

## Non-Functional Requirements

| ID    | Requirement                                              | Priority |
|-------|----------------------------------------------------------|----------|
| NFR-1 | EC2 instance type: t3.medium (2 vCPU, 4 GB RAM)         | High     |
| NFR-2 | EBS volume: 30 GB gp3                                    | High     |
| NFR-3 | Amazon Linux 2023 AMI                                    | Medium   |
| NFR-4 | Security groups with least-privilege access              | High     |
| NFR-5 | IAM role authentication — no static credentials          | High     |
| NFR-6 | Automated bootstrap via EC2 user data script             | Medium   |
| NFR-7 | All tool versions pinned for reproducibility             | Medium   |

---

## EC2 Instance Configuration

| Parameter     | Value             | Rationale                                           |
|---------------|-------------------|-----------------------------------------------------|
| Instance Type | t3.medium         | 2 vCPU, 4 GB RAM — handles Jenkins + Docker builds  |
| AMI           | Amazon Linux 2023 | Native AWS integration, minimal footprint           |
| EBS Volume    | 30 GB gp3         | Jenkins data, Docker images, build artifacts        |
| Key Pair      | jenkins-key       | SSH access for troubleshooting                      |
| Elastic IP    | Yes               | Stable IP for Jenkins URL and GitHub webhook        |

---

## Security Group Rules (jenkins-sg)

| Direction | Port | Source        | Purpose               |
|-----------|------|---------------|-----------------------|
| Inbound   | 22   | Team IPs only | SSH access            |
| Inbound   | 8080 | 0.0.0.0/0     | Jenkins web UI        |
| Inbound   | 443  | 0.0.0.0/0     | HTTPS (reverse proxy) |
| Outbound  | All  | 0.0.0.0/0     | AWS APIs, ECR, EKS    |

---

## IAM Role (jenkins-ec2-role)

EC2 instance profile with permissions for:
- **ECR** — push/pull container images
- **EKS** — describe cluster, access Kubernetes API
- **S3** — read/write Terraform state bucket
- **DynamoDB** — Terraform state locking
- **CloudWatch** — logs and metrics
- **IAM PassRole** — for EKS service accounts (extended in Task 1.4)
- **SSM** — parameter store access

See `scripts/jenkins-ec2/iam/` for full policy JSON files.

---

## Software Stack

| Software        | Version | Purpose                       |
|-----------------|---------|-------------------------------|
| Java (Corretto) | 17      | Jenkins runtime               |
| Jenkins         | LTS     | CI/CD orchestration           |
| Docker Engine   | 24.x    | Container builds              |
| Docker Compose  | 2.24.x  | Multi-container orchestration |
| AWS CLI         | 2.x     | AWS service interaction       |
| kubectl         | 1.28.x  | Kubernetes cluster management |
| eksctl          | Latest  | EKS cluster management        |
| Helm            | 3.x     | Kubernetes package management |
| Git             | Latest  | Source code management        |

---

## Jenkins Plugins

| Plugin                | Purpose                                     |
|-----------------------|---------------------------------------------|
| kubernetes            | Use EKS pods as build agents                |
| docker-plugin         | Build and manage Docker images              |
| docker-workflow       | Docker steps in Declarative Pipeline        |
| aws-credentials       | Secure AWS credential storage               |
| pipeline-aws          | AWS CLI steps in Pipeline                   |
| workflow-aggregator   | Pipeline as Code (Jenkinsfile)              |
| git                   | GitHub source code integration              |
| github                | GitHub webhooks and PR integration          |
| credentials-binding   | Inject credentials as environment variables |
| configuration-as-code | Jenkins config as YAML (JCasC)              |

---

## Implementation Phases

### Phase 1 — AWS Infrastructure (2 hrs)
- [ ] Create IAM role `jenkins-ec2-role` with trust policy
- [ ] Create and attach IAM policy `jenkins-ec2-policy`
- [ ] Create EC2 instance profile `jenkins-ec2-profile`
- [ ] Create security group `jenkins-sg`
- [ ] Create key pair `jenkins-key` (never commit `.pem` to Git)
- [ ] Allocate Elastic IP

### Phase 2 — EC2 Provisioning (1 hr)
- [ ] Get latest Amazon Linux 2023 AMI ID via SSM
- [ ] Launch t3.medium with 30 GB gp3 EBS and user-data.sh
- [ ] Associate Elastic IP
- [ ] Verify SSH: `ssh -i jenkins-key.pem ec2-user@<EIP>`

### Phase 3 — Bootstrap Verification (1 hr)
- [ ] Monitor: `tail -f /var/log/user-data.log`
- [ ] Verify Jenkins: `systemctl status jenkins`
- [ ] Verify Docker: `docker --version`
- [ ] Verify AWS CLI: `aws sts get-caller-identity`
- [ ] Verify kubectl: `kubectl version --client`
- [ ] Verify eksctl: `eksctl version`
- [ ] Retrieve initial admin password

### Phase 4 — Jenkins Configuration (2 hrs)
- [ ] Open `http://<EIP>:8080` and complete setup wizard
- [ ] Install suggested plugins + additional plugins listed above
- [ ] Create admin user with strong password
- [ ] Configure Jenkins URL to Elastic IP
- [ ] Confirm all plugins installed and Jenkins restarts cleanly

---

## Definition of Done

- [ ] Jenkins accessible at `http://<EIP>:8080`
- [ ] `docker run hello-world` succeeds as jenkins user (no sudo)
- [ ] `aws sts get-caller-identity` returns IAM role ARN
- [ ] `kubectl version --client` shows v1.28+
- [ ] `eksctl version` returns installed version
- [ ] `helm version` returns v3.x
- [ ] All 10 Jenkins plugins installed
- [ ] Jenkins auto-starts on reboot
- [ ] Initial admin password replaced with new admin user

---

## Dependencies

| Task     | Type         | Description                                           |
|----------|--------------|-------------------------------------------------------|
| Task 1.1 | Prerequisite | Architecture diagram defines region, VPC, subnet IDs |
| Task 1.4 | Follow-up    | IRSA extends IAM role for EKS pod-level access        |
| Sprint 2 | Downstream   | Jenkins pipeline for Terraform needs this server      |
| Sprint 3 | Downstream   | Ansible integration in Jenkins needs this server      |

---

## Risks and Mitigations

| Risk                           | Likelihood | Impact | Mitigation                                    |
|--------------------------------|------------|--------|-----------------------------------------------|
| AWS free tier limits exceeded  | Medium     | High   | Billing alerts; stop instance when idle       |
| Jenkins plugin compatibility   | Medium     | Medium | Pin versions; test locally in Docker first    |
| Docker storage exhaustion      | Medium     | Medium | CloudWatch disk alarm; cleanup cron job       |
| IAM errors during pipeline     | Medium     | High   | Start broad, restrict after testing           |
| Bootstrap script fails mid-run | Low        | High   | Check `/var/log/user-data.log` for errors     |

---

## Next Steps

1. Update Task 1.3 to 🟢 in `docs/sprints/sprint-1.md`
2. Record Jenkins URL in the Key Decisions Log
3. Proceed to Task 1.4 — IRSA configuration

*Last updated: Sprint 1 by Config & Automation Lead*
