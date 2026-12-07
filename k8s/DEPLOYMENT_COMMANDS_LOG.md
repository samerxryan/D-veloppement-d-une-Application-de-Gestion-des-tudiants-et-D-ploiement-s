# Livrable 4 - Docker & Kubernetes Deployment - Command Log

Environment: Windows 11 Pro, Docker Desktop 29.9.3, minikube v1.39.0 (Kubernetes v1.37.0), kubectl v1.36.1

## Step 1 - Environment verification

Docker Desktop engine was stopped and minikube had no running node at the start. They were started with `minikube start --driver=docker --cpus=2 --memory=3072` (a VirtualBox VM holding 8 GB was powered off first to free RAM).

### `docker version`

```text
Client:
 Version:           29.9.3
 API version:       1.56
 Go version:        go1.26.10
 Git commit:        5457199
 Built:             Tue Nov  3 21:46:10 2026
 OS/Arch:           windows/amd64
 Context:           desktop-linux

Server: Docker Desktop 4.99.0 (245822)
 Engine:
  Version:          29.9.3
  API version:      1.56 (minimum version 1.40)
  Go version:       go1.26.10
  Git commit:       70efc0e
  Built:            Tue Nov  3 21:41:42 2026
  OS/Arch:          linux/amd64
  Experimental:     false
 containerd:
  Version:          v2.4.2
  GitCommit:        b7a25261e029d68978bbf290df0a62fc819b3c51
 runc:
  Version:          1.5.2
  GitCommit:        v1.5.2-0-g29dd3dc2
 docker-init:
  Version:          0.19.0
  GitCommit:        de40ad0
```

### `kubectl version --client`

```text
Client Version: v1.36.1
Kustomize Version: v5.8.1
```

### `kubectl cluster-info`

```text
Kubernetes control plane is running at https://127.0.0.1:61231
CoreDNS is running at https://127.0.0.1:61231/api/v1/namespaces/kube-system/services/kube-dns:dns/proxy

To further debug and diagnose cluster problems, use 'kubectl cluster-info dump'.
```

### `kubectl get nodes -o wide`

```text
NAME       STATUS   ROLES           AGE   VERSION   INTERNAL-IP    EXTERNAL-IP   OS-IMAGE                         KERNEL-VERSION                              CONTAINER-RUNTIME
minikube   Ready    control-plane   69s   v1.37.0   192.168.49.2   <none>        Debian GNU/Linux 12 (bookworm)   6.18.58.1-microsoft-standard-WSL2 (amd64)   containerd://2.3.4
```

Result: Docker engine reachable, minikube node **Ready**, control plane reachable.


## Step 2 - Docker images build

Two application images are built from the existing source (no application logic changed).

- `frontend/Dockerfile` - based on `nginx:alpine`, serves the static UI and reverse-proxies `/api/` to `backend-service:5000` (single origin, no CORS).
- `backend/Dockerfile` - based on `python:3.11-slim`, installs `requirements.txt`, runs Gunicorn with 2 workers on `0.0.0.0:5000`.
- `database` - uses the official `postgres:15-alpine` image initialised with `database/init.sql` (mounted through a ConfigMap in Step 3).

### `docker build -t student-backend:v1 ./backend`

```text
#11 exporting manifest list sha256:71f1f3143d180d5b547b858b382ad4041333301b462319fffa9e5eb0808ba280 0.0s done
#11 naming to docker.io/library/student-backend:v1 done
#11 unpacking to docker.io/library/student-backend:v1 0.0s done
#11 DONE 0.3s

View build details: docker-desktop://dashboard/build/desktop-linux/desktop-linux/p8t0e2w54p2zrkcbu8qx5ejkq
```

### `docker build -t student-frontend:v1 ./frontend`

```text
#11 exporting manifest list sha256:3e8136d619077063352fe71c95e04d5ec1a99c446c86e168584d23c16c9315be 0.0s done
#11 naming to docker.io/library/student-frontend:v1 done
#11 unpacking to docker.io/library/student-frontend:v1 0.0s done
#11 DONE 0.3s

View build details: docker-desktop://dashboard/build/desktop-linux/desktop-linux/qy5on0s0x2aojn308obo3um90
```

### `docker images`

```text
IMAGE                 ID             DISK USAGE   CONTENT SIZE   EXTRA
student-backend:v1    71f1f3143d18        213MB         52.1MB        
student-frontend:v1   3e8136d61907        102MB         28.8MB
```

