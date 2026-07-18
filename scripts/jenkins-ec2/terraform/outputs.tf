# =============================================================================
# Outputs — Jenkins EC2 Terraform Module
# =============================================================================

output "jenkins_url" {
  description = "Jenkins web UI URL — open this in your browser after bootstrap completes (~5 min)"
  value       = "http://${aws_eip.jenkins.public_ip}:8080"
}

output "elastic_ip" {
  description = "Elastic IP address attached to the Jenkins instance"
  value       = aws_eip.jenkins.public_ip
}

output "instance_id" {
  description = "EC2 instance ID of the Jenkins server"
  value       = aws_instance.jenkins.id
}

output "ssh_command" {
  description = "SSH command to connect to the Jenkins instance"
  value       = "ssh -i ${var.key_name}.pem ec2-user@${aws_eip.jenkins.public_ip}"
}

output "iam_role_arn" {
  description = "ARN of the Jenkins IAM role (needed for EKS aws-auth ConfigMap)"
  value       = aws_iam_role.jenkins.arn
}

output "security_group_id" {
  description = "ID of the Jenkins security group"
  value       = aws_security_group.jenkins.id
}

output "initial_password_command" {
  description = "Command to retrieve the Jenkins initial admin password after SSH-ing in"
  value       = "sudo cat /var/lib/jenkins/secrets/initialAdminPassword"
}
