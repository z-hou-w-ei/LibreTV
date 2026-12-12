# LibreTV Tray Launcher
# 托盘常驻：启动服务 -> 托盘图标（打开 / 复制手机地址 / 设置-开机自启 / 重启 / 日志 / 退出）
# 看门狗：服务挂掉自动拉起；托盘退出时停止服务
# 依赖：PowerShell 5.1 + WinForms（系统自带）
param(
    [ValidateSet('On', 'Off', 'Query')]
    [string]$AutoStart,
    [switch]$Stop,
    [switch]$Status
)

$ErrorActionPreference = 'Stop'

$AppDir = $PSScriptRoot
if (-not $AppDir) { $AppDir = Split-Path -Parent $MyInvocation.MyCommand.Definition }

$Port      = 8080
$Url       = "http://localhost:$Port"
$LogFile   = Join-Path $AppDir 'server.log'
$ErrFile   = Join-Path $AppDir 'server.log.err'
$TrayLog   = Join-Path $AppDir 'tray.log'
$IconPath  = Join-Path $AppDir 'public\favicon.ico'
$RunKey    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$RunName   = 'LibreTV'
$TrayBat   = Join-Path $AppDir 'LibreTV-Tray.bat'

function Write-TrayLog([string]$msg) {
    try {
        $line = '[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
        Add-Content -LiteralPath $TrayLog -Value $line -Encoding UTF8
    } catch { }
}

function Get-LanIP {
    try {
        $cfg = Get-NetIPConfiguration | Where-Object {
            $_.IPv4Address -and $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up'
        } | Select-Object -First 1
        if ($cfg) { return $cfg.IPv4Address.IPAddress }
    } catch { }
    return '127.0.0.1'
}

function Get-LanUrl { return ('http://{0}:{1}' -f (Get-LanIP), $Port) }

# ---------- 开机自启（HKCU，无需管理员） ----------
function Test-AutoStart {
    $v = (Get-ItemProperty -Path $RunKey -ErrorAction SilentlyContinue).$RunName
    return [bool]$v
}

function Set-AutoStart([bool]$enable) {
    if ($enable) {
        if (-not (Test-Path -LiteralPath $RunKey)) { New-Item -Path $RunKey -Force | Out-Null }
        $cmd = '"' + $TrayBat + '"'
        New-ItemProperty -Path $RunKey -Name $RunName -Value $cmd -PropertyType String -Force | Out-Null
        Write-TrayLog ('已开启开机自动启动: ' + $cmd)
    } else {
        Remove-ItemProperty -Path $RunKey -Name $RunName -ErrorAction SilentlyContinue
        Write-TrayLog '已关闭开机自动启动'
    }
}

# ---------- 服务管理 ----------
function Get-ServicePidOnPort {
    $c = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    if ($c) { return [int](($c | Select-Object -First 1).OwningProcess) }
    return 0
}

