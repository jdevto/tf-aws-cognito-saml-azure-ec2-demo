# AWS Cognito SAML Azure AD Integration with EC2 and ALB

This Terraform demo creates a complete infrastructure setup for AWS Cognito with Azure AD SAML integration, including networking, compute, and load balancing with authentication. This is a demonstration project showing how to integrate AWS Cognito with Azure AD using SAML authentication behind an Application Load Balancer.

## Architecture

The infrastructure includes:

- **AWS Cognito User Pool** with SAML identity provider support
- **Azure AD SAML Integration** via Cognito identity provider
- **VPC** with public and private subnets (excluding local zones)
- **EC2 Instance** running a Flask demo application
- **Application Load Balancer** with HTTPS and Cognito authentication
- **ACM Certificate** for HTTPS

## Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.0
- An Azure AD tenant with an Enterprise Application configured
- A domain name for the ACM certificate (or use ALB DNS name for testing)

## Azure AD Configuration

Before deploying, you need to configure Azure AD:

### 1. Create Enterprise Application in Azure AD

1. Go to Azure Portal → Azure Active Directory → Enterprise Applications
2. Click "New application" → "Create your own application"
3. Name it (e.g., "AWS Cognito SAML Demo")
4. Select "Integrate any other application you don't find in the gallery (Non-gallery)"

### 2. Configure SAML Settings

1. In your Enterprise Application, go to "Single sign-on" → "SAML"
2. Click "Edit" on Basic SAML Configuration
3. Configure:
   - **Identifier (Entity ID)**: `urn:amazon:cognito:sp:${COGNITO_USER_POOL_ID}`
   - **Reply URL (Assertion Consumer Service URL)**: `https://${COGNITO_DOMAIN}.auth.${REGION}.amazoncognito.com/saml2/idpresponse`
   - **Sign on URL**: `https://${COGNITO_DOMAIN}.auth.${REGION}.amazoncognito.com/saml2/idpresponse`

4. Save the configuration

### 3. Get Required Information

You'll need:

- **Tenant ID**: Found in Azure AD → Overview
- **Application (Client) ID**: Found in your Enterprise Application → Properties

### 4. Configure User Attributes

In Azure AD Enterprise Application → Single sign-on → SAML → User Attributes & Claims:

