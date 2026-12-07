# Security Checklist (Application & Infrastructure)

### 1. Application & Database Security
- [ ] **No Hardcoded Secrets**: Credentials stored exclusively in `.env` (excluded via `.gitignore`).
- [ ] **Dedicated DB User**: Create a non-superuser PostgreSQL role (`app_user`) granted privileges only on `students_db` instead of using `postgres` in production VMs/OpenStack.
- [ ] **SQL Injection Prevention**: 100% parameterized queries via `psycopg2`.
- [ ] **Input Validation**: Backend validates non-empty fields, trims whitespace, enforces max lengths, and catches duplicate `registration_number` violations cleanly.
- [ ] **CORS Restriction**: Restrict `CORS_ORIGINS` in `.env` to the known Frontend origin/IP during VM and OpenStack deployment.

### 2. Network & Infrastructure Security (VMs, OpenStack, K8s)
- [ ] **Database Isolation (Tier 3)**: PostgreSQL (`listen_addresses`) and firewall (`ufw` / OpenStack Security Group) allow TCP port `5432` **ONLY** from the Backend IP/Security Group—never exposed to the public internet.
- [ ] **Backend Restriction (Tier 2)**: Port `5000` accepts connections only from the Frontend / authorized client network.
- [ ] **Frontend Exposure (Tier 1)**: Only HTTP (`80`) and SSH (`22` for admin) open on the external/Floating IP interface.
- [ ] **Kubernetes Secrets**: Store `DB_PASSWORD` in a Kubernetes `Secret` object rather than plain `ConfigMap` or `Deployment` YAML.