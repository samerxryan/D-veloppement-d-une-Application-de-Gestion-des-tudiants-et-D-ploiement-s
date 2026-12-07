# University Student Management System — 3-Tier Cloud Project

A decoupled 3-tier web application for managing university students (CRUD +
filtering by specialty). The same codebase runs across **Windows 11**,
**VirtualBox/VMware VMs**, **OpenStack**, and **Docker/Kubernetes** without
changing application logic.

## Architecture

```text
Browser
  │  HTTP (8080 locally, 80 in production)
  ▼
Tier 1 — frontend/   HTML5 + CSS3 + Vanilla JavaScript (Nginx in production)
  │  REST JSON over HTTP (5000)
  ▼
Tier 2 — backend/    Python 3 + Flask + Flask-CORS + psycopg2
  │  PostgreSQL protocol (5432)
  ▼
Tier 3 — database/   PostgreSQL 15+
```

Each tier is fully independent and can be copied to its own VM, OpenStack
instance, or Kubernetes pod.

## Repository structure

```text
StudentMangmentSystem/
├── frontend/                 # Tier 1 — deploy with Nginx / any static server
│   ├── index.html
│   ├── css/styles.css
│   └── js/
│       ├── config.js         # Externalized API_BASE_URL (the only place)
│       └── app.js            # Health check, CRUD, filters, toasts
├── backend/                  # Tier 2 — deploy with Gunicorn on Linux
│   ├── app.py                # JSON-only REST API (no server-side templates)
│   ├── db.py                 # PostgreSQL connection helper
│   ├── requirements.txt
│   └── .env.example          # DB_*, FLASK_PORT, CORS_ORIGINS
├── database/                 # Tier 3 — PostgreSQL
│   └── init.sql              # Table + index + seed rows
├── Agent/                    # Project specifications
└── README.md
```

## Prerequisites

- **Python 3.10+** (`python --version`)
- **PostgreSQL 15+** with `psql` available
- **PowerShell** (Windows 11)
- A modern browser

---

## Phase 1 — Local Windows 11 setup

Run each tier in its own PowerShell window.

### 1) Database (Tier 3)

Create the database once, then execute the initialization script:

```powershell
# From the project root
psql -U postgres -h localhost -c "CREATE DATABASE students_db;"
psql -U postgres -h localhost -d students_db -f .\database\init.sql
```

If `psql` is not recognized, use the full path (adjust the version number):

```powershell
& "C:\Program Files\PostgreSQL\15\bin\psql.exe" -U postgres -h localhost -d students_db -f .\database\init.sql
```

Verify the seed data:

```powershell
psql -U postgres -h localhost -d students_db -c "SELECT id, registration_number, last_name, first_name, specialty FROM students ORDER BY id;"
```

Expected: 3 seeded students (`ING-2026-001` … `ING-2026-003`).

### 2) Backend (Tier 2)

```powershell
cd .\backend
python -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
notepad .env
```

In `.env`, set at minimum:

```dotenv
DB_HOST=localhost
DB_PORT=5432
DB_NAME=students_db
DB_USER=postgres
DB_PASSWORD=<your PostgreSQL password>
FLASK_PORT=5000
CORS_ORIGINS=http://localhost:8080,http://127.0.0.1:8080
```

Start the API:

```powershell
python app.py
```

If PowerShell blocks venv activation:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\venv\Scripts\Activate.ps1
```

Quick API checks (new PowerShell window):

```powershell
Invoke-RestMethod -Uri http://localhost:5000/api/health | ConvertTo-Json
Invoke-RestMethod -Uri http://localhost:5000/api/students | ConvertTo-Json -Depth 5
Invoke-RestMethod -Uri "http://localhost:5000/api/students?specialty=Cloud%20Computing" | ConvertTo-Json -Depth 5
Invoke-RestMethod -Uri http://localhost:5000/api/specialties | ConvertTo-Json
```

Create / update / delete examples:

```powershell
$body = @{
  registration_number = "ING-2026-004"
  last_name           = "Ben Ali"
  first_name          = "Sami"
  specialty           = "Data Security"
} | ConvertTo-Json
Invoke-RestMethod -Uri http://localhost:5000/api/students -Method Post `
  -ContentType "application/json" -Body $body | ConvertTo-Json

$update = @{
  registration_number = "ING-2026-004"
  last_name           = "Ben Ali"
  first_name          = "Sami"
  specialty           = "Cloud Computing"
} | ConvertTo-Json
Invoke-RestMethod -Uri http://localhost:5000/api/students/4 -Method Put `
  -ContentType "application/json" -Body $update | ConvertTo-Json

