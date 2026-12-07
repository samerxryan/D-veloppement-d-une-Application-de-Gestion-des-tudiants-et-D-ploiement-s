# Product Requirements Document (PRD)
## Project: University Student Management System (3-Tier Cloud Architecture)

### 1. Purpose & Context
Build a lightweight, decoupled **3-Tier Web Application** for managing university students as part of the *Cloud Infrastructure & Technologies* module (3rd Year Engineering — Cloud Computing & Data Security).
The core business logic and codebase must remain identical across four progressive infrastructure milestones:
1. Local Development (Windows 11)
2. Virtualized Infrastructure (3 separate VMs: VMware Workstation / VirtualBox)
3. Private Cloud Infrastructure (3 OpenStack Instances + Security Groups + Floating IP)
4. Containerized Orchestration (Docker + Kubernetes Cluster)

### 2. Core Functional Requirements (CRUD + Filtering)
The application must allow university administrators/staff to perform the following operations:
- **Create Student**: Add a new student with `first_name` (prénom), `last_name` (nom), `registration_number` (numéro d'inscription - unique), and `specialty` (spécialité).
- **Read All Students**: Display the complete list of registered students in a structured table.
- **Filter by Specialty**: Query and view students filtered by a specific `specialty` (both via backend query parameter and frontend UI filter).
- **Update Student**: Edit existing student information (`first_name`, `last_name`, `registration_number`, `specialty`).
- **Delete Student**: Remove a student record with confirmation.

### 3. Non-Functional Requirements
- **Strict 3-Tier Separation**: Zero direct database calls from the frontend; zero server-side HTML template rendering (Jinja2) in the backend. Frontend communicates strictly via REST JSON APIs.
- **Environment-Driven Configuration**: All network endpoints (API URL) and database credentials (`DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`) must be externalized via environment variables / config files so the app can migrate across VMs, OpenStack, and Kubernetes without modifying source code.
- **Portability & Lightweight Footprint**: Minimal dependencies suitable for low-resource VMs and containers.