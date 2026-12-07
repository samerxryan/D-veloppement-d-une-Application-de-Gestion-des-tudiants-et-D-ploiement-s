# University Student Management System — 3-Tier Cloud Project

## Overview
A decoupled 3-Tier web application built for the **Cloud Infrastructure & Technologies** module. It manages university students (CRUD operations + filtering by specialty) and is engineered to run identically across **Windows 11**, **VirtualBox/VMware VMs**, **OpenStack**, and **Kubernetes**.

## Tech Stack
- **Frontend (Tier 1)**: HTML5, CSS3, Vanilla JavaScript (served via Nginx in production)
- **Backend (Tier 2)**: Python 3, Flask, Flask-CORS, Psycopg2
- **Database (Tier 3)**: PostgreSQL

## Features
- Add a student (`registration_number`, `last_name`, `first_name`, `specialty`)
- View all students
- Filter students by specialty
- Edit student details
- Delete a student

## Quick Start (Local)
1. Run `database/init.sql` on your PostgreSQL instance (`students_db`).
2. Configure `backend/.env` from `backend/.env.example` and start Flask (`python app.py`).
3. Configure `frontend/js/config.js` and open `frontend/index.html` via local HTTP server.