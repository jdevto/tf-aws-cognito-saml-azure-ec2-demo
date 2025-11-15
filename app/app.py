#!/usr/bin/env python3
"""
Flask demo application for Cognito SAML authentication
Displays user information from Cognito session
"""

from flask import Flask, render_template, request, redirect, url_for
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
    app.run(host='0.0.0.0', port=80, debug=True)
