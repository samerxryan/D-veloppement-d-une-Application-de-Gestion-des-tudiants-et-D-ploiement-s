# AI Agent Development Rules & Guardrails

### MUST DO (Strict Compliance)
1. **Strict 3-Tier Separation**: Build the frontend as pure static files (`HTML`, `CSS`, `Vanilla JS`) inside `/frontend` and the backend as a pure REST JSON API (`Python Flask`) inside `/backend`.
2. **Externalized Configuration**:
   - In `/frontend/js/config.js`, define `window.APP_CONFIG = { API_BASE_URL: "http://localhost:5000/api" };` so IP addresses can be swapped easily during VM/OpenStack/K8s deployments.
   - In `/backend`, load all DB settings from `.env` using `python-dotenv` (`DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `FLASK_PORT`, `CORS_ORIGINS`).
3. **Parameterized SQL Queries**: Always use `psycopg2` parameterized queries (`%s`) to prevent SQL injection.
4. **CORS Enabled**: Configure `Flask-CORS` properly so cross-origin requests from separate VM IPs or ports succeed without browser blocking.
5. **Graceful Error Handling**: Return consistent JSON error payloads (`{"error": "message"}`) with proper HTTP status codes (`400`, `404`, `409`, `500`).
6. **Clean, Readable Code**: Add concise comments explaining DB connections, API routes, and fetch calls so the developer can defend every line during the oral presentation.

### NEVER DO (Prohibited Patterns)
1. **NEVER** use Flask `render_template()` or Jinja2 templates. Frontend and backend must be independently deployable on separate servers.
2. **NEVER** hardcode `localhost`, `127.0.0.1`, or database passwords inside `app.py` or `app.js`.
3. **NEVER** use string concatenation or f-strings to build SQL queries.
4. **NEVER** use SQLite as a fallback; the backend must target PostgreSQL directly.
5. **NEVER** add heavy frontend frameworks (React, Angular, Vue, Bootstrap CDN) unless strictly needed—keep it zero-build Vanilla HTML/CSS/JS for instant deployment on Nginx.