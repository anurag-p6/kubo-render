# IPFS Node Deployment Guide

> End-to-end walkthrough for deploying a Kubo IPFS node on Akamai Cloud, exposing it via a DuckDNS domain, securing it with nginx + HTTPS, and connecting the Invoice app to it.

---

## Table of Contents

1. [Create an Akamai (Linode) Instance](#step-1-create-an-akamai-linode-instance)
2. [Connect to the Server](#step-2-connect-to-the-server)
3. [Open Required Ports](#step-3-open-required-ports)
4. [Set Up a DuckDNS Domain](#step-4-set-up-a-duckdns-domain)
5. [Install Kubo (IPFS)](#step-5-install-kubo-ipfs)
6. [Configure Kubo](#step-6-configure-kubo)
7. [Run Kubo as a System Service](#step-7-run-kubo-as-a-system-service)
8. [Install and Configure Nginx](#step-8-install-and-configure-nginx)
9. [Enable HTTPS with Let's Encrypt](#step-9-enable-https-with-lets-encrypt)
10. [Connect the Invoice App](#step-10-connect-the-invoice-app)
11. [Troubleshooting](#troubleshooting)

---

## Step 1: Create an Akamai (Linode) Instance

1. Go to [cloud.linode.com](https://cloud.linode.com) and log in
2. Click **Create → Linode**
3. Choose the following settings:

   | Setting | Value |
   |---|---|
   | **Distribution** | Ubuntu 22.04 LTS |
   | **Region** | Closest to your users |
   | **Plan** | Choose which fits for your usecase|
   | **Linode Label** | `ipfs-node` (or anything you like) |
   | **Root Password** | Set a strong password |

4. Click **Create Linode** and wait ~1 minute for it to boot
5. Copy the **IPv4 address** shown on the dashboard — you will need it in the next steps

---

## Step 2: Connect to the Server

From your terminal (Mac/Linux) or PowerShell (Windows):

```bash
ssh root@YOUR_SERVER_IP
```

Replace `YOUR_SERVER_IP` with the IPv4 address from step 1.

Update the system first:

```bash
apt update && apt upgrade -y
```

---

## Step 3: Open Required Ports

In the Akamai dashboard go to your Linode → **Networking → Firewall**.

If no firewall exists, click **Create Firewall** and attach it to your Linode.

Add the following **inbound rules**:

| Port | Protocol | Purpose |
|---|---|---|
| 22 | TCP | SSH |
| 80 | TCP | HTTP / nginx |
| 443 | TCP | HTTPS / nginx |
| 4001 | TCP + UDP | IPFS peer-to-peer |

> Port 5001 (Kubo RPC) does **not** need to be open publicly — nginx proxies it internally.

---

## Step 4: Set Up a DuckDNS Domain

DuckDNS gives you a free subdomain that points to your server IP.

1. Go to [duckdns.org](https://www.duckdns.org) and log in with GitHub or Google
2. Under **domains**, type a subdomain name e.g. `ipfs-meshkit` and click **add domain**
3. In the **current ip** column, paste your server's IPv4 address and click **update ip**
4. Your domain is now `ipfs-meshkit.duckdns.org` → pointing to your server

**Auto-update the IP from the server** (in case the server IP ever changes):

```bash
# Replace YOUR_TOKEN and YOUR_SUBDOMAIN with your actual values
echo "*/5 * * * * curl -s 'https://www.duckdns.org/update?domains=YOUR_SUBDOMAIN&token=YOUR_TOKEN&ip=' > /dev/null" | crontab -
```

Your token is shown on the DuckDNS dashboard at the top of the page.

**Verify DNS is working:**

```bash
ping ipfs-meshkit.duckdns.org
```

It should resolve to your server IP.

---

## Step 5: Install Kubo (IPFS)

On the server, download and install the latest Kubo binary:

```bash
wget https://dist.ipfs.tech/kubo/v0.42.0/kubo_v0.42.0_linux-amd64.tar.gz
tar -xvzf kubo_v0.42.0_linux-amd64.tar.gz
cd kubo
sudo bash install.sh
```

Verify the installation:

```bash
ipfs version
```

Should print something like `ipfs version 0.42.0`.

---

## Step 6: Configure Kubo(method 1)

Initialize the IPFS node:

```bash
ipfs init
```

Allow the RPC API to accept connections from all interfaces (required for nginx to proxy it):

```bash
ipfs config Addresses.API /ip4/0.0.0.0/tcp/5001
```

Allow the gateway to listen on all interfaces:

```bash
ipfs config Addresses.Gateway /ip4/0.0.0.0/tcp/8080
```

Enable CORS so the app can make requests to the API:

```bash
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Origin '["*"]'
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Methods '["PUT", "POST", "GET"]'
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Headers '["Authorization", "Content-Type"]'
```

Test that the daemon starts correctly:

```bash
ipfs daemon
```

You should see `Daemon is ready`. Press `Ctrl+C` to stop it — we will set it up as a service next.

---

## Step 6: Configure Kubo (method 2nd)

Clone this repo 

```bash
git clone https://github.com/anurag-p6/kubo-deployment
```

```bash
./start.sh
```

Otherwise just copy `Dockerfile` and `start.sh`. Run the script

## Step 7: Run Kubo as a System Service

Create a systemd service so Kubo starts automatically on boot:

```bash
sudo tee /etc/systemd/system/ipfs.service > /dev/null <<EOF
[Unit]
Description=IPFS Kubo Daemon
After=network.target

[Service]
ExecStart=/usr/local/bin/ipfs daemon
Restart=on-failure
RestartSec=5
User=root
Environment=IPFS_PATH=/root/.ipfs

[Install]
WantedBy=multi-user.target
EOF
```

Enable and start it:

```bash
sudo systemctl daemon-reload
sudo systemctl enable ipfs
sudo systemctl start ipfs
```

Check it is running:

```bash
sudo systemctl status ipfs
```

You should see `active (running)`. Verify the API is reachable locally:

```bash
curl -X POST http://127.0.0.1:5001/api/v0/id
```

Should return your node's peer ID and addresses.

---

## Step 8: Install and Configure Nginx

Install nginx:

```bash
sudo apt install nginx -y
```

Create the proxy config for your domain:

```bash
sudo nano /etc/nginx/sites-available/ipfs
```

Paste the following (replace `ipfs-meshkit.duckdns.org` with your actual subdomain):

```nginx
server {
    listen 80;
    server_name ipfs-meshkit.duckdns.org;

    # Kubo RPC API — upload, retrieve, pin
    location /api/ {
        proxy_pass http://127.0.0.1:5001/api/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;

        add_header Access-Control-Allow-Origin "*" always;
        add_header Access-Control-Allow-Methods "GET, POST, OPTIONS" always;
        add_header Access-Control-Allow-Headers "Authorization, Content-Type" always;

        if ($request_method = OPTIONS) {
            return 204;
        }

        client_max_body_size 50M;
        proxy_read_timeout 120s;
    }

    # IPFS Gateway — retrieve files via /ipfs/<cid>
    location /ipfs/ {
        proxy_pass http://127.0.0.1:8080/ipfs/;
        proxy_set_header Host $host;
        add_header Access-Control-Allow-Origin "*" always;
        proxy_read_timeout 120s;
    }
}
```

Enable the site and reload nginx:

```bash
sudo ln -s /etc/nginx/sites-available/ipfs /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

Verify the proxy is working end-to-end:

```bash
curl -X POST http://ipfs-meshkit.duckdns.org/api/v0/id
```

Should return your node info. A `405` response also means it is working (Kubo rejects GET — the app uses POST).

---

## Step 9: Enable HTTPS with Let's Encrypt

Install Certbot:

```bash
sudo apt install certbot python3-certbot-nginx -y
```

Get and install the SSL certificate:

```bash
sudo certbot --nginx -d ipfs-meshkit.duckdns.org
```

Certbot will ask for your email address and automatically update your nginx config to serve HTTPS.

Reload nginx:

```bash
sudo systemctl reload nginx
```

Verify HTTPS works:

```bash
curl -X POST https://ipfs-meshkit.duckdns.org/api/v0/id
```

> Certbot sets up automatic renewal. Your certificate will renew every 90 days without any manual steps.

To add multiple domains to the same certificate:

```bash
sudo certbot --nginx -d ipfs-meshkit.duckdns.org -d ipfs.yourdomain.com
```

---
