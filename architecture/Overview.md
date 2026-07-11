# End-to-End DevOps Pipeline for the Example Voting Application on AWS EKS

## Architecture Overview

This solution demonstrates a complete enterprise DevOps implementation for deploying a microservices-based web application on AWS using **Infrastructure as Code (Terraform)**, **Configuration Management (Ansible)**, **CI/CD (Jenkins)**, **Containerization (Docker)**, **Kubernetes (Amazon EKS)**, and **Monitoring (Prometheus & Grafana)**.

The architecture is designed to provide:

- High Availability
- Scalability
- Automation
- Security
- Continuous Integration
- Continuous Deployment
- Infrastructure Monitoring

The deployment follows AWS Well-Architected Framework best practices by separating public and private workloads across multiple Availability Zones while automating the entire software delivery lifecycle.

---

# 1. CI/CD Pipeline (Left Side)

The CI/CD pipeline is orchestrated using **Jenkins**.

Whenever a developer pushes new code to the GitHub repository, a webhook automatically triggers the Jenkins pipeline.

The Jenkins pipeline performs the following stages sequentially:

## Stage 1 – Source Code

- Developer commits code to GitHub.
- GitHub webhook automatically starts Jenkins.
- No manual intervention is required.

---

## Stage 2 – Build and Test

Jenkins performs the following actions:

- Pulls the latest source code
- Builds Docker images
- Executes unit tests
- Performs code validation
- Verifies build integrity

If the build fails, the pipeline stops immediately.

---

## Stage 3 – Push to Amazon ECR

After successful testing, Jenkins:

- Tags the Docker images
- Pushes application images to **Amazon Elastic Container Registry (Amazon ECR)**

Amazon ECR serves as the centralized and secure container image repository for Kubernetes deployments.

---

## Stage 4 – Infrastructure Provisioning

Jenkins executes **Terraform** to provision AWS infrastructure automatically.

Terraform creates:

- Amazon VPC
- Public Subnets
- Private Subnets
- Internet Gateway
- NAT Gateway
- Route Tables
- Security Groups
- IAM Roles
- Amazon EKS Cluster
- Managed Node Groups

This enables Infrastructure as Code (IaC), ensuring consistent, repeatable, and version-controlled infrastructure deployments.

---

## Stage 5 – Configuration Management

Once infrastructure provisioning is complete, Jenkins triggers **Ansible** to configure EC2 instances.

Ansible installs and configures:

- Docker Engine
- AWS CLI
- kubectl
- eksctl
- Helm
- Required operating system packages

This ensures all servers are configured consistently and eliminates manual configuration drift.

---

## Stage 6 – Deployment to Amazon EKS

Jenkins deploys the application using Kubernetes manifests.

Deployment includes:

- Deployments
- Services
- Ingress
- ConfigMaps
- Secrets
- Horizontal Pod Autoscaler (HPA)

Amazon EKS schedules the application pods across worker nodes while ensuring high availability and self-healing capabilities.

---

## Stage 7 – Monitoring

After deployment:

- Prometheus begins collecting infrastructure and application metrics.
- Grafana visualizes collected metrics using dashboards.
- Alertmanager generates alerts for abnormal events.

Alerts can notify administrators through:

- Email
- Slack
- Jenkins Notifications

Examples include:

- Pod failures
- Node failures
- High CPU utilization
- Memory exhaustion
- Failed deployments

---

# 2. AWS Infrastructure

The application is deployed within an AWS Region and spans **two Availability Zones** to provide high availability, fault tolerance, and resilience.

---

## Amazon VPC

The entire solution resides inside a dedicated **Amazon Virtual Private Cloud (VPC)**.

The VPC provides:

- Network isolation
- Private IP addressing
- Secure communication
- Controlled inbound and outbound traffic

---

## Public Subnets

Public subnets host internet-facing resources.

### Internet Gateway

The Internet Gateway provides connectivity between the VPC and the public internet.

It allows users to securely access the application.

---

### Application Load Balancer (ALB)

The Application Load Balancer acts as the public entry point for all incoming traffic.

Responsibilities include:

- HTTP/HTTPS request handling
- SSL/TLS termination
- Health checks
- Load balancing
- Traffic routing

Only the ALB is publicly accessible.

---

### NAT Gateway

The NAT Gateway allows resources inside private subnets to access the internet securely without exposing them publicly.

Typical use cases include:

- Downloading container images
- Installing software packages
- Accessing AWS APIs

Inbound internet connections to private resources are blocked.

---

# 3. Private Subnets

Private subnets host all critical workloads.

These include:

- Amazon EKS
- Kubernetes Worker Nodes
- Application Pods
- Databases

No workload inside private subnets is directly accessible from the internet.

---

# 4. Amazon EKS Cluster

Amazon Elastic Kubernetes Service (Amazon EKS) provides the managed Kubernetes control plane.

AWS manages:

- Kubernetes API Server
- etcd
- Scheduler
- Controller Manager
- Control Plane Availability

The customer manages only worker nodes and application workloads.

---

# 5. Managed Node Groups

Managed Node Groups consist of EC2 worker nodes managed by Amazon EKS.

Responsibilities include:

- Running Kubernetes Pods
- Scheduling workloads
- Auto Scaling
- Self-healing

