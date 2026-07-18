# Jenkins EC2 Setup Guide

**Task:** 1.3 | **Sprint:** 1 | **Time:** 6 hours

---

## Prerequisites

- [ ] AWS CLI installed and configured locally
- [ ] Task 1.1 complete — you need your VPC ID and Subnet ID
- [ ] Key pair name decided: `jenkins-key`

---

# Step 1 — Create IAM Role and Policy

```bash
# Create the role
aws iam create-role \
  --role-name jenkins-ec2-role \
  --assume-role-policy-document file://scripts/jenkins-ec2/iam/jenkins-trust-policy.json

# Create the policy
aws iam create-policy \
  --policy-name jenkins-ec2-policy \
  --policy-document file://scripts/jenkins-ec2/iam/jenkins-permissions-policy.json

# Attach policy to role
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
aws iam attach-role-policy \
  --role-name jenkins-ec2-role \
  --policy-arn "arn:aws:iam::${ACCOUNT_ID}:policy/jenkins-ec2-policy"

# Create instance profile
aws iam create-instance-profile --instance-profile-name jenkins-ec2-profile
aws iam add-role-to-instance-profile \
  --instance-profile-name jenkins-ec2-profile \
  --role-name jenkins-ec2-role


# Step 2 — Create Security Group
VPC_ID="vpc-xxxxxxxxxxxxxxxxx"   # Replace with your VPC ID

SG_ID=$(aws ec2 create-security-group \
  --group-name jenkins-sg \
  --description "Security group for Jenkins CI/CD server" \
  --vpc-id "${VPC_ID}" \
  --query GroupId --output text)

# Get your current IP automatically
MY_IP=$(curl -s https://checkip.amazonaws.com)/32

# SSH - your IP only
aws ec2 authorize-security-group-ingress \
  --group-id "${SG_ID}" --protocol tcp --port 22 --cidr "${MY_IP}"

# Jenkins web UI
aws ec2 authorize-security-group-ingress \
  --group-id "${SG_ID}" --protocol tcp --port 8080 --cidr "0.0.0.0/0"

# HTTPS
aws ec2 authorize-security-group-ingress \
  --group-id "${SG_ID}" --protocol tcp --port 443 --cidr "0.0.0.0/0"


Step 3 — Create Key Pair
aws ec2 create-key-pair \
  --key-name jenkins-key \
  --query KeyMaterial \
  --output text > jenkins-key.pem

chmod 400 jenkins-key.pem

⚠️ Add *.pem to .gitignore. Never commit the key file.

# Step 4 — Launch EC2 Instance

# Get latest Amazon Linux 2023 AMI
AMI_ID=$(aws ssm get-parameter \
  --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query Parameter.Value --output text)

SUBNET_ID="subnet-xxxxxxxxxxxxxxxxx"   # Replace with your public subnet ID

INSTANCE_ID=$(aws ec2 run-instances \
  --image-id "${AMI_ID}" \
  --count 1 \
  --instance-type t3.medium \
  --key-name jenkins-key \
  --security-group-ids "${SG_ID}" \
  --subnet-id "${SUBNET_ID}" \
  --iam-instance-profile Name=jenkins-ec2-profile \
  --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"VolumeSize":30,"VolumeType":"gp3"}}]' \
  --user-data file://scripts/jenkins-ec2/user-data.sh \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=Jenkins-CI},{Key=Project,Value=voting-app}]' \
  --query Instances[0].InstanceId --output text)

echo "Instance ID: ${INSTANCE_ID}"
aws ec2 wait instance-running --instance-ids "${INSTANCE_ID}"
echo "Instance is running."


# Step 5 — Allocate Elastic IP

ALLOC_ID=$(aws ec2 allocate-address --domain vpc --query AllocationId --output text)

aws ec2 associate-address \
  --instance-id "${INSTANCE_ID}" \
  --allocation-id "${ALLOC_ID}"

EIP=$(aws ec2 describe-addresses \
  --allocation-ids "${ALLOC_ID}" \
  --query Addresses[0].PublicIp --output text)

echo "Jenkins URL: http://${EIP}:8080"


# Step 6 — Monitor Bootstrap

# SSH in (wait ~2 minutes after launch)
ssh -i jenkins-key.pem ec2-user@${EIP}

# Watch the log
tail -f /var/log/user-data.log


Wait for: Jenkins EC2 Bootstrap Complete!

# Get initial admin password
sudo cat /var/lib/jenkins/secrets/initialAdminPassword


# Step 7 — Complete Jenkins Setup Wizard
Open http://<EIP>:8080
Enter the initial admin password
Select Install suggested plugins
Create your admin user
Set Jenkins URL to http://<EIP>:8080
Click Start using Jenkins
# Step 8 — Install Additional Plugins
Go to Manage Jenkins → Plugins → Available and install:

Kubernetes
Docker
Docker Pipeline
AWS Credentials
Pipeline: AWS Steps
Configuration as Code
Tick Restart Jenkins when installation is complete.

# Step 9 — Verify Installation

# Run these on the EC2 instance via SSH

sudo -u jenkins docker run hello-world   # Docker works for jenkins user
aws sts get-caller-identity              # IAM role is active
kubectl version --client                 # kubectl installed
eksctl version                           # eksctl installed
helm version                             # Helm installed

## Troubleshooting Jenkins not starting

sudo systemctl status jenkins
sudo journalctl -u jenkins -f

## Docker permission denied for jenkins user
sudo usermod -aG docker jenkins
sudo systemctl restart jenkins

## AWS CLI not returning role
curl http://169.254.169.254/latest/meta-data/iam/info

## Bootstrap did not complete
sudo cat /var/log/user-data.log

## Cost Estimate
Resource	Monthly
EC2 t3.medium	~$30.00
EBS 30 GB gp3	~$2.40
Elastic IP (attached)	$0.00
Sprint 1 total (2 weeks)	~$16
Stop the instance when not in use to save cost.

Security Checklist
 SSH port 22 restricted to team IPs only
 jenkins-key.pem in .gitignore
 Admin password changed from initial value
 No static AWS credentials stored anywhere
 Jenkins plugins kept up to date

 # Last updated: Sprint 1 by Config & Automation Lead

 
---

## File 3 of 6
**Path:** `scripts/jenkins-ec2/iam/jenkins-trust-policy.json`

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowEC2Service",
      "Effect": "Allow",
      "Principal": {
        "Service": "ec2.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
