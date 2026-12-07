# Master Prompt for AI Coding Agent

Act as a Senior Full-Stack & Cloud Solutions Engineer. Read all attached project specification files carefully (`PRD.md`, `ARCHITECTURE.md`, `AGENT_RULES.md`, `DESIGN_SYSTEM.md`, `SECURITY_CHECKLIST.md`, `API_SPEC.md`, `DATABASE_SCHEMA.md`, `TEST_PLAN.md`, `DEPLOY_GUIDE.md`, and `README.md`).

Your task is to generate the complete, production-ready codebase for Phase 1 (Local Windows 11 development) while ensuring full compatibility for Phase 2 (3 VMs), Phase 3 (OpenStack), and Phase 4 (Docker & Kubernetes).

### Mandatory Directory Structure (Strict 3-Tier Separation)
You MUST organize the entire project strictly into three separate root directories so each tier can later be deployed independently onto separate Virtual Machines, OpenStack instances, and Kubernetes pods:
- `frontend/` — All Frontend files (HTML, CSS, JavaScript)
- `backend/` — All Backend API files (Python Flask, dependencies, environment config)
- `database/` — All Database initialization scripts and SQL files

Generate the exact folder structure and full working code inside these three directories:

1. **Inside `database/`**:
   - `database/init.sql` (table creation, index, and sample seed rows).

2. **Inside `backend/`**:
   - `backend/requirements.txt` (`flask`, `flask-cors`, `psycopg2-binary`, `python-dotenv`, `gunicorn`).
   - `backend/.env.example` (with `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `FLASK_PORT`, `CORS_ORIGINS`).
   - `backend/db.py` (clean PostgreSQL connection helper with error handling).
   - `backend/app.py` (implementing all endpoints in `API_SPEC.md` with parameterized SQL queries, input validation, proper HTTP status codes, and CORS).

3. **Inside `frontend/`**:
   - `frontend/js/config.js` (externalized `API_BASE_URL`).
   - `frontend/index.html` (clean semantic HTML implementing the header, health status badge, specialty filter, search bar, add/edit student form, and students table).
   - `frontend/css/styles.css` (implementing all CSS variables, responsive table, buttons, and toast notifications from `DESIGN_SYSTEM.md`).
   - `frontend/js/app.js` (clean modular Vanilla JS handling API health check, CRUD operations, specialty filtering, error handling, and toast feedback).

### Strictly Follow Every Constraint in `AGENT_RULES.md`:
* Keep `frontend/`, `backend/`, and `database/` completely decoupled—never mix backend Python files with frontend HTML/CSS/JS files.
* No Jinja2 / `render_template`.
* No hardcoded IPs or DB credentials in source files.
* Provide clear step-by-step commands to run and test each tier (`database`, `backend`, and `frontend`) on Windows 11 PowerShell once all files are created.