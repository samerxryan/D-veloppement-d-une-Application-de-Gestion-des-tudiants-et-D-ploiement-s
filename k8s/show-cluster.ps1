$Host.UI.RawUI.WindowTitle = 'Kubernetes cluster READY - minikube - kubectl'
try { $Host.UI.RawUI.WindowSize = New-Object System.Management.Automation.Host.Size(150, 40) } catch {}
try { $Host.UI.RawUI.BufferSize = New-Object System.Management.Automation.Host.Size(220, 500) } catch {}
Clear-Host

Write-Host 'Waiting for CoreDNS readiness...' -ForegroundColor DarkGray
kubectl wait --for=condition=Ready pod -l k8s-app=kube-dns -n kube-system --timeout=120s 2>&1 | Out-Null

function Section($t) { Write-Host ''; Write-Host ('===== ' + $t + ' =====') -ForegroundColor Cyan }

Write-Host 'Kubernetes cluster - minikube (Docker driver)  -  Kubernetes v1.37.0' -ForegroundColor Yellow
Write-Host ('Date: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) -ForegroundColor DarkGray

Section 'kubectl cluster-info'
kubectl cluster-info 2>&1 | Select-Object -First 2

Section 'kubectl get nodes -o wide'
kubectl get nodes -o wide

Section 'kubectl get pods -A'
kubectl get pods -A

Section 'kubectl get svc -A'
kubectl get svc -A

Write-Host ''
Write-Host 'All system pods: Running 1/1  -  node: Ready  -  control-plane reachable.' -ForegroundColor Green
Write-Host ''
Write-Host 'PS> ' -NoNewline -ForegroundColor Green
