#!/bin/bash
# =============================================================================
# Jenkins EC2 Bootstrap Script — Task 1.3, Sprint 1
# AMI: Amazon Linux 2023
# =============================================================================

set -euxo pipefail

exec > >(tee /var/log/user-data.log | logger -t user-data -s 2>/dev/console) 2>&1

echo "============================================================"
echo " Bootstrap Starting: $(date)"
echo "============================================================"

# 1. System updates
echo "[1/8] Updating system packages..."
dnf update -y
dnf install -y wget curl unzip git tar

# 2. Java 17
echo "[2/8] Installing Java 17 (Amazon Corretto)..."
dnf install -y java-17-amazon-corretto-devel
java -version

# 3. Jenkins LTS
echo "[3/8] Installing Jenkins LTS..."
wget -O /etc/yum.repos.d/jenkins.repo \
  https://pkg.jenkins.io/redhat-stable/jenkins.repo
rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key
dnf install -y jenkins

mkdir -p /etc/systemd/system/jenkins.service.d
cat > /etc/systemd/system/jenkins.service.d/override.conf << 'EOF'
[Service]
Environment="JAVA_OPTS=-Xmx1g -Xms256m -Djava.awt.headless=true"
EOF

systemctl daemon-reload
systemctl enable jenkins

# 4. Docker
echo "[4/8] Installing Docker..."
dnf install -y docker
systemctl enable docker
systemctl start docker
usermod -aG docker jenkins

DOCKER_COMPOSE_VERSION="2.24.5"
curl -SL \
  "https://github.com/docker/compose/releases/download/v${DOCKER_COMPOSE_VERSION}/docker-compose-linux-x86_64" \
  -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose
docker-compose --version

# 5. AWS CLI v2
echo "[5/8] Installing AWS CLI v2..."
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp/
/tmp/aws/install
rm -rf /tmp/awscliv2.zip /tmp/aws/
aws --version

# 6. kubectl v1.28
echo "[6/8] Installing kubectl v1.28..."
KUBECTL_VERSION="1.28.7"
curl -fsSL \
  "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/amd64/kubectl" \
  -o /usr/local/bin/kubectl
chmod +x /usr/local/bin/kubectl
kubectl version --client

# 7. eksctl
echo "[7/8] Installing eksctl..."
curl -fsSL \
  "https://github.com/weaveworks/eksctl/releases/latest/download/eksctl_Linux_amd64.tar.gz" \
  | tar xz -C /tmp
mv /tmp/eksctl /usr/local/bin/eksctl
chmod +x /usr/local/bin/eksctl
eksctl version

# 8. Helm v3
echo "[8/8] Installing Helm v3..."
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \
  -o /tmp/get-helm.sh
chmod +x /tmp/get-helm.sh
/tmp/get-helm.sh
rm /tmp/get-helm.sh
helm version

# Start Jenkins
echo "Starting Jenkins..."
systemctl start jenkins

# Wait for Jenkins to be ready
echo "Waiting for Jenkins to be ready..."
for i in {1..30}; do
  if curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/login | grep -q "200"; then
    echo "Jenkins is ready."
    break
  fi
  echo "Attempt ${i}/30 — waiting..."
  sleep 10
done

# Save initial admin password
INIT_PASS=$(sudo cat /var/lib/jenkins/secrets/initialAdminPassword)
echo "Initial admin password saved to /home/ec2-user/jenkins-initial-password.txt"
echo "${INIT_PASS}" > /home/ec2-user/jenkins-initial-password.txt
chmod 600 /home/ec2-user/jenkins-initial-password.txt

PUBLIC_IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4)

echo "============================================================"
echo " Jenkins EC2 Bootstrap Complete: $(date)"
echo " Jenkins URL : http://${PUBLIC_IP}:8080"
echo " Admin pass  : /home/ec2-user/jenkins-initial-password.txt"
echo "============================================================"
