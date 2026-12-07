# Déploiement 3-Tier sur 3 machines virtuelles

Chaque tier tourne sur sa propre VM Ubuntu Server :

| VM | Rôle | IP (Host-Only) | Logiciel | Port exposé |
|----|------|----------------|----------|-------------|
| VM1 | Frontend | `192.168.56.10` | Nginx (statique) | `80` |
| VM2 | Backend | `192.168.56.20` | Python + Gunicorn | `5000` |
| VM3 | Base de données | `192.168.56.30` | PostgreSQL | `5432` |

Flux : **Navigateur → VM1 (Nginx) → VM2 (Gunicorn/Flask) → VM3 (PostgreSQL)**.

> Les fichiers de config prêts à l'emploi sont dans ce dossier :
> `backend/sms-backend.service`, `backend/.env.vm.example`,
> `frontend/sms.conf`, `database/pg_hba.append`, `netplan/90-sms-static.yaml`.

---

## 0. Créer et préparer les 3 VMs

### Hyperviseur (VirtualBox / VMware / Hyper-V)

Créez **3 VMs Ubuntu Server 24.04 LTS** (1 vCPU, 1–2 Go RAM, 15 Go disque).

Pour chaque VM, configurez **2 cartes réseau** :

1. **NAT** — accès Internet (paquets `apt`).
2. **Host-Only** — réseau privé `192.168.56.0/24` entre les 3 VMs (et l'hôte).

> VirtualBox : `Fichier → Outils → Gestionnaire de réseau hôte` pour créer
> `vboxnet0` en `192.168.56.1/24`, puis ajoutez un adaptateur « Host-Only »
> à chaque VM.

### IP statiques (netplan)

Sur chaque VM, trouvez le nom de l'interface Host-Only :

```bash
ip -br a
```

Copiez `netplan/90-sms-static.yaml` dans `/etc/netplan/`, adaptez l'interface
et l'adresse (`.10`, `.20`, `.30`), puis appliquez :

```bash
sudo chmod 600 /etc/netplan/90-sms-static.yaml
sudo netplan apply
```

Vérifiez que les VMs se voient :

```bash
ping -c 3 192.168.56.20
ping -c 3 192.168.56.30
```

### Préparation commune

Sur les 3 VMs :

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl git ufw
```

Ajoutez une entrée `hosts` (facultatif mais pratique) sur chaque VM :

```bash
sudo tee -a /etc/hosts >/dev/null <<'EOF'
192.168.56.10  frontend
192.168.56.20  backend
192.168.56.30  database
EOF
```

---

## 1. VM3 — Base de données (`192.168.56.30`)

### 1.1 Installer PostgreSQL

```bash
sudo apt install -y postgresql postgresql-contrib
sudo systemctl enable --now postgresql
```

### 1.2 Écouter sur le réseau privé

```bash
PGVER=$(ls /etc/postgresql | head -n1)
echo "Version PostgreSQL : $PGVER"

sudo sed -i "s/^#\?listen_addresses.*/listen_addresses = '*'/" \
  /etc/postgresql/$PGVER/main/postgresql.conf
```

### 1.3 Autoriser uniquement le backend

Ajoutez la ligne du fichier `database/pg_hba.append` à la **fin** de
`/etc/postgresql/$PGVER/main/pg_hba.conf` **avant** les lignes `host all all` :

```conf
host    students_db    sms_user    192.168.56.20/32    scram-sha-256
```

Puis :

```bash
sudo systemctl restart postgresql
```

### 1.4 Créer le rôle et la base

```bash
sudo -u postgres psql -c "CREATE ROLE sms_user LOGIN PASSWORD 'Sms_Db_2026!';"
sudo -u postgres psql -c "CREATE DATABASE students_db OWNER sms_user;"
```

> Remplacez `Sms_Db_2026!` par un mot de passe fort (sans espace ni `#`).

### 1.5 Charger le schéma et les données

Copiez `database/init.sql` sur la VM3, puis exécutez-le **en tant que
`sms_user`** (pour qu'il possède les tables) :

```bash
PGPASSWORD='Sms_Db_2026!' psql -h 127.0.0.1 -U sms_user -d students_db -f ~/init.sql
```

Vérification :

```bash
PGPASSWORD='Sms_Db_2026!' psql -h 127.0.0.1 -U sms_user -d students_db \
  -c "SELECT id, registration_number, last_name, first_name, specialty FROM students ORDER BY id;"
```

Attendu : 3 lignes (ING-2026-001/002/003).

### 1.6 Pare-feu

```bash
sudo ufw allow 22/tcp
sudo ufw allow from 192.168.56.20 to any port 5432 proto tcp
sudo ufw enable
sudo ufw status
```

> **Ne jamais** ouvrir `5432` à `0.0.0.0/0`.

---

## 2. VM2 — Backend (`192.168.56.20`)

### 2.1 Paquets

```bash
sudo apt install -y python3 python3-venv python3-pip
```

### 2.2 Copier le code

```bash
sudo mkdir -p /opt/sms
sudo cp -r ~/backend /opt/sms/backend
cd /opt/sms/backend
```

### 2.3 Environnement Python

```bash
sudo python3 -m venv venv
sudo ./venv/bin/pip install --upgrade pip
sudo ./venv/bin/pip install -r requirements.txt
```

### 2.4 Configurer `.env`

```bash
sudo cp ~/deploy/backend/.env.vm.example /opt/sms/backend/.env
sudo nano /opt/sms/backend/.env
```

Contenu attendu :

```env
DB_HOST=192.168.56.30
DB_PORT=5432
DB_NAME=students_db
DB_USER=sms_user
DB_PASSWORD=Sms_Db_2026!
FLASK_PORT=5000
FLASK_DEBUG=false
CORS_ORIGINS=http://192.168.56.10
```

### 2.5 Service systemd (Gunicorn)

```bash
sudo cp ~/deploy/backend/sms-backend.service /etc/systemd/system/
sudo chown -R www-data:www-data /opt/sms/backend
sudo chmod 600 /opt/sms/backend/.env
sudo systemctl daemon-reload
sudo systemctl enable --now sms-backend
sudo systemctl status sms-backend --no-pager
```

Test local :

```bash
curl http://127.0.0.1:5000/api/health
# {"database":"connected","status":"ok"}
```

En cas d'erreur :

```bash
sudo journalctl -u sms-backend -n 50 --no-pager
```

### 2.6 Pare-feu

```bash
sudo ufw allow 22/tcp
sudo ufw allow from 192.168.56.10 to any port 5000 proto tcp
sudo ufw enable
```

> Pour tester depuis l'hôte, ajoutez temporairement
> `sudo ufw allow from 192.168.56.0/24 to any port 5000 proto tcp`.

---

## 3. VM1 — Frontend (`192.168.56.10`)

### 3.1 Nginx

```bash
sudo apt install -y nginx
sudo mkdir -p /var/www/sms
sudo cp -r ~/frontend/* /var/www/sms/
sudo chown -R www-data:www-data /var/www/sms
```

### 3.2 Pointer l'API vers le backend

Deux options.

**Option A — reverse proxy (recommandée, pas de CORS) :**

```js
// /var/www/sms/js/config.js
window.APP_CONFIG = { API_BASE_URL: "/api" };
```

Le navigateur appelle `http://192.168.56.10/api/...`, et Nginx transfère
vers `http://192.168.56.20:5000/api/...`.

**Option B — appel direct (CORS nécessaire) :**

```js
window.APP_CONFIG = { API_BASE_URL: "http://192.168.56.20:5000/api" };
```

Dans ce cas, `CORS_ORIGINS` du backend doit valoir exactement
`http://192.168.56.10` (sans slash final), et le pare-feu VM2 doit autoriser
`5000` depuis `192.168.56.10`.

### 3.3 Site Nginx

```bash
sudo cp ~/deploy/frontend/sms.conf /etc/nginx/sites-available/sms
sudo ln -sf /etc/nginx/sites-available/sms /etc/nginx/sites-enabled/sms
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx
```

### 3.4 Pare-feu

```bash
sudo ufw allow 22/tcp
sudo ufw allow 80/tcp
sudo ufw enable
```

---

## 4. Vérification de bout en bout

Depuis la VM1 :

```bash
curl http://192.168.56.10/api/health        # option A (proxy)
# ou
curl http://192.168.56.20:5000/api/health   # option B (direct)
```

Attendu :

```json
{"database":"connected","status":"ok"}
```

Depuis la VM2, test de la base :

```bash
PGPASSWORD='Sms_Db_2026!' psql -h 192.168.56.30 -U sms_user -d students_db \
  -c "SELECT count(*) FROM students;"
```

Depuis votre navigateur (hôte) : ouvrez **http://192.168.56.10**

- badge **Connected** ;
- 3 étudiants ;
- ajout / modification / suppression fonctionnent.

Depuis pgAdmin (hôte) : ajoutez un serveur
`192.168.56.30:5432`, utilisateur `sms_user`, mot de passe `Sms_Db_2026!`,
base `students_db`.

---

## 5. Transfert des fichiers depuis Windows

Depuis PowerShell, à la racine du projet :

```powershell
# Backend vers VM2
scp -r .\backend sms@192.168.56.20:~/

# Frontend + deploy vers VM1
scp -r .\frontend sms@192.168.56.10:~/
scp -r .\deploy   sms@192.168.56.10:~/

# Schéma SQL + config vers VM3
scp .\database\init.sql sms@192.168.56.30:~/
scp -r .\deploy sms@192.168.56.30:~/
```

> Remplacez `sms` par votre utilisateur Ubuntu. Si `scp` n'est pas reconnu,
> installez OpenSSH Client (fonctionnalité Windows) ou utilisez WinSCP.
> Les fichiers `.py`, `.js`, `.sql`, `.conf` ne sont pas sensibles aux fins de
> ligne Windows. Pour un script `.sh`, lancez `dos2unix` si besoin.

---

## 6. Sécurité et exploitation

- **Réseau** : `5432` accessible uniquement depuis la VM2 ; `5000` uniquement
  depuis la VM1 ; seul `80` (ou `443`) est public.
- **Mots de passe** : mot de passe DB fort, `scram-sha-256` (pas `md5`).
- **`.env`** : `chmod 600`, propriétaire `www-data`, jamais commité.
- **HTTPS** : ajoutez un nom de domaine puis `certbot --nginx`
  (ou un certificat auto-signé pour un lab).
- **Gunicorn** : ne jamais exposer le serveur de développement Flask.
- **Sauvegardes** :
  ```bash
  pg_dump -h 192.168.56.30 -U sms_user students_db > backup_$(date +%F).sql
  ```
- **Rollback** : snapshots VirtualBox/VMware avant chaque mise à jour,
  et conservez l'ancien `/var/www/sms` + `.env`.

---

## 7. Dépannage rapide

| Symptôme | Cause probable | Correctif |
|----------|----------------|-----------|
| `Connection refused` sur 5432 | `listen_addresses` ou pare-feu | Vérifier `postgresql.conf`, `pg_hba.conf`, `ufw` |
| `password authentication failed` | mauvais mot de passe / `pg_hba` | Recréer le rôle, vérifier la ligne `host` |
| Badge **Disconnected** | backend injoignable | `systemctl status sms-backend`, `journalctl` |
| Erreur CORS | `CORS_ORIGINS` incorrect | Mettre l'origine exacte, sans `/` final |
| `502 Bad Gateway` (Nginx) | backend arrêté / mauvaise IP | Vérifier `proxy_pass` et le service |
| `ModuleNotFoundError` | venv non utilisé | Lancer via `/opt/sms/backend/venv/bin/...` |
| Page blanche | mauvais `root` Nginx | Vérifier `/var/www/sms/index.html` |

---

## 8. Résumé des seules modifications de code

Aucun code applicatif n'est à réécrire. Trois réglages suffisent :

1. `frontend/js/config.js` → `API_BASE_URL` (ou `"/api"` avec proxy).
2. `backend/.env` → `DB_HOST=192.168.56.30` + identifiants DB.
3. `backend/.env` → `CORS_ORIGINS` (seulement en appel direct).

Tout le reste (app.py, db.py, app.js) fonctionne tel quel.
