<#
.SYNOPSIS
  Cài hoặc gỡ HEAD (HIV Epidemic Analytics Dashboard) cho người dùng hiện tại trên Windows 10/11 x64.

.DESCRIPTION
  Đọc release.json của bản phát hành mới nhất trên github.com/anhtu604/HEAD-releases, tải gói win-x64,
  kiểm tra SHA-256 khớp với release.json, đặt vào %LOCALAPPDATA%\Programs\HEAD\HEAD.exe và tạo lối tắt.
  Không cần quyền quản trị. Thư mục cài thuộc người dùng nên bộ cập nhật trong ứng dụng ghi đè được.
  Dữ liệu của ứng dụng (%LOCALAPPDATA%\HEAD) không bị đụng tới, kể cả khi gỡ.

.EXAMPLE
  irm https://raw.githubusercontent.com/anhtu604/HEAD-releases/main/install.ps1 | iex

.EXAMPLE
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/anhtu604/HEAD-releases/main/install.ps1))) -Version 2.0.3

.EXAMPLE
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/anhtu604/HEAD-releases/main/install.ps1))) -Uninstall
#>
[CmdletBinding()]
param(
    # Phiên bản cần cài, ví dụ 2.0.3. Bỏ trống: bản mới nhất.
    [string]$Version,
    # Gỡ HEAD.exe và lối tắt. Giữ nguyên dữ liệu.
    [switch]$Uninstall,
    # Không tạo lối tắt ngoài màn hình nền.
    [switch]$NoDesktopShortcut
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest chậm hẳn khi hiện tiến trình trên PowerShell 5.1

$Repo        = 'anhtu604/HEAD-releases'
$Rid         = 'win-x64'
$InstallDir  = Join-Path $env:LOCALAPPDATA 'Programs\HEAD'
$ExePath     = Join-Path $InstallDir 'HEAD.exe'
$StartMenu   = Join-Path ([Environment]::GetFolderPath('Programs')) 'HEAD.lnk'
$Desktop     = Join-Path ([Environment]::GetFolderPath('Desktop')) 'HEAD.lnk'
$UninstKey   = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\HEAD'
$MaxBytes    = 400MB   # cùng giới hạn với Head.Update (ReleaseManifest.MaxPackageBytes)

function Write-Step([string]$Text) { Write-Host "==> $Text" -ForegroundColor Cyan }
function Fail([string]$Text) { throw [System.InvalidOperationException]::new($Text) }

# PowerShell 5.1 mặc định có thể chưa bật TLS 1.2; GitHub đòi TLS 1.2 trở lên.
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }

function Stop-IfRunning {
    $running = @(Get-Process -Name 'HEAD' -ErrorAction SilentlyContinue | Where-Object {
        try { $_.Path -and ($_.Path -ieq $ExePath) } catch { $false }
    })
    if ($running.Count -gt 0) {
        Fail "HEAD đang chạy từ $ExePath. Hãy đóng ứng dụng rồi chạy lại lệnh."
    }
}

