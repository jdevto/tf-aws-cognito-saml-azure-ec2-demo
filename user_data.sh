#!/bin/bash
set -e

# Update system
yum update -y

# Install Python 3 and pip
yum install -y python3 python3-pip

# Install Flask application
mkdir -p /opt/app
cd /opt/app

# Copy application files (these would be in S3 or baked into AMI in production)
# For demo, we'll create them inline
cat > app.py << 'EOF'
#!/usr/bin/env python3
"""
Flask demo application for Cognito SAML authentication
Displays user information from Cognito session
"""

from flask import Flask, render_template, request, redirect
import json
import os
import urllib.parse

app = Flask(__name__)

# Cognito configuration from environment variables (required, no defaults)
COGNITO_DOMAIN = os.getenv('COGNITO_DOMAIN')
COGNITO_CLIENT_ID = os.getenv('COGNITO_CLIENT_ID')
COGNITO_REGION = os.getenv('COGNITO_REGION')
APPLICATION_URL = os.getenv('APPLICATION_URL')

# Validate required environment variables at startup
required_vars = {
    'COGNITO_DOMAIN': COGNITO_DOMAIN,
    'COGNITO_CLIENT_ID': COGNITO_CLIENT_ID,
    'COGNITO_REGION': COGNITO_REGION,
    'APPLICATION_URL': APPLICATION_URL
}

missing_vars = [var for var, value in required_vars.items() if not value]
if missing_vars:
    raise ValueError(f"Missing required environment variables: {', '.join(missing_vars)}")

@app.route('/')
def index():
    """Main page displaying user information from Cognito"""
    # Get user information from ALB headers
    # ALB adds these headers after Cognito authentication
    # Flask's request.headers is case-insensitive - use the exact header name ALB sends
    oidc_identity = request.headers.get('X-Amzn-Oidc-Identity') or ''
    oidc_data_header = request.headers.get('X-Amzn-Oidc-Data') or ''
    oidc_token = request.headers.get('X-Amzn-Oidc-Accesstoken') or ''

    user_info = {
        'x_amzn_oidc_data': oidc_data_header if oidc_data_header else 'Not available',
        'x_amzn_oidc_identity': oidc_identity if oidc_identity else 'Not available',
        'x_amzn_oidc_accesstoken': oidc_token if oidc_token else 'Not available',
    }

    # Check if user is authenticated - must have a non-empty identity value
    # This is the definitive check: if we have an identity, user is authenticated
    is_authenticated = bool(oidc_identity and len(oidc_identity.strip()) > 0)

    # Try to decode the OIDC data if available
    oidc_data = {}
    if user_info['x_amzn_oidc_data'] != 'Not available':
        try:
            import base64
            import json
            # The header is base64url encoded
            decoded = base64.urlsafe_b64decode(user_info['x_amzn_oidc_data'] + '==')
            oidc_data = json.loads(decoded)
        except Exception as e:
            oidc_data = {'error': f'Could not decode: {str(e)}'}

    # Get all headers for debugging
    all_headers = dict(request.headers)

    return render_template('index.html',
                         user_info=user_info,
                         oidc_data=oidc_data,
                         all_headers=all_headers,
                         is_authenticated=is_authenticated)

@app.route('/health')
def health():
    """Health check endpoint"""
    return {'status': 'healthy'}, 200

@app.route('/login')
def login():
    """
    Login endpoint - redirects to Cognito hosted UI
    Note: With ALB authenticate-cognito, this is optional as users are
    automatically redirected when accessing protected routes.
    This endpoint is useful for explicit login links.
    """
    redirect_uri = urllib.parse.quote(f"{APPLICATION_URL}/oauth2/idpresponse", safe='')
    cognito_login_url = (
        f"https://{COGNITO_DOMAIN}.auth.{COGNITO_REGION}.amazoncognito.com/"
        f"login?client_id={COGNITO_CLIENT_ID}&response_type=code&"
        f"redirect_uri={redirect_uri}&scope=openid+email+profile"
    )
    return redirect(cognito_login_url)

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=80, debug=False)
EOF