Invoke-RestMethod -Uri http://localhost:5000/api/students/4 -Method Delete | ConvertTo-Json
```

> Duplicate `registration_number` returns **409 Conflict**; unknown IDs return
> **404 Not Found**; invalid payloads return **400 Bad Request**.

### 3) Frontend (Tier 1)

```powershell
cd .\frontend
python -m http.server 8080
```

Open <http://localhost:8080>.

`frontend/js/config.js` already points to `http://localhost:5000/api`. If you
change `FLASK_PORT` or `CORS_ORIGINS`, update this file and `.env` to match.

### 4) End-to-end verification

1. Header badge shows **Connected**.
2. `+ Ajouter un étudiant` creates a row (also visible in `psql`).
3. Specialty dropdown filters through the API (`?specialty=...`).
4. Search filters by name or registration number.
5. `Modifier` updates a record; refresh confirms persistence.
6. `Supprimer` asks for confirmation, then removes the row.

---

## Test plan mapping

| ID    | Action                     | Endpoint                                   | Expected                     |
| :---- | :------------------------- | :----------------------------------------- | :--------------------------- |
| T-01  | Health check               | `GET /api/health`                          | `200`, `database: connected` |
| T-02  | Create valid student       | `POST /api/students`                       | `201 Created`                |
| T-03  | Create duplicate number    | `POST /api/students`                       | `409 Conflict`               |
| T-04  | Fetch all students         | `GET /api/students`                        | `200`, JSON array            |
| T-05  | Filter by specialty        | `GET /api/students?specialty=Cloud%20Computing` | Matching rows only      |
| T-06  | Update student             | `PUT /api/students/<id>`                   | `200`, fields persisted      |
| T-07  | Delete student             | `DELETE /api/students/<id>`                | `200`, row removed           |

---

## Moving to Phase 2 / 3 / 4 (no code changes)

Only configuration changes are required:

| Tier      | What to change                                                                 |
| :-------- | :----------------------------------------------------------------------------- |
| Frontend  | `frontend/js/config.js` → `API_BASE_URL` (backend VM / Floating IP / K8s Service) |
| Backend   | `backend/.env` → `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `CORS_ORIGINS` |
| Database  | Run `database/init.sql` on the DB VM; allow `5432` only from the backend host  |

Production backend command (Linux / containers — Gunicorn does not run on Windows):

```bash
gunicorn --bind 0.0.0.0:5000 --workers 2 app:app
```

Frontend on Nginx: copy the contents of `frontend/` to `/var/www/html`.

### Optional production hardening (dedicated DB role)

```sql
CREATE ROLE app_user LOGIN PASSWORD '<strong-password>';
GRANT CONNECT ON DATABASE students_db TO app_user;
GRANT USAGE ON SCHEMA public TO app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_user;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_user;
```

Then set `DB_USER=app_user` and `DB_PASSWORD=<strong-password>` in `backend/.env`.

---

## Security notes

- **No secrets in source**: DB credentials live only in `backend/.env`, which is
  git-ignored. `frontend/js/config.js` is the only place holding the API URL.
- **SQL injection prevention**: every query uses `%s` parameters; no string
  concatenation or f-strings build SQL.
- **Validation**: backend trims input, rejects empty/oversized fields, and maps
  duplicate registration numbers to `409`.
- **CORS**: restrict `CORS_ORIGINS` to the real frontend origin in each phase.
- **Database isolation**: never expose port `5432` to the internet.

## Troubleshooting

| Symptom                                   | Fix                                                                 |
| :---------------------------------------- | :------------------------------------------------------------------ |
| `psql` not recognized                     | Add `C:\Program Files\PostgreSQL\<ver>\bin` to `PATH`, or use full path |
| `Activate.ps1 cannot be loaded`           | `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`        |
| Badge shows **Disconnected**              | Start `python app.py`; verify `.env`; open `/api/health` directly    |
| Windows Firewall prompt on first run      | Allow Python on private networks so the browser can reach port 5000  |
| CORS error in DevTools                    | Add the exact frontend origin to `CORS_ORIGINS` and restart Flask   |
| `password authentication failed`          | Fix `DB_PASSWORD` / `DB_USER` in `backend/.env`                     |
| Port 5000 already in use                  | `netstat -ano | findstr :5000`, then stop the PID or change `FLASK_PORT` |
| `ModuleNotFoundError: flask`              | Activate the venv and run `pip install -r requirements.txt`         |
| Table empty after seeding                 | Run `database/init.sql` against `students_db`, not the default DB   |
