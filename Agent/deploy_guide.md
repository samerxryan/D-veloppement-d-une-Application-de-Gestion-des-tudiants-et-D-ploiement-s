# Multi-Environment Deployment & Rollback Guide

### Phase 1: Local Windows 11 (Development)
1. **Database**: Create `students_db` in PostgreSQL and execute `database/init.sql`.
2. **Backend**:
   ```powershell
   cd backend
   python -m venv venv
   .\venv\Scripts\Activate
   pip install -r requirements.txt
   copy .env.example .env
   python app.py
   ```
3. **Frontend**: Set `API_BASE_URL` to `http://127.0.0.1:5000/api` in `frontend/js/config.js` and serve `/frontend` (e.g., `python -m http.server 8080`).

### Phase 2: VirtualBox / VMware (3 Separate VMs)
- **Network**: Configure Host-Only + NAT on all 3 Ubuntu Server VMs with static IPs (`192.168.56.10`, `.20`, `.30`).
- **VM3 (DB)**: Install PostgreSQL, edit `postgresql.conf` (`listen_addresses = '*'`) and `pg_hba.conf` (`host all all 192.168.56.20/32 md5`), run `init.sql`.
- **VM2 (Backend)**: Copy `/backend`, configure `.env` (`DB_HOST=192.168.56.30`), run Flask/Gunicorn on `0.0.0.0:5000`.
- **VM1 (Frontend)**: Install `nginx`, copy `/frontend` to `/var/www/html`, update `config.js` (`API_BASE_URL: "http://192.168.56.20:5000/api"`).

### Phase 3: OpenStack (3 Instances)
- Launch 3 Ubuntu instances (`frontend-vm`, `backend-vm`, `db-vm`).
- Configure **Security Groups**:
  - `sg-db`: Allow TCP `5432` from `sg-backend`.
  - `sg-backend`: Allow TCP `5000` from `sg-frontend` / client CIDR.
  - `sg-frontend`: Allow TCP `80` and `22` from `0.0.0.0/0`.
- Attach a **Floating IP** to `frontend-vm` (and `backend-vm` if browser calls backend directly, or configure Nginx reverse proxy `/api` -> `backend-private-ip:5000` so only one Floating IP is needed).

### Phase 4: Docker & Kubernetes
- Build & push images (`frontend:v1`, `backend:v1`), use official `postgres:15-alpine`.
- Apply Kubernetes manifests (`Secret`, `ConfigMap`, `PersistentVolumeClaim`, `Deployments`, `Services`).
- **Rollback Strategy**:
  - VMs/OpenStack: Keep backup of previous `/var/www/html` and `.env` + `pg_dump` snapshot.
  - Kubernetes: `kubectl rollout undo deployment/backend-deployment` and `kubectl rollout undo deployment/frontend-deployment`.