Worker nodes are distributed across multiple Availability Zones to improve resilience.

---

# 6. Kubernetes Namespace

The application is deployed within a dedicated namespace called **voting-app**.

Namespaces provide logical isolation between workloads and simplify administration.

---

# 7. Application Components

The Example Voting Application follows a microservices architecture composed of five independent services.

## Vote Application (Python)

The Vote application provides the user-facing web interface where users submit their votes.

It is the primary frontend application.

---

## Redis

Redis functions as an in-memory message queue.

Instead of directly writing to the database, votes are temporarily stored inside Redis.

Benefits include:

- High performance
- Loose coupling
- Asynchronous processing

---

## Worker (.NET)

The Worker service continuously monitors Redis.

It:

- Reads incoming votes
- Processes requests
- Writes data into PostgreSQL

The Worker decouples the frontend from the database.

---

## PostgreSQL

PostgreSQL is the application's persistent relational database.

It permanently stores every vote submitted by users.

---

## Result Application (Node.js)

The Result application retrieves vote counts from PostgreSQL and displays live voting results to users.

---

# 8. Kubernetes Resources

Several Kubernetes objects manage the application's lifecycle.

## Services

Provide stable networking and service discovery for application pods.

---

## Ingress

Routes external traffic from the AWS Application Load Balancer to internal Kubernetes Services.

---

## ConfigMaps

Store non-sensitive application configuration.

Examples:

- Environment variables
- Application settings

---

## Secrets

Securely store confidential information such as:

- Database passwords
- API keys
- Authentication credentials

---

## Horizontal Pod Autoscaler (HPA)

Automatically adjusts the number of running pods based on CPU or memory utilization.

Benefits include:

- Improved scalability
- Better performance
- Cost optimization

---

# 9. Amazon Elastic Container Registry (Amazon ECR)

Amazon ECR stores Docker container images built during the Jenkins pipeline.

Advantages include:

- Secure image repository
- Image versioning
- High availability
- Native integration with Amazon EKS

Every deployment retrieves images directly from Amazon ECR.

---

# 10. Amazon S3

Amazon S3 stores Terraform State files.

Benefits include:

- Centralized state management
- Team collaboration
- Versioning
- Disaster recovery

In production environments, S3 is commonly combined with Amazon DynamoDB for Terraform state locking.

---

# 11. Security Components

## IAM Roles

IAM Roles provide secure authentication and authorization between AWS services using least-privilege access.

---

## Security Groups

Security Groups act as stateful virtual firewalls that control inbound and outbound traffic for AWS resources.

---

## Network ACLs

Network ACLs provide stateless subnet-level filtering, offering an additional layer of network protection.

---

# 12. Monitoring Stack

The monitoring solution consists of three major components.

## Prometheus

Prometheus collects metrics from:

- Kubernetes Nodes
- Pods
- Services
- Containers
- Application endpoints

---

## Alertmanager

Alertmanager processes Prometheus alerts.

Typical alerts include:

- Pod crashes
- Node failures
- High CPU utilization
- Memory pressure
- Deployment failures

---

## Grafana

Grafana visualizes collected metrics through interactive dashboards.

Typical dashboards include:

- Kubernetes Cluster Health
- Node Utilization
- Pod Status
- CPU Usage
- Memory Usage
- Network Traffic
- Application Performance

---

# 13. End-to-End User Request Flow

1. A user accesses the application through the internet.
2. The request reaches the AWS Application Load Balancer.
3. The ALB forwards traffic to the Kubernetes Ingress Controller.
4. The Ingress routes the request to the Vote application.
5. The Vote application stores the vote inside Redis.
6. The Worker service retrieves the vote from Redis.
7. The Worker writes the processed vote into PostgreSQL.
8. The Result application retrieves vote data from PostgreSQL.
9. Updated results are displayed to the user in real time.
10. Throughout the process, Prometheus collects metrics while Grafana visualizes infrastructure and application health.

---

# Architecture Highlights

## High Availability

- Multi-AZ deployment
- Managed Kubernetes Control Plane
- Load Balancing
- Self-healing Pods

---

## Scalability

- Kubernetes Horizontal Pod Autoscaler
- Amazon EKS Managed Node Groups
- Stateless Microservices

---

## Automation

- Jenkins CI/CD Pipeline
- Terraform Infrastructure Provisioning
- Ansible Configuration Management

---

## Security

- Private Subnets
- IAM Roles
- Security Groups
- Network ACLs
- Kubernetes Secrets

---

## Observability

- Prometheus Metrics Collection
- Grafana Dashboards
- Alertmanager Notifications

---

## Cost Optimization

- Auto Scaling Worker Nodes
- Efficient Kubernetes Scheduling
- Infrastructure as Code
- Centralized Terraform State Management
- Managed AWS Services reducing operational overhead

---

# Conclusion

This architecture represents a modern enterprise-grade DevOps platform built on AWS. It combines Infrastructure as Code, Configuration Management, Continuous Integration, Continuous Deployment, Container Orchestration, and Observability into a fully automated delivery pipeline.

By leveraging Amazon EKS, Terraform, Ansible, Jenkins, Docker, Prometheus, and Grafana, the solution provides a scalable, resilient, secure, and production-ready deployment platform that aligns with AWS Well-Architected Framework principles and modern cloud-native best practices.