### `minikube image load` then `minikube image ls`

The minikube node runs containerd, so the images are loaded explicitly:

```text

docker.io/library/student-frontend:v1
docker.io/library/student-backend:v1
```

Result: `student-backend:v1` (213MB) and `student-frontend:v1` (102MB) built and present inside the cluster.



## Step 3 - Kubernetes manifests and deployment

Namespace `student-3tier` with these objects (all images `imagePullPolicy: IfNotPresent`, credentials only in the Secret):

- `namespace.yaml`, `configmap.yaml` (`app-config` + `db-init` with `init.sql`), `secret.yaml` (`postgres-secret`, random password, generated with `kubectl create secret ... --dry-run=client`)
- `postgres-pvc.yaml` (1Gi RWO), `postgres-deployment.yaml` (postgres:15-alpine), `postgres-service.yaml` (ClusterIP 5432)
- `backend-deployment.yaml` (2 replicas), `backend-service.yaml` (ClusterIP 5000)
- `frontend-deployment.yaml` (2 replicas), `frontend-service.yaml` (NodePort 30080 -> 80)

### `kubectl apply --dry-run=client -f k8s/` then `kubectl apply -f k8s/`

```text
deployment.apps/backend created
service/backend-service created
configmap/app-config created
configmap/db-init created
deployment.apps/frontend created
service/frontend-service created
namespace/student-3tier created
deployment.apps/postgres created
persistentvolumeclaim/postgres-pvc created
service/postgres-service created
secret/postgres-secret created
```

### `kubectl rollout status deployment/<name> -n student-3tier`

```text
deployment "postgres" successfully rolled out / deployment "backend" successfully rolled out / deployment "frontend" successfully rolled out
```

### `kubectl get pods -n student-3tier -o wide`

```text
NAME                        READY   STATUS    RESTARTS   AGE    IP           NODE       NOMINATED NODE   READINESS GATES
backend-54d5bb5c8d-8q9m6    1/1     Running   0          5m6s   10.244.0.4   minikube   <none>           <none>
backend-54d5bb5c8d-h4ghs    1/1     Running   0          5m6s   10.244.0.3   minikube   <none>           <none>
frontend-68dcfc6946-6mg84   1/1     Running   0          5m6s   10.244.0.5   minikube   <none>           <none>
frontend-68dcfc6946-cbswr   1/1     Running   0          5m6s   10.244.0.6   minikube   <none>           <none>
postgres-576f4bd6b9-np2mz   1/1     Running   0          5m5s   10.244.0.7   minikube   <none>           <none>
```

### `kubectl get all,pvc,cm,secret -n student-3tier`

```text
NAME                            READY   STATUS    RESTARTS   AGE
pod/backend-54d5bb5c8d-8q9m6    1/1     Running   0          5m6s
pod/backend-54d5bb5c8d-h4ghs    1/1     Running   0          5m6s
pod/frontend-68dcfc6946-6mg84   1/1     Running   0          5m6s
pod/frontend-68dcfc6946-cbswr   1/1     Running   0          5m6s
pod/postgres-576f4bd6b9-np2mz   1/1     Running   0          5m5s

NAME                       TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)        AGE
service/backend-service    ClusterIP   10.103.58.84    <none>        5000/TCP       5m6s
service/frontend-service   NodePort    10.96.83.202    <none>        80:30080/TCP   5m6s
service/postgres-service   ClusterIP   10.108.16.229   <none>        5432/TCP       5m5s

NAME                       READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/backend    2/2     2            2           5m6s
deployment.apps/frontend   2/2     2            2           5m6s
deployment.apps/postgres   1/1     1            1           5m5s

NAME                                  DESIRED   CURRENT   READY   AGE
replicaset.apps/backend-54d5bb5c8d    2         2         2       5m6s
replicaset.apps/frontend-68dcfc6946   2         2         2       5m6s
replicaset.apps/postgres-576f4bd6b9   1         1         1       5m5s

NAME                                 STATUS   VOLUME                                     CAPACITY   ACCESS MODES   STORAGECLASS   VOLUMEATTRIBUTESCLASS   AGE
persistentvolumeclaim/postgres-pvc   Bound    pvc-b47dcf7b-9bff-4029-95ed-047d61dcefea   1Gi        RWO            standard       <unset>                 5m7s

NAME                         DATA   AGE
configmap/app-config         4      5m7s
configmap/db-init            1      5m7s
configmap/kube-root-ca.crt   1      5m8s

NAME                     TYPE     DATA   AGE
secret/postgres-secret   Opaque   3      5m7s
```

