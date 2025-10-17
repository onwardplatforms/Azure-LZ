#!/bin/bash

# Backend VM initialization script
set -e

# Update system packages
apt-get update -y
apt-get upgrade -y

# Install required packages
apt-get install -y \
    nginx \
    nodejs \
    npm \
    curl \
    wget \
    unzip \
    htop \
    net-tools \
    jq \
    python3 \
    python3-pip

# Configure nginx as a reverse proxy
cat > /etc/nginx/sites-available/default <<EOF
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    server_name _;

    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
    }

    location /health {
        access_log off;
        return 200 "healthy\\n";
        add_header Content-Type text/plain;
    }
}
EOF

# Create a simple Node.js backend service
mkdir -p /opt/backend-service
cat > /opt/backend-service/package.json <<EOF
{
  "name": "azure-lz-backend",
  "version": "1.0.0",
  "description": "Azure Landing Zone Backend Service",
  "main": "server.js",
  "scripts": {
    "start": "node server.js"
  },
  "dependencies": {
    "express": "^4.18.2"
  }
}
EOF

cat > /opt/backend-service/server.js <<EOF
const express = require('express');
const os = require('os');
const app = express();
const port = 3000;

// Middleware
app.use(express.json());

// Health check endpoint
app.get('/health', (req, res) => {
    res.status(200).send('healthy');
});

// Info endpoint
app.get('/info', (req, res) => {
    res.json({
        hostname: os.hostname(),
        zone: process.env.ZONE || 'unknown',
        timestamp: new Date().toISOString(),
        service: '${vm_type}',
        uptime: process.uptime()
    });
});

// API endpoints
app.get('/', (req, res) => {
    res.json({
        message: 'Azure Landing Zone Backend Service',
        hostname: os.hostname(),
        timestamp: new Date().toISOString()
    });
});

app.get('/api/status', (req, res) => {
    res.json({
        status: 'running',
        service: 'backend',
        hostname: os.hostname(),
        timestamp: new Date().toISOString()
    });
});

// Start server
app.listen(port, () => {
    console.log(\`Backend service listening at http://localhost:$${port}\`);
});
EOF

# Install Node.js dependencies
cd /opt/backend-service
npm install

# Create systemd service for the backend
cat > /etc/systemd/system/backend-service.service <<EOF
[Unit]
Description=Azure LZ Backend Service
After=network.target

[Service]
Type=simple
User=www-data
WorkingDirectory=/opt/backend-service
ExecStart=/usr/bin/node server.js
Restart=on-failure
RestartSec=5
Environment=NODE_ENV=production

[Install]
WantedBy=multi-user.target
EOF

# Enable and start services
systemctl daemon-reload
systemctl enable backend-service
systemctl start backend-service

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
echo "$(date): Backend VM initialization completed" >> /var/log/vm-init.log

# Signal that the instance is ready
systemctl is-active --quiet backend-service && systemctl is-active --quiet nginx && echo "Backend service is ready"