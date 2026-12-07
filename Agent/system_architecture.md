# System Architecture (3-Tier Decoupled Model)

### 1. High-Level Topology
```text
[ User Browser ]
       │  HTTP (Port 80 / 8080)
       ▼
┌─────────────────────────────────────────┐
│ Tier 1: Presentation Layer (Frontend)   │
│ Tech: HTML5, CSS3, Vanilla JavaScript   │
│ Server: Static / Nginx (in VM/Cloud/K8s)│
└─────────────────────────────────────────┘
       │  REST API over HTTP / JSON (Port 5000)
       ▼
┌─────────────────────────────────────────┐
│ Tier 2: Application Layer (Backend)     │
│ Tech: Python 3 + Flask + Flask-CORS     │
│ Driver: psycopg2-binary                 │
└─────────────────────────────────────────┘
       │  TCP / PostgreSQL Protocol (Port 5432)
       ▼
┌─────────────────────────────────────────┐
│ Tier 3: Data Layer (Database)           │
│ Tech: PostgreSQL 15+                    │
└─────────────────────────────────────────┘
```

### 2. Repository Structure
```text
student-management-3tier/
├── frontend/
│   ├── index.html          # Main SPA-like dashboard
│   ├── css/
│   │   └── styles.css      # Design system & layout
│   ├── js/
│   │   ├── config.js       # Externalized API_BASE_URL
│   │   └── app.js          # Fetch API calls & DOM manipulation
│   └── Dockerfile          # Nginx static server image (Phase 4)
├── backend/
│   ├── app.py              # Flask REST API entry point
│   ├── db.py               # PostgreSQL connection pool/helper
│   ├── requirements.txt    # Python dependencies
│   ├── .env.example        # Environment variables template
│   └── Dockerfile          # Python Gunicorn/Flask image (Phase 4)
├── database/
│   └── init.sql            # Schema creation & seed data
├── k8s/                    # Kubernetes manifests (Phase 4)
└── README.md
```

### 3. Cross-Environment Network Mapping
- **Local (Windows 11)**: Frontend (`127.0.0.1:5500` or file/http.server) -> Backend (`127.0.0.1:5000`) -> DB (`127.0.0.1:5432`)
- **VMs (VMware/VirtualBox)**: VM1 (`192.168.56.10:80`) -> VM2 (`192.168.56.20:5000`) -> VM3 (`192.168.56.30:5432`)
- **OpenStack**: Instance 1 (Floating IP -> Private IP) -> Instance 2 (Private IP:5000) -> Instance 3 (Private IP:5432)
- **Kubernetes**: Frontend Service (`NodePort`/`LoadBalancer`) -> Backend Service (`ClusterIP`:5000) -> DB Service (`ClusterIP`:5432)