### Connectivity: frontend pod -> backend-service -> PostgreSQL

```text
$ kubectl exec -n student-3tier deploy/frontend -- wget -qO- http://backend-service:5000/api/health
{"database":"connected","status":"ok"}

$ kubectl exec -n student-3tier deploy/frontend -- wget -qO- http://127.0.0.1/api/students
[{"created_at":"2026-12-07T02:52:37.539790","first_name":"Youssef","id":3,"last_name":"Gharbi","registration_number":"ING-2026-003","specialty":"Cloud Computing"},{"created_at":"2026-12-07T02:52:37.539790","first_name":"Amira","id":2,"last_name":"Trabelsi","registration_number":"ING-2026-002","specialty":"Data Security"},{"created_at":"2026-12-07T02:52:37.539790","first_name":"Hayethem","id":1,"last_name":"Hammami","registration_number":"ING-2026-001","specialty":"Cloud Computing"}]
```

Result: 5/5 pods `Running 1/1`, PVC `Bound`, backend reports database connected, `/api/students` returns the 3 seeded students through the Nginx proxy.


## Step 4 - End-to-end API, database persistence and self-healing

### Live endpoint

Access: `kubectl port-forward -n student-3tier svc/frontend-service 30080:80` then `http://localhost:30080` (the Service itself is `NodePort 30080`).

```text
$ curl http://localhost:30080/api/health
{"database":"connected","status":"ok"}
```

### Full CRUD cycle against /api/students (through the Nginx proxy)

```text
1. READ initial      -> 3 students (ING-2026-001/002/003)
2. CREATE            -> POST ING-2026-099 "Demo K8s"  => 201, id=4
3. READ filtered     -> GET /api/students?specialty=Cloud%20Computing => 3 rows incl. id=4
4. UPDATE            -> PUT /api/students/4 (first_name=Updated, specialty=Data Security) => 200
5. DELETE            -> DELETE /api/students/4 => {"message":"Student deleted successfully"}
6. READ final        -> 3 students (back to the seeded set)
```

### PostgreSQL persistence (kubectl exec into the postgres pod)

```text
$ kubectl exec -n student-3tier deploy/postgres -- psql -U sms_user -d students_db -c "SELECT ..."
 id | registration_number | last_name | first_name |    specialty    
----+---------------------+-----------+------------+-----------------
  1 | ING-2026-001        | Hammami   | Hayethem   | Cloud Computing
  2 | ING-2026-002        | Trabelsi  | Amira      | Data Security
  3 | ING-2026-003        | Gharbi    | Youssef    | Cloud Computing
(3 rows)
```

Data survived the Docker/minikube restart because it lives on the `postgres-pvc` PersistentVolumeClaim (Bound, 1Gi).

### Self-healing (delete a pod)

```text
$ kubectl delete pod backend-54d5bb5c8d-8q9m6 -n student-3tier
pod "backend-54d5bb5c8d-8q9m6" deleted from student-3tier namespace

$ kubectl get pods -n student-3tier -l app=backend -o wide   (after)
NAME                        READY   STATUS    RESTARTS        AGE   IP           NODE       NOMINATED NODE   READINESS GATES
backend-54d5bb5c8d-ghfx9    1/1     Running   0               87s   10.244.0.8   minikube   <none>           <none>
backend-54d5bb5c8d-h4ghs    1/1     Running   1 (3m41s ago)   16m   10.244.0.5   minikube   <none>           <none>
frontend-68dcfc6946-6mg84   1/1     Running   3 (2m59s ago)   16m   10.244.0.2   minikube   <none>           <none>
frontend-68dcfc6946-cbswr   1/1     Running   3 (3m1s ago)    16m   10.244.0.7   minikube   <none>           <none>
postgres-576f4bd6b9-np2mz   1/1     Running   1 (3m41s ago)   16m   10.244.0.4   minikube   <none>           <none>
```

The Deployment controller recreated a new backend pod (`...-ghfx9`) which reached `1/1 Running`; the other replica kept serving traffic, so the app stayed available.


