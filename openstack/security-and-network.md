# L3 - OpenStack Deployment: Security & Network Topology
# ====================================================
# University Student Management System - 3-Tier Architecture
# Tier 1: Frontend (Nginx + static site + /api reverse proxy)
# Tier 2: Backend (Flask + Gunicorn + psycopg2)
# Tier 3: Database (PostgreSQL 18)
#
# This document defines the OpenStack networking, security groups,
# IP addressing, and the flow of browser traffic to the API.

# ---------------------------------------------------------------------------
# IP ADDRESSING (placeholders – replace with actual OpenStack values)
# ---------------------------------------------------------------------------
# <FRONTEND_FLOATING_IP>   -> Public IP reachable from the Internet (e.g., 203.0.113.45)
# <FRONTEND_PRIVATE_IP>    -> Private IP on the OpenStack internal network (e.g., 192.168.20.11)
# <BACKEND_PRIVATE_IP>     -> Private IP of the Backend instance (e.g., 192.168.20.21)
# <DB_PRIVATE_IP>          -> Private IP of the Database instance (e.g., 192.168.20.31)

# ---------------------------------------------------------------------------
# NETWORK TOPOLOGY (text diagram – insert into your Fiche_Projet.pdf)
# ---------------------------------------------------------------------------
# +----------------------+         +----------------------+         +----------------------+
# |       Browser       |         |   OpenStack Router   |         |   External Network   |
# |  (http://<FLOATING> )| <-----> |  (connects 3 subnets) | <-----> |  (Internet / NAT)    |
# +----------------------+         +----------------------+         +----------------------+
#           |  HTTPS on port 443 (or 80)
           v
# +----------------------+
# |  Frontend Instance   |
# |  <FRONTEND_PRIVATE_IP> |
# |  Security Group: sg-frontend |
# |  - Allow inbound HTTP (port 80) from 0.0.0.0/0 |
# |  - Allow inbound HTTPS (port 443) from 0.0.0.0/0 |
# |  - Allow inbound SSH (port 22) from your admin IP |
# |  - Allow outbound to Internet (automatic)
# +----------------------+
#           |  HTTP on port 80 (proxy + static)
           v
# +----------------------+
# |  Backend Instance    |
# |  <BACKEND_PRIVATE_IP> |
# |  Security Group: sg-backend |
# |  - Allow inbound TCP (port 5000) from <FRONTEND_PRIVATE_IP>/32 ONLY |
# |  - Allow outbound TCP (port 5432) to <DB_PRIVATE_IP>/32 ONLY |
# |  - Allow outbound SSH (port 22) from your admin IP |
# +----------------------+
#           |  TCP on port 5432
           v
# +----------------------+
# |  Database Instance   |
# |  <DB_PRIVATE_IP> |
# |  Security Group: sg-db |
# |  - Allow inbound TCP (port 5432) from <BACKEND_PRIVATE_IP>/32 ONLY |
# |  - NO inbound from 0.0.0.0/0 (database is NOT internet-facing) |
# |  - Allow outback (backups, etc.) as needed |
# +----------------------+

# ---------------------------------------------------------------------------
# SECURITY GROUPS – exact rules to create in OpenStack CLI or Horizon
# ---------------------------------------------------------------------------

# sg-frontend (Frontend VM)
# -------------------------------------------------------
# Rule  Allow Direction Port/CIDR               Comment
# ----- ----------- ----- --------------- -------
# 1     Ingress   TCP   80      0.0.0.0/0       HTTP (nginx)
# 2     Ingress   TCP   443     0.0.0.0/0       HTTPS (optional)
# 3     Ingress   TCP   22      <ADMIN_IP>/32   SSH (admin only)
# 4     Egress    All   All       0.0.0.0/0       Internet access

# sg-backend (Backend VM)
# -------------------------------------------------------
# Rule  Allow Direction Port/CIDR               Comment
# ----- ----------- ----- --------------- -------
# 1     Ingress   TCP   5000    <FRONTEND_PRIVATE_IP>/32  Nginx proxy only
# 2     Ingress   TCP   22      <ADMIN_IP>/32   SSH (admin only)
# 3     Egress    TCP   5432    <DB_PRIVATE_IP>/32   PostgreSQL access
# 4     Egress    All   All       0.0.0.0/0       Internet access (apt updates, etc.)

