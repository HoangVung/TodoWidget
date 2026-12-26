# Windows PowerShell 5.1 hoặc PowerShell 7. Không khởi động WPF.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root "TaskStore.ps1")
$dir = Join-Path ([System.IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString("N"))
[void][IO.Directory]::CreateDirectory($dir)
$TasksPath = Join-Path $dir "tasks.json"
$one = [PSCustomObject]@{ id = 1; text = "Đọc báo"; done = $false }
$two = [PSCustomObject]@{ id = 2; text = "Gửi thư"; done = $true }
$script:checks = 0

function Assert-TaskTest ($Pass, $Label) {
    if (-not $Pass) { throw $Label }
    $script:checks++
}

function Assert-TaskFailure ($Action, $Label) {
    $failed = $false
    try { & $Action } catch { $failed = $true }
    Assert-TaskTest $failed $Label
}

try {
    Assert-TaskTest (@(Load-Tasks).Count -eq 0) "Missing file"
    Save-Tasks @()
    Assert-TaskTest ([IO.File]::ReadAllText($TasksPath).Trim() -eq "[]") "Empty array"
    Save-Tasks @($one)
    Assert-TaskTest ([IO.File]::ReadAllText($TasksPath).Trim().StartsWith("[")) "Single array"
    Assert-TaskTest ([IO.File]::ReadAllText("$TasksPath.bak").Trim() -eq "[]") "Backup empty list"
    $tasks = @(Load-Tasks)
    Assert-TaskTest ($tasks.Count -eq 1 -and $tasks[0].text -ceq $one.text) "Vietnamese text"
    Save-Tasks @($two, $one)
    Assert-TaskTest (@(Load-Tasks).Count -eq 2) "Multiple items"
    $previous = @(ConvertFrom-TaskText ([IO.File]::ReadAllText("$TasksPath.bak")))
    Assert-TaskTest ($previous.Count -eq 1 -and $previous[0].id -eq 1) "Backup rotation"

    [IO.File]::WriteAllText($TasksPath, (ConvertTo-Json -InputObject $two))
    $legacy = @(Load-Tasks)
    Assert-TaskTest ($legacy.Count -eq 1 -and $legacy[0].done) "Legacy single object"
    Save-Tasks $legacy
    Assert-TaskTest ([IO.File]::ReadAllText($TasksPath).Trim().StartsWith("[")) "Upgrade on save"
    Save-Tasks @($legacy | Where-Object { $_.id -ne 2 })
    Assert-TaskTest (@(Load-Tasks).Count -eq 0) "Delete last item"

    $lastBackup = [IO.File]::ReadAllText("$TasksPath.bak")
    [IO.File]::WriteAllText($TasksPath, "broken")
    Assert-TaskFailure { Save-Tasks @($two) } "Reject external changes"
    Assert-TaskTest ([IO.File]::ReadAllText($TasksPath) -eq "broken") "Preserve damaged file"
    foreach ($bad in @("", "{", "null", "[null]", "42", "{}", '[{"id":1}]', '[{"id":1,"text":"a","done":false},{"id":1,"text":"b","done":false}]')) {
        [IO.File]::WriteAllText($TasksPath, $bad)
        Assert-TaskFailure { Load-Tasks } "Reject malformed file"
        Assert-TaskFailure { Save-Tasks @($one) } "Disable writes after failure"
        Assert-TaskTest ([IO.File]::ReadAllText($TasksPath) -ceq $bad) "Preserve original bytes"
    }
    Assert-TaskTest ([IO.File]::ReadAllText("$TasksPath.bak") -ceq $lastBackup) "Preserve backup"
    # Cố ý chặn đường dẫn sao lưu trên một tệp thử khác để File.Replace thất bại.
    $TasksPath = Join-Path $dir "blocked.json"
    $null = @(Load-Tasks)
    Save-Tasks @($one)
    $source = [IO.File]::ReadAllText($TasksPath)
    [void][IO.Directory]::CreateDirectory("$TasksPath.bak")
    Assert-TaskFailure { Save-Tasks @($two) } "Cannot replace backup"
    Assert-TaskTest ([IO.File]::ReadAllText($TasksPath) -ceq $source) "Failed replace keeps original"
    Assert-TaskFailure { Save-Tasks @() } "Further writes blocked after failure"
    Assert-TaskTest (@(Get-ChildItem -LiteralPath $dir -Filter "*.tmp").Count -eq 0) "Clean temporary files"
    Write-Output "$script:checks checks passed"
} finally {
    [IO.Directory]::Delete($dir, $true)
}
