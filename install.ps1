$ErrorActionPreference = 'Stop'
function K {
    kubectl @args
    if ($LASTEXITCODE) { throw "kubectl failed: $args" }
}
if (-not ((kind get clusters) -contains 'lab14')) {
    kind create cluster --name lab14 --wait 180s
    if ($LASTEXITCODE) { throw 'kind failed' }
}
K config use-context kind-lab14
foreach ($ns in 'argocd','dev','stage') {
    if (!(K get ns $ns --ignore-not-found -o name)) { K create ns $ns }
}
$raw = 'https://raw.githubusercontent.com'
$argo = "$raw/argoproj/argo-cd/v3.2.3/manifests"
$iu = "$raw/argoproj-labs/argocd-image-updater/v1.0.2/config"
K apply -n argocd --server-side --force-conflicts -f "$argo/install.yaml"
K apply -n argocd --server-side --force-conflicts -f "$iu/install.yaml"
foreach ($ns in 'dev','stage') {
    if (!(K -n $ns get secret pg --ignore-not-found -o name)) {
        $pw = [guid]::NewGuid().ToString('N')
        K -n $ns create secret generic pg --from-literal=POSTGRES_PASSWORD=$pw --from-literal=PGPASSWORD=$pw
    }
    K -n $ns apply -f db.yaml
    K -n $ns rollout status deploy/db --timeout=300s
}
K -n argocd rollout status deploy/argocd-server --timeout=480s
K -n argocd rollout status deploy/argocd-applicationset-controller --timeout=480s
K -n argocd rollout status statefulset/argocd-application-controller --timeout=480s
K apply -f set.yaml
if (!(Test-Path .\argocd.exe)) {
    curl.exe -fL --retry 3 https://github.com/argoproj/argo-cd/releases/download/v3.2.3/argocd-windows-amd64.exe -o argocd.exe
    if ($LASTEXITCODE) { Remove-Item argocd.exe -ErrorAction SilentlyContinue; throw 'CLI download failed' }
}
