# ============================================================================
# L3 - OpenStack Verify & Rollback
# Guarante end-to-end 3-tier communication and provide safe recovery steps.
# ============================================================================

# ---------------------------------------------------------------------------
# VÉRIFICATION ÉTAPE PAR ÉTAPE
# ---------------------------------------------------------------------------

# 1. CONNECTIVITÉ RÉSEAU & SÉCURITÉ GROUPE
# -------------------------------------------------------
echo "=== 1. Vérification des Security Groups ==="
# Vérifier que le Floating IP est bien attaché à la Frontend
openstack floating ip show <FRONTEND_FLOATING_IP>

# Vérifier les règles entrantes de chaque SG
echo "--- sg-frontend règles ---"
openstack security group rule list sg-frontend --format value --column "Remote CIDR" --column "Direction" --column "Port"
echo "--- sg-backend règles ---"
openstack security group rule list sg-backend --format value --column "Remote CIDR" --column "Direction" --column "Port"
echo "--- sg-db règles ---"
openstack security group rule list sg-db --format value --column "Remote CIDR" --column "Direction" --column "Port"

# 2. PING & HTTP DE BASE
# -------------------------------------------------------
echo "=== 2. Connectivité de base ==="
ping -c 3 <FRONTEND_PRIVATE_IP> && echo "✓ Frontend joignable" || echo "✗ Frontend introuvable"
ping -c 3 <BACKEND_PRIVATE_IP> && echo "✓ Backend joignable" || echo "✗ Backend introuvable"
ping -c 3 <DB_PRIVATE_IP> && echo "✓ Database joignable" || echo "✗ Database introuvable"

# 3. SANTÉ DE L'API (via Frontend proxy)
# -------------------------------------------------------
echo "=== 3. Santé de l'API (via Nginx proxy) ==="
curl -i http://<FRONTEND_FLOATING_IP>/api/health
# Expected body: {"database":"connected","status":"ok"}
# Expected headers: Access-Control-Allow-Origin: http://<FRONTEND_FLOATING_IP>

# 4. SANTÉ DE L'API (directe, si CORS configuré)
# -------------------------------------------------------
echo "=== 4. Santé de l'API (directe) ==="
curl -i http://<BACKEND_PRIVATE_IP>:5000/api/health
# Expected: même réponse que ci-dessus

# 5. VÉRIFICATION BASE DE DONNÉES
# -------------------------------------------------------
echo "=== 5. Vérification PostgreSQL ==="
PGPASSWORD=<DB_PASSWORD> psql -h <DB_PRIVATE_IP> -U sms_user -d students_db -c "SELECT count(*) FROM students;"
# Doit retourner 3 (ou le nombre actuel d'étudiants)

PGPASSWORD=<DB_PASSWORD> psql -h <DB_PRIVATE_IP> -U sms_user -d students_db \
    -c "SELECT id, registration_number, last_name, first_name, specialty FROM students ORDER BY id;"
# Doit retourner 3 lignes : ING-2026-001, ING-2026-002, ING-2026-003

# 6. TEST DEPUIS LE NAVIGATEUR (hôte)
# -------------------------------------------------------
echo "=== 6. Vérification navigateur ==="
echo "Ouvrir http://<FRONTEND_FLOATING_IP>/"
echo "• Badge « Connected » doit s'afficher"
echo "• 3 étudiants doivent être listés"
echo "• Onglet DevTools → Réseau : requêtes GET /api/students et /api/health"
echo "• Onglet DevTools → Console : aucune erreur rouge (CORS, 502, 500)"

# ---------------------------------------------------------------------------
# ROLLBACK / RÉCOVERSTEP
# ---------------------------------------------------------------------------

# ROLLBACK 1 – Redémarrage des services (le plus doux)
# -------------------------------------------------------
echo ">>> ROLLBACK 1 – Redémarrage des services"
systemctl restart student-api
systemctl restart sms-backend  # si nom de service différent
systemctl restart postgresql
systemctl reload nginx
echo "   → Tous les services redémarrés proprement."

# ROLLBACK 2 – Restauration de la configuration de sauvegarde
# -------------------------------------------------------
echo ">>> ROLLBACK 2 – Restauration de la configuration"
# Sauvegardes typiques à avoir préparées à l'avance :
#   • /etc/postgresql/<PGVER>/main/pg_hba.conf.backup
#   • /etc/nginx/sites-available/sms.conf.backup
#   • /opt/sms/backend/.env.backup
#
# Exemple de restauration PostgreSQL :
#   cp /etc/postgresql/<PGVER>/main/pg_hba.conf.backup \
#      /etc/postgresql/<PGVER>/main/pg_hba.conf
#   systemctl restart postgresql
#
# Exemple de restauration Nginx :
#   cp /etc/nginx/sites-available/sms.conf.backup \
#      /etc/nginx/sites-available/sms
#   nginx -t && systemctl reload nginx
#
# Exemple de restauration .env backend :
#   cp /opt/sms/backend/.env.backup /opt/sms/backend/.env
#   systemctl restart student-api

# ROLLBACK 3 – Snapshots / Récupération d'instance
# -------------------------------------------------------
echo ">>> ROLLBACK 3 – Snapshots / Instance recovery"
# Si des snapshots ont été pris avant la modification :
#   • openstack snapshot create sms-db-snapshot --description "Avant config changement"
#   • openstack snapshot list
#
# Pour restaurer une instance à partir d'un snapshot (OpenStack) :
#   • openstack server create --snapshot <snapshot-name> <instance-name> --flavor <flavor> --image <image>
#   • Cela recrée l'instance avec la configuration du moment du snapshot.
#
# Note : cette opération remplace l'instance courante – avoir une image "propre"
# en amont est la meilleure pratique avant d'effectuer des changements de sécurité.

# ROLLBACK 4 – Rollback réseau (Security Groups)
# -------------------------------------------------------
echo ">>> ROLLBACK 4 – Rolback Security Groups"
# Rétablir les règles d'origine (exemple) :
#   openstack security group rule add sg-db tcp 5432 0.0.0.0/0  (déconseillé !)
#   openstack security group rule remove sg-db tcp 5432 <BACKEND_PRIVATE_IP>/32
# N'OUVRIR JAMAIS le port 5432 sur 0.0.0.0/0 en production – ceci annulerait
# l'isolation database décidée dans la section security-and-network.md.

# ---------------------------------------------------------------------------
# OUTILS D'AIDE / COMMANDES COURANTES
# ---------------------------------------------------------------------------
# Voir les logs des services :
#   journalctl -u student-api -f
#   journalctl -u postgresql -f
#   journalctl -u nginx -f

# Vérifier les open ports sur chaque VM (depuis l'hôte admin) :
#   nmap -p 22,80,5000,5432 <IP>

# Test de connectivité complète (un liner) :
#   curl -s http://<FRONTEND_FLOATING_IP>/api/health \
#       && PGPASSWORD=<DB_PASSWORD> psql -h <DB_PRIVATE_IP> -U sms_user -d students_db -c 'SELECT 1;'

# ---------------------------------------------------------------------------
# FIN DU DOCUMENT
# ---------------------------------------------------------------------------