function Remove-Shortcuts {
    foreach ($p in @($StartMenu, $Desktop)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
}

function Invoke-Main {
    if ($Uninstall) {
        Write-Step 'Gỡ HEAD'
        Stop-IfRunning
        Remove-Shortcuts
        if (Test-Path -LiteralPath $InstallDir) { Remove-Item -LiteralPath $InstallDir -Recurse -Force }
        if (Test-Path -LiteralPath $UninstKey) { Remove-Item -LiteralPath $UninstKey -Recurse -Force }
        Write-Host "Đã gỡ. Dữ liệu vẫn ở $(Join-Path $env:LOCALAPPDATA 'HEAD'); xóa thư mục đó nếu không cần nữa." -ForegroundColor Green
        return
    }

    # 1. Kiểm tra hệ điều hành
    if (-not [Environment]::Is64BitOperatingSystem) { Fail 'HEAD chỉ có bản Windows 64-bit (x64).' }
    $arch = $env:PROCESSOR_ARCHITEW6432; if (-not $arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
    if ($arch -eq 'ARM64') { Write-Warning 'Máy ARM64: bản x64 chạy qua giả lập, có thể chậm.' }
    $build = [Environment]::OSVersion.Version.Build
    if ($build -lt 17763) { Fail "Cần Windows 10 bản 1809 trở lên (máy này: build $build)." }

    # 2. WebView2 Runtime (Windows 11 có sẵn; Windows 10 có thể thiếu)
    $wv2Id = '{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
    $wv2Keys = @(
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\$wv2Id",
        "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\$wv2Id",
        "HKCU:\Software\Microsoft\EdgeUpdate\Clients\$wv2Id"
    )
    $hasWebView2 = $false
    foreach ($k in $wv2Keys) {
        $pv = (Get-ItemProperty -Path $k -Name pv -ErrorAction SilentlyContinue).pv
        if ($pv -and $pv -ne '0.0.0.0') { $hasWebView2 = $true; break }
    }
    if (-not $hasWebView2) {
        Write-Step 'Cài Microsoft Edge WebView2 Runtime (HEAD cần để hiển thị giao diện)'
        $wv2 = Join-Path $env:TEMP 'MicrosoftEdgeWebview2Setup.exe'
        Invoke-WebRequest -UseBasicParsing -Uri 'https://go.microsoft.com/fwlink/p/?LinkId=2124703' -OutFile $wv2
        $sig = Get-AuthenticodeSignature -FilePath $wv2
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
            Remove-Item -LiteralPath $wv2 -Force
            Fail 'Bộ cài WebView2 tải về không mang chữ ký hợp lệ của Microsoft.'
        }
        $p = Start-Process -FilePath $wv2 -ArgumentList '/silent', '/install' -Wait -PassThru
        Remove-Item -LiteralPath $wv2 -Force -ErrorAction SilentlyContinue
        if ($p.ExitCode -ne 0) { Fail "Cài WebView2 không thành công (mã $($p.ExitCode)). Cài tay từ trang WebView2 của Microsoft rồi chạy lại." }
    }

    # 3. Đọc release.json
    if ($Version) {
        $tag = 'v' + $Version.TrimStart('v', 'V')
        $base = "https://github.com/$Repo/releases/download/$tag"
    } else {
        $base = "https://github.com/$Repo/releases/latest/download"
    }
    Write-Step "Đọc thông tin bản phát hành ($base/release.json)"
    try {
        $manifestText = (Invoke-WebRequest -UseBasicParsing -Uri "$base/release.json").Content
    } catch {
        $code = $null; try { $code = [int]$_.Exception.Response.StatusCode } catch { }
        if ($code -eq 404 -and -not $Version) { Fail "Kho $Repo chưa có bản phát hành nào. Chờ bản phát hành đầu tiên rồi chạy lại lệnh." }
        if ($code -eq 404) { Fail "Không có bản phát hành v$($Version.TrimStart('v','V'))." }
        Fail "Không đọc được release.json: $($_.Exception.Message). Kiểm tra mạng tới github.com."
    }
    if ($manifestText -is [byte[]]) { $manifestText = [Text.Encoding]::UTF8.GetString($manifestText) }
    $manifest = $manifestText | ConvertFrom-Json

    if ($manifest.format -ne 1)        { Fail "release.json có format $($manifest.format); bộ cài này chỉ hiểu format 1." }
    if ($manifest.product -ne 'HEAD')  { Fail "release.json không phải của HEAD (product = $($manifest.product))." }
    $pkg = $manifest.packages.$Rid
    if (-not $pkg) { Fail "Bản $($manifest.version) không có gói $Rid." }
    if ($pkg.file -notmatch '^[A-Za-z0-9._-]+$') { Fail "Tên gói không hợp lệ: $($pkg.file)" }
    if ([int64]$pkg.size -le 0 -or [int64]$pkg.size -gt $MaxBytes) { Fail "Kích thước gói bất thường: $($pkg.size) byte." }
    $expected = ([string]$pkg.sha256).ToLowerInvariant()
    if ($expected -notmatch '^[0-9a-f]{64}$') { Fail 'SHA-256 trong release.json không hợp lệ.' }

    $version = [string]$manifest.version
    $pkgUrl  = "https://github.com/$Repo/releases/download/v$version/$($pkg.file)"

    if ((Test-Path -LiteralPath $ExePath) -and -not $Version) {
        $current = (Get-Item -LiteralPath $ExePath).VersionInfo.ProductVersion
        if ($current) { Write-Host "Đang có: $current. Sẽ thay bằng $version." }
    }

    # 4. Tải và kiểm tra
    Write-Step "Tải HEAD $version ($([math]::Round($pkg.size / 1MB, 1)) MB)"
    $tmp = Join-Path $env:TEMP ("HEAD_install_" + [Guid]::NewGuid().ToString('N') + '.exe')
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $pkgUrl -OutFile $tmp
        $len = (Get-Item -LiteralPath $tmp).Length
        if ($len -ne [int64]$pkg.size) { Fail "Kích thước tệp tải về ($len) khác release.json ($($pkg.size))." }
        $actual = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $expected) { Fail "SHA-256 không khớp. Mong đợi $expected, nhận $actual. Không cài." }
        Write-Host 'SHA-256 khớp.' -ForegroundColor Green

        # 5. Đặt vào chỗ
        Write-Step "Cài vào $InstallDir"
        Stop-IfRunning
        New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
        Move-Item -LiteralPath $tmp -Destination $ExePath -Force
        Unblock-File -LiteralPath $ExePath -ErrorAction SilentlyContinue
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    }

    # 6. Lối tắt
    $shell = New-Object -ComObject WScript.Shell
    $targets = @($StartMenu)
    if (-not $NoDesktopShortcut) { $targets += $Desktop }
    foreach ($lnkPath in $targets) {
        $lnk = $shell.CreateShortcut($lnkPath)
        $lnk.TargetPath = $ExePath
        $lnk.WorkingDirectory = $InstallDir
        $lnk.IconLocation = "$ExePath,0"
        $lnk.Description = 'HEAD - HIV Epidemic Analytics Dashboard'
        $lnk.Save()
    }

    # 7. Mục trong "Ứng dụng đã cài" (Settings > Apps) để gỡ được
    $uninstallCmd = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/' + $Repo + '/main/install.ps1))) -Uninstall"'
    New-Item -Path $UninstKey -Force | Out-Null
    Set-ItemProperty -Path $UninstKey -Name DisplayName     -Value 'HEAD'
    Set-ItemProperty -Path $UninstKey -Name DisplayVersion  -Value $version
    Set-ItemProperty -Path $UninstKey -Name Publisher       -Value 'HEAD'
    Set-ItemProperty -Path $UninstKey -Name DisplayIcon     -Value "$ExePath,0"
    Set-ItemProperty -Path $UninstKey -Name InstallLocation -Value $InstallDir
    Set-ItemProperty -Path $UninstKey -Name UninstallString -Value $uninstallCmd
    Set-ItemProperty -Path $UninstKey -Name NoModify -Value 1 -Type DWord
    Set-ItemProperty -Path $UninstKey -Name NoRepair -Value 1 -Type DWord
    Set-ItemProperty -Path $UninstKey -Name EstimatedSize -Value ([int]([int64]$pkg.size / 1KB)) -Type DWord

    Write-Host ''
    Write-Host "Đã cài HEAD $version." -ForegroundColor Green
    Write-Host "  Tệp chạy : $ExePath"
    Write-Host "  Lối tắt  : Start Menu$(if (-not $NoDesktopShortcut) { ' và màn hình nền' })"
    Write-Host "  Dữ liệu  : $(Join-Path $env:LOCALAPPDATA 'HEAD')"
    Write-Host 'Bản cập nhật sau sẽ do ứng dụng tự tải và kiểm tra chữ ký.'
}

# Lỗi chỉ in một dòng, không kèm vết ngăn xếp; không dùng exit để không đóng cửa sổ PowerShell khi chạy qua iex.
try {
    Invoke-Main
} catch {
    Write-Host ''
    Write-Host "Lỗi: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Chưa cài gì thêm.' -ForegroundColor Red
}
