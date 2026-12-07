# Livrable 4 — Docker & Kubernetes : captures

Captures réelles prises sur la machine (`Windows 11 Pro`, `Docker Desktop 29.9.3`,
`minikube v1.39.0` / `Kubernetes v1.37.0`).

| Fichier | Type | Ce qu'elle prouve |
|---------|------|-------------------|
| `01-dockerfiles-frontend-backend.png` | Rendu fidèle | Contenu de `backend/Dockerfile`, `frontend/Dockerfile`, `frontend/nginx.conf`. |
| `02-docker-build-images.png` | Rendu fidèle | Sorties réelles `docker build`, `docker images`, `minikube image ls`. |
| `03-docker-desktop-images.png` | **Capture écran réelle** | Docker Desktop → **Images** : `student-backend:v1` (212.71 MB) et `student-frontend:v1` (102.39 MB). |
| `04-kubernetes-cluster.png` | **Capture écran réelle** | Cluster `minikube` : nœud **Ready**, pods système `1/1 Running`. |
| `05-kubernetes-pods-deploy-svc.png` | **Capture écran réelle** | Namespace `student-3tier` : 5 pods `1/1 Running`, deployments `2/2` & `1/1`, services (NodePort `80:30080`). |
| `06-kubernetes-pvc-cm-secret.png` | **Capture écran réelle** | PVC `postgres-pvc` **Bound** (1Gi), ConfigMaps `app-config`/`db-init`, Secret `postgres-secret`. |
| `07-kubernetes-selfhealing.png` | **Capture écran réelle** | Suppression d'un pod backend puis recréation automatique par le Deployment (`...-ghfx9` Ready). |
| `08-live-app-kubernetes.png` | **Capture navigateur réelle** | Application live sur `http://localhost:30080` : badge **Connected**, 3 étudiants lus depuis PostgreSQL. |

Copies à la racine de `captures/` :

- `17-livrable4-dockerfiles.png`
- `18-livrable4-docker-images.png`
- `19-livrable4-docker-desktop-images.png`
- `20-livrable4-kubernetes-cluster.png`
- `21-livrable4-k8s-pods-services.png`
- `22-livrable4-k8s-pvc-secret.png`
- `23-livrable4-live-app.png`
- `24-livrable4-k8s-selfhealing.png`

> Les captures `03` à `06` sont de vraies copies d'écran système (pixels des
> fenêtres). Les captures `01` et `02` sont des rendus fidèles du contenu réel ;
> une capture native du terminal reste possible avec `Win + Shift + S`.