function Start-LibreTVService([int]$TimeoutSec = 120) {
    $node = Join-Path $AppDir 'node.exe'
    if (-not (Test-Path -LiteralPath $node)) { $node = $null }
    if (-not $node) {
        $sysNode = Join-Path $env:ProgramFiles 'nodejs\node.exe'
        if (Test-Path -LiteralPath $sysNode) { $node = $sysNode }
    }
    if (-not $node) {
        $cmd = Get-Command node -ErrorAction SilentlyContinue
        if ($cmd) { $node = $cmd.Source }
    }
    if (-not $node) {
        Write-TrayLog '未找到 node.exe（安装目录内和 PATH 中都没有）'
        return $false
    }
    Write-TrayLog ('启动服务: ' + $node)
    Start-Process -FilePath $node `
        -ArgumentList 'node_modules\next\dist\bin\next', 'start', '-p', "$Port" `
        -WorkingDirectory $AppDir `
        -WindowStyle Hidden `
        -RedirectStandardOutput $LogFile `
        -RedirectStandardError $ErrFile | Out-Null
    for ($i = 0; $i -lt $TimeoutSec; $i++) {
        Start-Sleep -Seconds 1
        try {
            $r = Invoke-WebRequest -Uri "$Url/api/status" -TimeoutSec 3 -UseBasicParsing
            if ($r.StatusCode -eq 200) { Write-TrayLog '服务就绪'; return $true }
        } catch { }
    }
    Write-TrayLog '服务启动超时，检查 server.log.err'
    return $false
}

function Stop-LibreTVService {
    $p = Get-ServicePidOnPort
    if ($p -gt 0) {
        Stop-Process -Id $p -Force -ErrorAction SilentlyContinue
        Write-TrayLog ('已停止服务 PID=' + $p)
    }
}

function Stop-TrayInstances {
    $found = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*tray-LibreTV.ps1*' -and $_.ProcessId -ne $PID })
    foreach ($f in $found) {
        Stop-Process -Id $f.ProcessId -Force -ErrorAction SilentlyContinue
        Write-TrayLog ('已结束托盘进程 PID=' + $f.ProcessId)
    }
    return $found.Count
}

# ---------- 命令行模式（不开托盘） ----------
if ($AutoStart) {
    switch ($AutoStart) {
        'On'    { Set-AutoStart $true;  Write-Output 'AutoStart=On' }
        'Off'   { Set-AutoStart $false; Write-Output 'AutoStart=Off' }
        'Query' {
            if (Test-AutoStart) { Write-Output 'AutoStart=On' } else { Write-Output 'AutoStart=Off' }
        }
    }
    exit 0
}

if ($Status) {
    $p = Get-ServicePidOnPort
    $auto = if (Test-AutoStart) { 'On' } else { 'Off' }
    Write-Output ('Port8080=' + $p + '  AutoStart=' + $auto + '  LanUrl=' + (Get-LanUrl))
    exit 0
}

if ($Stop) {
    $n = Stop-TrayInstances
    Start-Sleep -Milliseconds 500
    Stop-LibreTVService
    Write-Output ('Stopped  TrayKilled=' + $n)
    exit 0
}

# ---------- 单实例 ----------
$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\LibreTVTray', [ref]$created)
if (-not $created) {
    Write-TrayLog '已有托盘实例在运行，本次启动退出'
    exit 0
}

# ---------- 托盘 ----------
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:running = $true

$ni = New-Object System.Windows.Forms.NotifyIcon
try {
    if (Test-Path -LiteralPath $IconPath) {
        $ni.Icon = New-Object System.Drawing.Icon($IconPath)
    } else {
        $ni.Icon = [System.Drawing.SystemIcons]::Application
    }
} catch {
    $ni.Icon = [System.Drawing.SystemIcons]::Application
}
$ni.Text = 'LibreTV（双击打开）'
$ni.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip

$miOpen = New-Object System.Windows.Forms.ToolStripMenuItem('打开 LibreTV')
$miCopy = New-Object System.Windows.Forms.ToolStripMenuItem('复制手机访问地址')
$sep1   = New-Object System.Windows.Forms.ToolStripSeparator

$miSet  = New-Object System.Windows.Forms.ToolStripMenuItem('设置')
$miAuto = New-Object System.Windows.Forms.ToolStripMenuItem('开机自动启动')
$miAuto.CheckOnClick = $true
try { $miAuto.Checked = Test-AutoStart } catch { $miAuto.Checked = $false }
$miSet.DropDownItems.Add($miAuto) | Out-Null

$miRestart = New-Object System.Windows.Forms.ToolStripMenuItem('重启服务')
$miLog     = New-Object System.Windows.Forms.ToolStripMenuItem('查看运行日志')
$sep2      = New-Object System.Windows.Forms.ToolStripSeparator
$miExit    = New-Object System.Windows.Forms.ToolStripMenuItem('退出（停止服务）')

$menu.Items.Add($miOpen) | Out-Null
$menu.Items.Add($miCopy) | Out-Null
$menu.Items.Add($sep1) | Out-Null
$menu.Items.Add($miSet) | Out-Null
$menu.Items.Add($miRestart) | Out-Null
$menu.Items.Add($miLog) | Out-Null
$menu.Items.Add($sep2) | Out-Null
$menu.Items.Add($miExit) | Out-Null

$ni.ContextMenuStrip = $menu

$miOpen.add_Click({
    Start-Process $script:Url
})
$ni.add_DoubleClick({
    Start-Process $script:Url
})

$miCopy.add_Click({
    $lan = Get-LanUrl
    try { Set-Clipboard -Value $lan } catch { }
    $script:ni.ShowBalloonTip(3000, '已复制手机地址', $lan, [System.Windows.Forms.ToolTipIcon]::Info)
})

$miAuto.add_Click({
    try {
        Set-AutoStart ([bool]$script:miAuto.Checked)
        $state = if ($script:miAuto.Checked) { '已开启开机自动启动' } else { '已关闭开机自动启动' }
        $script:ni.ShowBalloonTip(3000, $state, '设置已保存（当前用户，无需管理员）', [System.Windows.Forms.ToolTipIcon]::Info)
    } catch {
        Write-TrayLog ('设置开机自启失败: ' + $_.Exception.Message)
        $script:ni.ShowBalloonTip(4000, '设置失败', $_.Exception.Message, [System.Windows.Forms.ToolTipIcon]::Warning)
    }
})

$miRestart.add_Click({
    Stop-LibreTVService
    Start-Sleep -Seconds 2
    $ok = Start-LibreTVService -TimeoutSec 90
    if ($ok) {
        $script:ni.ShowBalloonTip(3000, '服务已重启', 'LibreTV 已恢复运行', [System.Windows.Forms.ToolTipIcon]::Info)
    } else {
        $script:ni.ShowBalloonTip(4000, '重启失败', '请查看 server.log.err', [System.Windows.Forms.ToolTipIcon]::Error)
    }
})

$miLog.add_Click({
    if (Test-Path -LiteralPath $LogFile) {
        Start-Process notepad.exe -ArgumentList ('"' + $LogFile + '"')
    } else {
        $script:ni.ShowBalloonTip(3000, '暂无日志', '还没有生成 server.log', [System.Windows.Forms.ToolTipIcon]::Info)
    }
})

$miExit.add_Click({
    $script:running = $false
})

# ---------- 先确认服务 ----------
$spid = Get-ServicePidOnPort
if ($spid -gt 0) {
    Write-TrayLog ('接管已在运行的服务 PID=' + $spid)
} else {
    $ok = Start-LibreTVService
    if (-not $ok) {
        $ni.Visible = $false
        $ni.Dispose()
        $script:running = $false
        exit 1
    }
}

# ---------- 启动提示 ----------
$lanUrl = Get-LanUrl
Write-TrayLog ('托盘已启动，LAN=' + $lanUrl)
$ni.ShowBalloonTip(6000, 'LibreTV 已在后台运行', ("本机：" + $Url + "`n手机（同一 Wi-Fi）：" + $lanUrl), [System.Windows.Forms.ToolTipIcon]::Info)

# ---------- 消息循环 + 看门狗 ----------
$lastCheck = Get-Date
$failCount = 0
while ($script:running) {
    [System.Windows.Forms.Application]::DoEvents()
    Start-Sleep -Milliseconds 200

    if (((Get-Date) - $lastCheck).TotalSeconds -ge 10) {
        $lastCheck = Get-Date
        if ((Get-ServicePidOnPort) -eq 0) {
            Write-TrayLog '检测到 8080 未监听，尝试自动重启'
            if (Start-LibreTVService -TimeoutSec 60) {
                $failCount = 0
            } else {
                $failCount++
                if ($failCount -eq 3) {
                    $script:ni.ShowBalloonTip(5000, '服务连续启动失败', '请检查 server.log.err', [System.Windows.Forms.ToolTipIcon]::Error)
                }
            }
        }
    }
}

# ---------- 退出清理 ----------
$ni.Visible = $false
$ni.Dispose()
Stop-LibreTVService
Write-TrayLog '托盘退出'
exit 0