mkdir -p templates
cat > templates/index.html << 'EOHTML'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Cognito SAML Demo</title>
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, sans-serif;
            max-width: 1200px;
            margin: 0 auto;
            padding: 20px;
            background-color: #f5f5f5;
        }
        .container {
            background: white;
            border-radius: 8px;
            padding: 30px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }
        h1 {
            color: #232f3e;
            border-bottom: 3px solid #ff9900;
            padding-bottom: 10px;
        }
        h2 {
            color: #232f3e;
            margin-top: 30px;
        }
        .info-section {
            background: #f9f9f9;
            border-left: 4px solid #ff9900;
            padding: 15px;
            margin: 15px 0;
            border-radius: 4px;
        }
        .info-item {
            margin: 10px 0;
        }
        .info-label {
            font-weight: bold;
            color: #555;
            display: inline-block;
            min-width: 200px;
        }
        .info-value {
            color: #333;
            word-break: break-all;
        }
        pre {
            background: #2d2d2d;
            color: #f8f8f2;
            padding: 15px;
            border-radius: 4px;
            overflow-x: auto;
            font-size: 12px;
        }
        .success {
            color: #28a745;
            font-weight: bold;
        }
        .warning {
            color: #ffc107;
            font-weight: bold;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>🔐 AWS Cognito SAML Azure AD Demo</h1>

        <div class="info-section">
            <h2>Authentication Status</h2>
            {% if is_authenticated == True %}
            <p class="success">✅ Successfully authenticated via Cognito</p>
            {% elif user_info.x_amzn_oidc_identity != 'Not available' %}
            <p class="success">✅ Successfully authenticated via Cognito</p>
            {% else %}
            <p class="warning">⚠️ No authentication data found</p>
            <p style="margin-top: 15px;">
                <a href="/login" style="display: inline-block; padding: 12px 24px; background-color: #28a745; color: white; text-decoration: none; border-radius: 4px; font-weight: bold; font-size: 16px; box-shadow: 0 2px 4px rgba(0,0,0,0.2);">
                    🔑 Login
                </a>
            </p>
            {% endif %}
        </div>

        <div class="info-section">
            <h2>User Information</h2>
            <div class="info-item">
                <span class="info-label">Identity ID:</span>
                <span class="info-value">{{ user_info.x_amzn_oidc_identity }}</span>
            </div>
            <div class="info-item">
                <span class="info-label">Access Token:</span>
                <span class="info-value">{{ user_info.x_amzn_oidc_accesstoken[:50] }}...</span>
            </div>
        </div>

        {% if oidc_data %}
        <div class="info-section">
            <h2>OIDC Token Data</h2>
            <pre>{{ oidc_data | tojson(indent=2) }}</pre>
        </div>
        {% endif %}

        <div class="info-section">
            <h2>Request Headers</h2>
            <pre>{{ all_headers | tojson(indent=2) }}</pre>
        </div>

        <div class="info-section">
            <h2>About</h2>
            <p>This application demonstrates AWS Cognito integration with Azure AD SAML authentication.</p>
            <p>The authentication flow:</p>
            <ol>
                <li>User accesses the ALB URL</li>
                <li>ALB redirects to Cognito for authentication</li>
                <li>Cognito redirects to Azure AD for SAML authentication</li>
                <li>After successful authentication, user is redirected back to the application</li>
                <li>ALB adds authentication headers to the request</li>
            </ol>
        </div>
    </div>
</body>
</html>
EOHTML

# Install Flask
pip3 install Flask==3.0.0

# Create systemd service
cat > /etc/systemd/system/flask-app.service << EOFSERVICE
[Unit]
Description=Flask Cognito SAML Demo App
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/app
Environment="COGNITO_DOMAIN=${cognito_domain}"
Environment="COGNITO_CLIENT_ID=${cognito_client_id}"
Environment="COGNITO_REGION=${cognito_region}"
Environment="APPLICATION_URL=${application_url}"
ExecStart=/usr/bin/python3 /opt/app/app.py
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOFSERVICE

# Enable and start the service
systemctl daemon-reload
systemctl enable flask-app
systemctl start flask-app

# Allow HTTP traffic through firewall (if firewalld is running)
if systemctl is-active --quiet firewalld; then
    firewall-cmd --permanent --add-service=http
    firewall-cmd --reload
fi