# sg-db (Database VM)
# -------------------------------------------------------
# Rule  Allow Direction Port/CIDR               Comment
# ----- ----------- ----- --------------- -------
# 1     Ingress   TCP   5432    <BACKEND_PRIVATE_IP>/32  Backend only – NO internet exposure
# 2     Ingress   All   All       None                (deny all by default)
# 3     Egress    All   All       0.0.0.0/0           Backups, etc.

# ---------------------------------------------------------------------------
# HOW BROWSER TRAFFIC REACHES THE API
# ---------------------------------------------------------------------------
# Two supported flows (choose one for your deployment):

# FLOW A – Nginx Reverse Proxy on Frontend (RECOMMENDED)
# -------------------------------------------------------
# 1. Browser → https://<FRONTEND_FLOATING_IP>/  (Nginx listens on port 80/443)
# 2. Nginx reads location /api/  and proxies:
#       proxy_pass http://<BACKEND_PRIVATE_IP>:5000/api/
# 3. Nginx adds headers: Host, X-Real-IP, X-Forwarded-For, X-Forwarded-Proto
# 4. Flask app receives request → gets DB data from PostgreSQL → JSON response
# 5. Browser never sees port 5000; CORS is NOT required because traffic stays
#    within the private network via the trusted proxy.
#
# FLOW B – Direct Backend Access (CORS required)
# -------------------------------------------------------
# 1. Browser → http://<BACKEND_PRIVATE_IP>:5000/api/...  (bypasses Nginx)
# 2. Flask app must have CORS_ORIGINS configured with exactly:
#       http://<FRONTEND_FLOATING_IP>   (no trailing slash)
# 3. OpenStack Security Group sg-backend must allow:
#       ufw/allow from <FRONTEND_PRIVATE_IP> to any port 5000 proto tcp
# 4. The frontend config.js must use:
       window.APP_CONFIG = { API_BASE_URL: "http://<BACKEND_PRIVATE_IP>:5000/api" };
# 5. CORS headers are added by Flask-CORS on every response.

# ---------------------------------------------------------------------------
# WHY THE DATABASE IS ISOLATED ON PORT 5432
# ---------------------------------------------------------------------------
# - The DB instance has NO floating IP and NO inbound rule allowing
#   0.0.0.0/0 → 5432.  This means the PostgreSQL engine is not reachable
#   from the open Internet.
# - The only source allowed to connect is the Backend VM's private IP
#   (<BACKEND_PRIVATE_IP>/32).  This is enforced both in:
#     • OpenStack Security Group (sg-db) – ingress rule limited to one IP
#     • PostgreSQL pg_hba.conf – host-based authentication limited to that IP
# - The Backend VM's OS (ufw + pg_hba.conf) double‑defences the access.
# - Result: even if someone guesses the floating IP, they cannot reach
#   PostgreSQL because the port is blocked at two layers (network + OS).

# ---------------------------------------------------------------------------
# NETWORK / ROUTER CHECKLIST (before first boot)
# ---------------------------------------------------------------------------
# [ ] Create a new OpenStack network (provider or self‑service) – e.g. "stu-net"
# [ ] Create three subnets:
#       • stu-frontend-subnet  (CIDR 192.168.20.0/24)  → attach to Frontend
#       • stu-backend-subnet   (CIDR 192.168.20.0/24)  → attach to Backend
#       • stu-db-subnet        (CIDR 192.168.20.0/24)  → attach to Database
#     (or use three separate /24s: 192.168.20.0/24, .21.0/24, .31.0/24)
# [ ] Create a Router stu-router connecting the three subnets to the External Net
# [ ] Reserve/Floating IP <FRONTEND_FLOATING_IP> and associate it with the Frontend port
# [ ] Assign each instance a fixed private IP at boot (via cloud‑init user‑data) or
#     via OpenStack “Set Fixed IP” action after creation.
# [ ] Create the three Security Groups (sg-frontend, sg-backend, sg-db) with the
#     rules defined above and attach them to the respective instances.
# [ ] Verify connectivity:
#       • ping <FRONTEND_PRIVATE_IP>
#       • curl http://<FRONTEND_PRIVATE_IP>/api/health
#       • PGPASSWORD=... psql -h <BACKEND_PRIVATE_IP> -U sms_user -d students_db -c 'SELECT 1;'

# ---------------------------------------------------------------------------
# END OF DOCUMENT
# ---------------------------------------------------------------------------