param(
    [string]$Mode = "Server",
    [string]$ServerIP = "",
    [int]$Port = 8888
)

function Ok($m)   { Write-Host "[OK]     $m" -ForegroundColor Green }
function Bad($m)  { Write-Host "[LOI]    $m" -ForegroundColor Red }
function Warn($m) { Write-Host "[CHU Y]  $m" -ForegroundColor Yellow }
function Info($m) { Write-Host "         $m" }

function Get-LanAddresses {
    Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' }
}

function Test-VirtualAdapter([string]$alias) {
    return ($alias -match 'vEthernet|VMware|VirtualBox|WSL|Hyper-V|Loopback|Bluetooth')
}

function Test-SameSubnet([string]$a, [string]$b, [int]$prefix) {
    $x = [System.Net.IPAddress]::Parse($a).GetAddressBytes()
    $y = [System.Net.IPAddress]::Parse($b).GetAddressBytes()
    $nx = [long]$x[0] * 16777216 + [long]$x[1] * 65536 + [long]$x[2] * 256 + [long]$x[3]
    $ny = [long]$y[0] * 16777216 + [long]$y[1] * 65536 + [long]$y[2] * 256 + [long]$y[3]
    $mask = [long](4294967296 - [math]::Pow(2, 32 - $prefix))
    return ((($nx -band $mask) -eq ($ny -band $mask)))
}

# Doc cong tu config.ini cua Server neu co (mac dinh 8888)
$cfg = Join-Path $PSScriptRoot "..\..\code\WhiteboardServer\config.ini"
if (Test-Path $cfg) {
    $line = Get-Content $cfg | Where-Object { $_ -match '^\s*PORT\s*=' } | Select-Object -First 1
    if ($line -and ($line -replace '^\s*PORT\s*=\s*', '') -match '^\d+$') {
        $Port = [int]($line -replace '^\s*PORT\s*=\s*', '')
    }
}

