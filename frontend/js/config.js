// ============================================================================
// Tier 1 - Frontend runtime configuration
//
// This is the ONLY place where the backend address is defined. Change this
// single line when moving between environments (no code changes needed):
//
//   Phase 1 (local Windows):  http://localhost:5000/api
//   Phase 2 (3 VMs):          http://192.168.56.20:5000/api
//   Phase 3 (OpenStack):      http://<backend-floating-ip>:5000/api
//   Phase 4 (Kubernetes):     http://<backend-service>:5000/api (or "/api"
//                             behind an Nginx reverse proxy)
// ============================================================================
window.APP_CONFIG = { API_BASE_URL: "http://localhost:5000/api" };
