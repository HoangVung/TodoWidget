# Được nạp bởi ReminderWidget.ps1. Phần lưu trữ không cần WPF.
$script:TaskStoreReady = $false
$script:TaskStoreText = $null

function Read-TaskText {
    # Phân biệt chưa có tệp với lỗi đọc, quyền truy cập hoặc UTF-8 hỏng.
    try {
        return [System.IO.File]::ReadAllText($TasksPath, [System.Text.UTF8Encoding]::new($false, $true))
    } catch [System.IO.FileNotFoundException] {
        return $null
    }
}

function ConvertFrom-TaskText ($Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) {
        throw "Tệp công việc trống. Danh sách trống hợp lệ phải là []."
    }

    # Bọc giá trị để PowerShell không bung mảng 0 hoặc 1 phần tử trên pipeline.
    $envelope = ConvertFrom-Json -InputObject ('{"rows":' + $Text + '}') -ErrorAction Stop
    if (@($envelope.PSObject.Properties).Count -ne 1 -or $null -eq $envelope.rows) {
        throw "Danh sách công việc không hợp lệ."
    }
    $seen = @{}
    foreach ($item in @($envelope.rows)) {
        if ($item -isnot [PSCustomObject] -or
            ($item.id -isnot [int] -and $item.id -isnot [long]) -or
            $item.text -isnot [string] -or $item.done -isnot [bool] -or
            $seen.ContainsKey([string]$item.id)) {
            throw "Dữ liệu công việc thiếu trường, sai kiểu hoặc trùng mã."
        }
        $seen[[string]$item.id] = $true
        $item
    }
}

function Load-Tasks {
    $script:TaskStoreReady = $false
    $text = Read-TaskText
    $items = @()
    if ($null -ne $text) {
        # Phiên bản cũ ghi một đối tượng JSON nếu chỉ có một công việc.
        $items = @(ConvertFrom-TaskText $text)
    }
    $script:TaskStoreText = $text
    $script:TaskStoreReady = $true
    $items
}

function Save-Tasks ($Tasks) {
    if (-not $script:TaskStoreReady) {
        throw "Chưa đọc được danh sách hợp lệ. Không ghi đè tệp."
    }
    $temp = "$TasksPath.$([Guid]::NewGuid().ToString('N')).tmp"
    try {
        if ($null -eq $Tasks) { throw "Thiếu danh sách công việc." }
        $json = ConvertTo-Json -InputObject @($Tasks) -Depth 10 -ErrorAction Stop
        # Chỉ thay tệp sau khi đã kiểm tra và ghi xong tệp tạm cùng thư mục.
        $null = @(ConvertFrom-TaskText $json)
        [System.IO.File]::WriteAllText($temp, $json, [System.Text.UTF8Encoding]::new($true))
        $current = Read-TaskText
        if (-not [object]::Equals($current, $script:TaskStoreText)) {
            throw "Tệp công việc đã thay đổi bên ngoài ứng dụng."
        }
        if ($null -eq $current) {
            [System.IO.File]::Move($temp, $TasksPath)
        } else {
            [System.IO.File]::Replace($temp, $TasksPath, "$TasksPath.bak")
        }
        $script:TaskStoreText = $json
    } catch {
        $script:TaskStoreReady = $false
        throw
    } finally {
        if ([System.IO.File]::Exists($temp)) { [System.IO.File]::Delete($temp) }
    }
}
