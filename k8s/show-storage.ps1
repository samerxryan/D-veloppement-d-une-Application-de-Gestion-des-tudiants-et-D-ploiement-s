$Host.UI.RawUI.WindowTitle = 'Kubernetes student-3tier - pvc, configmaps, secret'
Write-Host 'PS> kubectl get pvc,cm,secret -n student-3tier' -ForegroundColor Green
kubectl get pvc,cm,secret -n student-3tier
Write-Host ''
Write-Host 'PS> ' -NoNewline -ForegroundColor Green