if ($Mode -eq "Server") {
    Write-Host ""
    Write-Host "=== KIEM TRA TREN MAY SERVER (cong $Port) ===" -ForegroundColor Cyan
    Write-Host ""

    # 1. Server co dang chay va nghe tren moi card mang khong?
    $listen = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
    if ($listen.Count -eq 0) {
        Bad "Khong co chuong trinh nao dang lang nghe cong $Port. Hay chay Server (muc 1 trong menu) roi kiem tra lai."
    } else {
        $addrs = ($listen | ForEach-Object { $_.LocalAddress } | Sort-Object -Unique) -join ", "
        if ($addrs -match '0\.0\.0\.0|::') {
            Ok "Server dang lang nghe cong $Port tren moi card mang ($addrs)."
        } else {
            Bad "Server chi lang nghe tren $addrs nen may khac KHONG vao duoc. Mo config.ini va dat IP=0.0.0.0"
        }
    }

    # 2. Dia chi IP de gui cho cac may Client
    Write-Host ""
    Write-Host "Dia chi IP cua may nay (gui cho nguoi dung may khac):"
    $ips = @(Get-LanAddresses)
    if ($ips.Count -eq 0) { Bad "Khong co dia chi IP mang nao. May chua ket noi WiFi?" }
    foreach ($ip in $ips) {
        $tag = ""
        if (Test-VirtualAdapter $ip.InterfaceAlias) { $tag = "   <- card ao, KHONG dung" }
        Info ("{0,-16} ({1}){2}" -f $ip.IPAddress, $ip.InterfaceAlias, $tag)
    }

    # 3. Loai mang: Public thi Windows chan rat chat
    Write-Host ""
    $profiles = @(Get-NetConnectionProfile -ErrorAction SilentlyContinue)
    foreach ($p in $profiles) {
        if ($p.NetworkCategory -eq 'Public') {
            Warn "Mang '$($p.Name)' dang la PUBLIC. Nen doi sang Private (Settings > Network > WiFi > Properties > Private)."
        } else {
            Ok "Mang '$($p.Name)': $($p.NetworkCategory)"
        }
    }

    # 4. Luat Firewall cua Whiteboard
    Write-Host ""
    $rule = Get-NetFirewallRule -DisplayName "Whiteboard Server" -ErrorAction SilentlyContinue
    if ($rule) {
        Ok "Da co luat Firewall 'Whiteboard Server'."
    } else {
        Warn "Chua co luat Firewall cho Whiteboard. Chay muc 3 (Mo Firewall) trong menu."
    }

    # 5. Luat CHAN cho dotnet / WhiteboardServer (neu bam Cancel khi Windows hoi, luat chan se ghi de luat cho phep)
    $blocks = @()
    try {
        $blocks = @(Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True -ErrorAction Stop |
            Where-Object { (($_ | Get-NetFirewallApplicationFilter).Program) -match 'dotnet|WhiteboardServer' })
    } catch { }
    if ($blocks.Count -gt 0) {
        Bad "Co luat Firewall dang CHAN dotnet/WhiteboardServer (luat chan thang luat cho phep):"
        foreach ($b in $blocks) { Info "- $($b.DisplayName)   [Name: $($b.Name)]" }
        Info "Xoa bang PowerShell quyen Admin:  Get-NetFirewallRule -Name '<Name o tren>' | Remove-NetFirewallRule"
    } else {
        Ok "Khong co luat Firewall nao chan dotnet/WhiteboardServer."
    }

    Write-Host ""
    Info "Luu y: may Server tu ket noi toi IP cua chinh no luon thanh cong, nen khong chung minh duoc may khac vao duoc."
    Info "Hay chay 'Kiem tra tu may CLIENT' tren may kia de biet chinh xac."
}
else {
    Write-Host ""
    Write-Host "=== KIEM TRA TU MAY CLIENT toi ${ServerIP}:$Port ===" -ForegroundColor Cyan
    Write-Host ""

    $parsed = $null
    if (-not [System.Net.IPAddress]::TryParse($ServerIP, [ref]$parsed) -or ($ServerIP.Split('.').Count -ne 4)) {
        Bad "'$ServerIP' khong phai dia chi IP hop le (can 4 so, vi du 192.168.1.25)."
        exit 1
    }
    if ($ServerIP -like '127.*') {
        Warn "127.x.x.x la CHINH MAY NAY. Neu Server chay o may khac, hay nhap IP cua may do."
    }

    # Hai may co cung dai mang khong?
    $mine = @(Get-LanAddresses | Where-Object { -not (Test-VirtualAdapter $_.InterfaceAlias) })
    foreach ($m in $mine) { Info ("IP may ban: {0}/{1} ({2})" -f $m.IPAddress, $m.PrefixLength, $m.InterfaceAlias) }
    $same = $false
    foreach ($m in $mine) {
        if (Test-SameSubnet $m.IPAddress $ServerIP ([int]$m.PrefixLength)) { $same = $true }
    }
    if ($same) {
        Ok "IP Server cung dai mang voi may ban."
    } elseif ($mine.Count -gt 0) {
        Warn "IP Server KHAC dai mang voi may ban -> hai may co the KHONG cung WiFi (hoac nhap sai IP)."
    }

    Write-Host ""
    Write-Host "Dang thu ket noi (co the mat vai giay)..."
    $ping = Test-Connection -ComputerName $ServerIP -Count 2 -Quiet -ErrorAction SilentlyContinue
    $tcp  = Test-NetConnection -ComputerName $ServerIP -Port $Port -InformationLevel Quiet -WarningAction SilentlyContinue
    Write-Host ""

    if ($tcp) {
        Ok "Ket noi toi ${ServerIP}:$Port THANH CONG. Mang va Firewall deu on."
        Info "Hay mo Client va nhap dung IP $ServerIP, cong $Port."
    }
    elseif ($ping) {
        Bad "May $ServerIP tra loi ping nhung cong $Port KHONG vao duoc."
        Info "-> Server chua chay / chay cong khac, hoac Firewall may Server dang chan cong $Port."
        Info "-> Tren may Server: chay muc 3 (Mo Firewall) roi muc 5 > 1 (Kiem tra tren may SERVER)."
    }
    else {
        Bad "Khong thay may $ServerIP tren mang."
        Info "-> Sai IP, hai may khac WiFi, hoac WiFi co lap thiet bi (AP isolation, hay gap o WiFi cong cong/truong hoc)."
        Info "-> Thu phat hotspot tu dien thoai cho ca hai may cung ket noi."
        Info "(Ping co the bi Windows chan; ket qua TCP moi la quan trong.)"
    }
}
