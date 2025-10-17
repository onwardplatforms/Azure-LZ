#!/bin/bash

# Frontend VM initialization script
set -e

# Update system packages
apt-get update -y
apt-get upgrade -y

# Install required packages
apt-get install -y \
    nginx \
    curl \
    wget \
    unzip \
    htop \
    net-tools \
    jq

# Configure nginx
cat > /etc/nginx/sites-available/default <<EOF
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root /var/www/html;
    index index.html index.htm index.nginx-debian.html;

    server_name _;

    location / {
        try_files \$uri \$uri/ =404;
    }

    location /health {
        access_log off;
        return 200 "healthy\\n";
        add_header Content-Type text/plain;
    }

    # Proxy backend requests
    location /api/ {
        proxy_pass http://backend-service/;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
}
EOF

# Create a simple index page
cat > /var/www/html/index.html <<EOF
<!DOCTYPE html>
<html>
<head>
    <title>Azure Landing Zone - ${vm_type}</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            margin: 40px;
            background-color: #f5f5f5;
        }
        .container {
            background: white;
            padding: 20px;
            border-radius: 8px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }
        .status {
            color: green;
            font-weight: bold;
        }
        .info {
            background: #e3f2fd;
            padding: 10px;
            border-radius: 4px;
            margin: 10px 0;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>🚀 Azure Landing Zone</h1>
        <h2>Frontend Tier - ${vm_type}</h2>
        <div class="status">✅ Service is running</div>
        <div class="info">
            <strong>Server:</strong> <span id="hostname">Loading...</span><br>
            <strong>Zone:</strong> <span id="zone">Loading...</span><br>
            <strong>Timestamp:</strong> <span id="timestamp">Loading...</span>
        </div>
        <h3>Health Check</h3>
        <p><a href="/health">Health Check Endpoint</a></p>
    </div>

    <script>
        // Get hostname and zone information
        fetch('/api/info')
            .then(response => response.json())
            .catch(() => ({hostname: 'frontend-server', zone: 'unknown'}))
            .then(data => {
                document.getElementById('hostname').textContent = data.hostname || window.location.hostname;
                document.getElementById('zone').textContent = data.zone || 'N/A';
                document.getElementById('timestamp').textContent = new Date().toLocaleString();
            });
    </script>
</body>
</html>
EOF

# Enable and start nginx
systemctl enable nginx
systemctl start nginx

# Configure firewall
ufw allow 'Nginx Full'
ufw allow ssh
ufw --force enable

# Install Azure CLI (for monitoring and management)
curl -sL https://aka.ms/InstallAzureCLIDeb | bash

# Install monitoring agent
wget https://raw.githubusercontent.com/Microsoft/OMS-Agent-for-Linux/master/installer/scripts/onboard_agent.sh
chmod +x onboard_agent.sh

# Log the completion
echo "$(date): Frontend VM initialization completed" >> /var/log/vm-init.log

# Signal that the instance is ready
systemctl is-active --quiet nginx && echo "Frontend service is ready"