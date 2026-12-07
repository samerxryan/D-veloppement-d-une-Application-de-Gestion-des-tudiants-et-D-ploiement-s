$Host.UI.RawUI.WindowTitle = 'Kubernetes student-3tier - pods, deployments, services'
Write-Host 'PS> kubectl get pods,deploy,svc -n student-3tier' -ForegroundColor Green
kubectl get pods,deploy,svc -n student-3tier
Write-Host ''
Write-Host 'PS> ' -NoNewline -ForegroundColor Green
