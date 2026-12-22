git fetch origin main
if ($LASTEXITCODE) { throw 'git fetch failed' }
$sha = git rev-parse FETCH_HEAD
$start = [datetimeoffset]::Parse((git show -s --format=%cI $sha))
foreach ($ns in 'dev','stage') {
    $s = (kubectl -n argocd get application lab14-$ns -o json | ConvertFrom-Json).status
    $op = $s.operationState
    if ($op.syncResult.revision -ne $sha -or $op.phase -ne 'Succeeded' -or $s.sync.status -ne 'Synced') { throw "$ns not synced to $sha" }
    $end = [datetimeoffset]$op.finishedAt
    "$ns  $($sha.Substring(0,7))  commit -> synced: $([math]::Round(($end-$start).TotalSeconds)) s"
}
