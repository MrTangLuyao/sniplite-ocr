param([string]$Name = '*')
$ErrorActionPreference = 'Stop'
$assets = Join-Path $PSScriptRoot 'assets'
$manifest = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'models.json') | ConvertFrom-Json
$models = @($manifest | Where-Object { $Name -eq '*' -or $_.name -eq $Name })
if (!$models.Count) { throw "Unknown resource $Name" }
New-Item -ItemType Directory -Force -Path $assets | Out-Null
function Test-OcrAsset([string]$Path, $Model) {
    (Test-Path -LiteralPath $Path -PathType Leaf) -and
        (Get-Item -LiteralPath $Path).Length -eq $Model.length -and
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $Model.hash
}
foreach ($model in $models) {
    if ($model.name -notmatch '^[A-Za-z0-9_-]+\.(zip|onnx)$' -or $model.url -notmatch '^https://') {
        throw 'Invalid asset metadata'
    }
    $file = Join-Path $assets $model.name
    if (!(Test-OcrAsset $file $model)) {
        if (Test-Path -LiteralPath $file) { throw "Unexpected existing file $file" }
        $temp = Join-Path $assets ((New-Guid).ToString() + '.part')
        try {
            Invoke-WebRequest -Uri $model.url -OutFile $temp
            if (!(Test-OcrAsset $temp $model)) { throw "Invalid download $file" }
            Move-Item -LiteralPath $temp -Destination $file
        } finally {
            if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
        }
    }
    Write-Output "Verified $($model.name)"
}
