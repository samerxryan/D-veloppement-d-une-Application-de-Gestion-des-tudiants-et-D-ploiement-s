$Host.UI.RawUI.WindowTitle = 'Kubernetes self-healing - delete backend pod'
Write-Host 'PS> kubectl get pods -n student-3tier -l app=backend -o wide' -ForegroundColor Green
kubectl get pods -n student-3tier -l app=backend -o wide
$pod = (kubectl get pods -n student-3tier -l app=backend -o jsonpath='{.items[0].metadata.name}')
Write-Host ''
Write-Host "PS> kubectl delete pod $pod -n student-3tier" -ForegroundColor Yellow
kubectl delete pod $pod -n student-3tier
Write-Host ''
Write-Host 'Waiting for the Deployment controller to recreate the pod...' -ForegroundColor DarkGray
kubectl wait --for=condition=Ready pod -l app=backend -n student-3tier --timeout=120s
Write-Host ''
Write-Host 'PS> kubectl get pods -n student-3tier -l app=backend -o wide   (after)' -ForegroundColor Green
kubectl get pods -n student-3tier -l app=backend -o wide
Write-Host ''
Write-Host 'PS> ' -NoNewline -ForegroundColor Green