- Ensure `emailaddress` claim is mapped (required)
- Ensure `givenname` claim is mapped (optional, for user's first name)
- Ensure `surname` claim is mapped (optional, for user's last name)
- Ensure `upn` (userPrincipalName) claim is mapped (required, used as username in Cognito)

**Note**: The SAML Signing Option should be set to "Sign SAML assertion" (not just "Sign SAML response") for proper signature validation.

## Deployment

### 1. Clone and Navigate

```bash
cd tf-aws-cognito-saml-azure-ec2-demo
```

### 2. Create terraform.tfvars

Create a `terraform.tfvars` file with your values:

```hcl
azure_tenant_id = "your-azure-tenant-id"
azure_client_id = "your-azure-client-id"
domain_name     = "your-domain.com"
cognito_domain_prefix = "your-cognito-domain-prefix"  # Optional, will be auto-generated if not provided
```

### 3. Initialize Terraform

```bash
terraform init
```

### 4. Plan Deployment

```bash
terraform plan
```

### 5. Deploy Infrastructure

```bash
terraform apply
```

### 6. Configure ACM Certificate Validation

After deployment, you'll need to validate the ACM certificate:

1. Get the validation records:

   ```bash
   terraform output acm_certificate_validation_records
   ```

2. Add the DNS validation records to your domain's DNS provider

3. Wait for certificate validation (usually takes a few minutes)

4. Once validated, the HTTPS listener will work properly

### 7. Configure Azure AD with Terraform Outputs

After deployment, get the required values for Azure AD configuration:

```bash
# Get Entity ID and Reply URL for Azure AD
terraform output entity_id
terraform output redirect_uri
```

Update your Azure AD Enterprise Application with these values:

- **Identifier (Entity ID)**: Use the `entity_id` output
- **Reply URL**: Use the `redirect_uri` output

## Testing

### 1. Access the Application

Once deployed, access the application via:

- HTTPS: `https://${domain_name}` (after certificate validation)
- Or directly via ALB DNS: `https://${alb_dns_name}` (will show certificate warning)

### 2. Authentication Flow

1. Access the ALB URL
2. You'll be redirected to Cognito hosted UI
3. Cognito will redirect to Azure AD for SAML authentication
4. After successful Azure AD authentication, you'll be redirected back
5. The application will display your authentication information

### 3. Verify Authentication

The demo application displays:

- Authentication status
- User identity information
- OIDC token data
- Request headers

**Note**: This is a SAML SSO integration. Users remain logged into Azure AD, so logout functionality is not included. Users will be automatically re-authenticated when accessing the application if they're still logged into Azure AD.

## Outputs

After deployment, you can get important information:

```bash
# ALB DNS name
terraform output alb_dns_name

# Cognito User Pool ID
terraform output cognito_user_pool_id

# Cognito Domain
terraform output cognito_domain

# Application URL
terraform output application_url

# Health check URL (no authentication required)
terraform output health_check_url

# Cognito Client ID
terraform output cognito_client_id

# Entity ID and Reply URL for Azure AD configuration
terraform output entity_id
terraform output redirect_uri

# ACM Certificate validation records
terraform output acm_certificate_validation_records
```

## Configuration

### Variables

| Variable | Description | Type | Default | Required |
|----------|-------------|------|---------|----------|
| `azure_tenant_id` | Azure AD tenant ID | string | - | yes |
| `azure_client_id` | Azure AD application client ID | string | - | yes |
| `domain_name` | Domain name for ACM certificate | string | - | yes |
| `instance_type` | EC2 instance type | string | `t3.micro` | no |
| `vpc_cidr` | CIDR block for VPC | string | `10.0.0.0/16` | no |
| `cognito_domain_prefix` | Prefix for Cognito hosted UI domain | string | `""` | no |
| `app_name` | Application name for resource naming | string | `cognito-saml` | no |
| `environment` | Environment name | string | `dev` | no |

**Note**: The AWS region is hardcoded to `ap-southeast-2` in `versions.tf`. Modify the provider configuration if you need a different region.

## Troubleshooting

### Certificate Validation Issues

If the certificate doesn't validate:

1. Check DNS records are correctly added
2. Wait a few minutes for propagation
3. Verify the domain name matches exactly

### Authentication Not Working

1. Verify Azure AD Enterprise Application is configured correctly:
   - Entity ID matches `terraform output entity_id`
   - Reply URL matches `terraform output redirect_uri`
   - SAML Signing Option is set to "Sign SAML assertion"
2. Check Cognito User Pool Client callback URLs include both domain and ALB DNS
3. Verify SAML attribute mappings in Cognito (emailaddress, givenname, surname, upn)
4. Check CloudWatch logs for errors
5. Verify user attributes are correctly mapped in Azure AD (especially `upn` for username)

### EC2 Instance Not Responding

1. Check security group rules
2. Verify EC2 instance is in the target group
3. Access EC2 instance via SSM Session Manager (SSM access is enabled):

   ```bash
   aws ssm start-session --target <instance-id>
   ```

4. Check EC2 instance logs: `sudo journalctl -u flask-app -f`
5. Verify Flask app is running: `sudo systemctl status flask-app`
6. Test health endpoint: `curl https://<your-domain>/health`

## Cleanup

To destroy all resources:

```bash
terraform destroy
```

**Note**: Make sure to:

1. Delete the Azure AD Enterprise Application if no longer needed
2. Remove DNS validation records
3. Wait for all resources to be deleted before removing VPC

## Security Considerations

- EC2 instances are in private subnets (no direct internet access)
- Security groups follow least privilege principle
- HTTPS is enforced via HTTP to HTTPS redirect
- Cognito authentication is required for all requests (except `/health` endpoint)
- EC2 instances use SSM for access (SSH is disabled)
- NAT Gateway provides outbound internet access for EC2 instances
- Consider adding WAF rules for additional protection

## Cost Estimation

Approximate monthly costs (ap-southeast-2):

- ALB: ~$20/month
- EC2 t3.micro: ~$8/month
- NAT Gateway: ~$35/month (single NAT Gateway for all private subnets)
- Data transfer: Variable
- Cognito: Free tier available, then pay-per-use

Total: ~$63+/month depending on usage and data transfer

## License

See LICENSE file for details.
