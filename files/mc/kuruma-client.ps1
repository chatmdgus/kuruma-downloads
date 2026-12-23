# 쿠루마 마크 클라이언트 자동 설치 + 실행 (마크 26.4 + Fabric + 음성 채팅 등)
# 처음: Prism Launcher(포터블)·Java 25·모드를 %LOCALAPPDATA%\KurumaMC 에 받고 바로 서버 접속.
# 다음부터: 모드 최신판 확인 후 바로 실행. 기존 마인크래프트(.minecraft)는 건드리지 않음.
param([string]$Server = '', [switch]$NoLaunch)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$MC = '26.4'
$Root = Join-Path $env:LOCALAPPDATA 'KurumaMC'
$Prism = Join-Path $Root 'prism'
$JavaDir = Join-Path $Root 'java'
$Inst = Join-Path $Prism 'instances\KurumaMC'
$Game = Join-Path $Inst 'minecraft'
$UA = @{ 'User-Agent' = 'chatmdgus/kuruma-client (kuruma mc server)' }
if (-not $Server) { $Server = '35.213.0.84'; try { if (@([Net.Dns]::GetHostAddresses('kuruma.35-213-0-84.sslip.io') | ForEach-Object { "$_" }) -contains $Server) { $Server = 'kuruma.35-213-0-84.sslip.io' } } catch { } }   # kuruma. 주소로 들어가면 서버가 자동 등록함

function Say($m) { Write-Host "  $m" }
function Step($m) { Write-Host ""; Write-Host "▶ $m" -ForegroundColor Yellow }
function Get-Json($url) { $r = Invoke-RestMethod -Uri $url -Headers $UA -UseBasicParsing; return $r }   # 배열이면 펼쳐서 내보냄 (PS 5.1)
function Get-File($url, $out) { Invoke-WebRequest -Uri $url -Headers $UA -OutFile $out -UseBasicParsing }
function Write-Utf8($path, $text) { [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false)) }

# key=value 파일에서 키만 바꾸고 나머지는 유지
function Set-Kv($path, $pairs, $sep) {
    $lines = @(); if (Test-Path $path) { $lines = @(Get-Content $path -Encoding UTF8) }
    foreach ($k in $pairs.Keys) {
        $hit = $false
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -like "$k$sep*") { $lines[$i] = "$k$sep$($pairs[$k])"; $hit = $true }
        }
        if (-not $hit) { $lines += "$k$sep$($pairs[$k])" }
    }
    Write-Utf8 $path (($lines -join "`r`n") + "`r`n")
}

function Expand-Into($zip, $dest) {
    $tmp = Join-Path $Root ('_x' + [guid]::NewGuid().ToString('N').Substring(0, 6))
    Expand-Archive -Path $zip -DestinationPath $tmp -Force
    $items = @(Get-ChildItem $tmp)
    $src = if ($items.Count -eq 1 -and $items[0].PSIsContainer) { $items[0].FullName } else { $tmp }
    New-Item -ItemType Directory -Force $dest | Out-Null
    Get-ChildItem $src -Force | Move-Item -Destination $dest -Force
    Remove-Item $tmp -Recurse -Force
}

Write-Host "=== 쿠루마 마크 클라이언트 · クルマ マイクラ (マイクラ $MC) ===" -ForegroundColor Cyan
New-Item -ItemType Directory -Force $Root, $Game | Out-Null

# 1) Prism Launcher 포터블 (GitHub)
if (-not (Test-Path (Join-Path $Prism 'prismlauncher.exe'))) {
    Step 'Prism Launcher 받는 중 / ダウンロード中'
    $rel = Get-Json 'https://api.github.com/repos/PrismLauncher/PrismLauncher/releases/latest'
    $a = $rel.assets | Where-Object { $_.name -match 'Windows-MSVC-Portable' -and $_.name -notmatch 'arm64' -and $_.name -like '*.zip' } | Select-Object -First 1
    if (-not $a) { throw 'Prism 포터블 파일을 못 찾음' }
    $z = Join-Path $Root 'prism.zip'; Get-File $a.browser_download_url $z
    Expand-Into $z $Prism; Remove-Item $z
    if (-not (Test-Path (Join-Path $Prism 'portable.txt'))) { Write-Utf8 (Join-Path $Prism 'portable.txt') '' }
    Say "Prism $($rel.tag_name) 설치됨"
}

# 2) Java 25 (Temurin JRE, GitHub)
$javaw = Join-Path $JavaDir 'bin\javaw.exe'
if (-not (Test-Path $javaw)) {
    Step 'Java 25 받는 중 / ダウンロード中'
    $rels = Get-Json 'https://api.github.com/repos/adoptium/temurin25-binaries/releases?per_page=10'
    $a = $null
    foreach ($r in $rels) {
        if ($r.prerelease) { continue }
        $a = $r.assets | Where-Object { $_.name -match '^OpenJDK25U-jre_x64_windows_hotspot_.*\.zip$' } | Select-Object -First 1
        if ($a) { break }
    }
    if (-not $a) { throw 'Java 25 파일을 못 찾음' }
    $z = Join-Path $Root 'java.zip'; Get-File $a.browser_download_url $z
    if (Test-Path $JavaDir) { Remove-Item $JavaDir -Recurse -Force }
    Expand-Into $z $JavaDir; Remove-Item $z
    Say "Java 설치됨 ($($a.name))"
}
$javaFwd = $javaw -replace '\\', '/'

# 3) Prism 설정 (처음 설정 마법사 건너뛰기)
Set-Kv (Join-Path $Prism 'prismlauncher.cfg') ([ordered]@{
    'Language' = 'ko_KR'; 'JavaPath' = $javaFwd; 'IgnoreJavaWizard' = 'true'
    'AutomaticJavaDownload' = 'false'; 'AutomaticJavaSwitch' = 'false'; 'UserAskedAboutAutomaticJavaDownload' = 'true'
    'MaxMemAlloc' = '4096'; 'MinMemAlloc' = '1024'
    'ApplicationTheme' = 'dark'; 'IconTheme' = 'pe_colored'; 'BackgroundCat' = 'kitteh'
}) '='

# 4) 인스턴스: 마크 26.4 + Fabric Loader 최신 안정판
try {
Step '마크 + Fabric 설정 / 設定中'
$loader = (Get-Json 'https://meta.fabricmc.net/v2/versions/loader' | Where-Object { $_.stable } | Select-Object -First 1).version
$pack = @"
{
  "formatVersion": 1,
  "components": [
    { "uid": "net.minecraft", "version": "$MC", "important": true },
    { "uid": "net.fabricmc.fabric-loader", "version": "$loader" }
  ]
}
"@
Write-Utf8 (Join-Path $Inst 'mmc-pack.json') $pack
Set-Kv (Join-Path $Inst 'instance.cfg') ([ordered]@{
    'InstanceType' = 'OneSix'; 'name' = 'KurumaMC'; 'iconKey' = 'default'
    'OverrideJavaLocation' = 'true'; 'JavaPath' = $javaFwd
    'OverrideMemory' = 'true'; 'MinMemAlloc' = '1024'; 'MaxMemAlloc' = '4096'
    'JoinServerOnLaunch' = 'true'; 'JoinServerOnLaunchAddress' = $Server
}) '='
Say "Fabric Loader $loader"

# 5) 모드 (Modrinth 에서 26.4 Fabric 최신판 + 필수 의존 모드 자동)
Step '모드 확인 중 / Mod確認中'
$mods = Join-Path $Game 'mods'; New-Item -ItemType Directory -Force $mods | Out-Null
$managedFile = Join-Path $mods '.kuruma-managed.txt'
$want = @(
    @{ id = 'fabric-api'; need = $true; label = 'Fabric API' },
    @{ id = 'simple-voice-chat'; need = $true; label = '음성 채팅' },
    @{ id = 'sipher'; need = $false; label = '음성 자막·번역 (Sipher)' },
    @{ id = 'sodium'; need = $false; label = 'Sodium (최적화)' },
    @{ id = 'iris'; need = $false; label = 'Iris (셰이더)' },
    @{ id = 'xaeros-minimap'; need = $false; label = '미니맵 (Xaero)' },
    @{ id = 'modmenu'; need = $false; label = 'Mod Menu' },
    @{ id = @('sms-showmyskin', 'paperdoll', 'ayame-paperdoll', 'paper-doll'); need = $false; label = '내 캐릭터 화면 표시 (페이퍼돌)' }
)
$gv = [uri]::EscapeDataString("[`"$MC`"]"); $ld = [uri]::EscapeDataString('["fabric"]')
function Find-Ver($project) {
    try { $vs = @(Get-Json "https://api.modrinth.com/v2/project/$project/version?loaders=$ld&game_versions=$gv") } catch { return $null }
    if ($vs.Count -eq 0) { return $null }
    $rel = $vs | Where-Object { $_.version_type -eq 'release' } | Select-Object -First 1
    if ($rel) { return $rel } else { return $vs[0] }
}
$picked = @{}; $queue = New-Object System.Collections.Queue
foreach ($w in $want) {
    $v = $null
    foreach ($p in @($w.id)) { $v = Find-Ver $p; if ($v) { break } }
    if ($v) { $picked[$v.project_id] = $v; $queue.Enqueue($v); Say "✔ $($w.label)" }
    elseif ($w.need) { Write-Host "  ✖ $($w.label): 마크 $MC 판이 아직 없음" -ForegroundColor Red }
    else { Say "– $($w.label): 마크 $MC 판 없음, 건너뜀" }
}
while ($queue.Count -gt 0) {
    $v = $queue.Dequeue()
    foreach ($d in @($v.dependencies)) {
        if ($d.dependency_type -ne 'required' -or -not $d.project_id -or $picked.ContainsKey($d.project_id)) { continue }
        $dv = Find-Ver $d.project_id
        if ($dv) { $picked[$dv.project_id] = $dv; $queue.Enqueue($dv); Say "  + 필요한 모드 $($dv.name)" }
    }
}
$old = @(); if (Test-Path $managedFile) { $old = @(Get-Content $managedFile -Encoding UTF8 | Where-Object { $_ }) }
$new = @()
foreach ($v in $picked.Values) {
    $f = $v.files | Where-Object { $_.primary } | Select-Object -First 1
    if (-not $f) { $f = $v.files[0] }
    $new += $f.filename
    $dst = Join-Path $mods $f.filename
    if (-not (Test-Path $dst)) { Get-File $f.url $dst; Say "↓ $($f.filename)" }
}
foreach ($o in $old) { if ($new -notcontains $o) { $p = Join-Path $mods $o; if (Test-Path $p) { Remove-Item $p -Force; Say "× 옛 버전 $o" } } }
Write-Utf8 $managedFile (($new -join "`r`n") + "`r`n")

# 6) 셰이더 (처음 한 번)
$sp = Join-Path $Game 'shaderpacks'; New-Item -ItemType Directory -Force $sp, (Join-Path $Game 'config\voicechat') | Out-Null
$hasIris = @($picked.Values | Where-Object { $_.files[0].filename -match '^iris' }).Count -gt 0
if ($hasIris -and -not (Get-ChildItem $sp -Filter *.zip -ErrorAction SilentlyContinue)) {
    try {
        $sv = @(Get-Json "https://api.modrinth.com/v2/project/complementary-reimagined/version?loaders=$([uri]::EscapeDataString('["iris"]'))&game_versions=$gv")
        if ($sv.Count -eq 0) { $sv = @(Get-Json "https://api.modrinth.com/v2/project/complementary-reimagined/version?loaders=$([uri]::EscapeDataString('["iris"]'))") }
        $f = $sv[0].files[0]; Get-File $f.url (Join-Path $sp $f.filename)
        Set-Kv (Join-Path $Game 'config\iris.properties') ([ordered]@{ 'shaderPack' = $f.filename; 'enableShaders' = 'true' }) '='
        Say "✔ 셰이더 $($f.filename) (게임 안에서 K 로 켜고 끄기)"
    } catch { Say '– 셰이더 받기 실패, 건너뜀' }
}

} catch {
    if (Test-Path (Join-Path $Inst 'mmc-pack.json')) { Write-Host "  ! 업데이트 확인 실패 ($($_.Exception.Message)) → 지금 상태 그대로 실행" -ForegroundColor DarkYellow }
    else { throw }
}

# 7) 키·음성 설정: 마이크는 늘 열림, V = 끄기·켜기, 음성 채팅 창 = B
New-Item -ItemType Directory -Force (Join-Path $Game 'config\voicechat') | Out-Null
$opt = Join-Path $Game 'options.txt'
$first = -not (Test-Path $opt)
$kv = [ordered]@{ 'key_key.voice_chat' = 'key.keyboard.b' }
# 미니맵 '핀 찍기'(기본 B)가 음성 설정 B 와 겹쳐서 J 로 (한 번만, 직접 바꾼 키는 그대로)
if ($first -or -not (Select-String -Path $opt -Pattern '^key_gui\.xaero_new_waypoint:' -Quiet)) { $kv['key_gui.xaero_new_waypoint'] = 'key.keyboard.j' }
if ($first) { $kv['lang'] = $(if ((Get-Culture).Name -like 'ja*') { 'ja_jp' } else { 'ko_kr' }); $kv['guiScale'] = '0' }
$vcf = Join-Path $Game 'config\voicechat\voicechat-client.properties'
$vmark = Join-Path $Root 'voice-open-mic.txt'
if (-not (Test-Path $vmark)) {      # 한 번만. 그 뒤로는 게임에서 바꾼 설정을 그대로 둠
    $kv['key_key.mute_microphone'] = 'key.keyboard.v'; $kv['key_key.push_to_talk'] = 'key.keyboard.unknown'
    Set-Kv $vcf ([ordered]@{ 'config_version' = '1'; 'onboarding_finished' = 'true'; 'microphone_activation_type' = 'VOICE'; 'muted' = 'false'; 'disabled' = 'false'; 'denoiser' = 'true' }) '='
    Write-Utf8 $vmark "1`r`n"; Say '마이크: 늘 열림, V 로 끄기·켜기 / マイクは常にON、Vで切替'
}
Set-Kv $opt $kv ':'
# 음성 모드의 마이크 꺼짐 표시를 단축바 오른쪽 마이크 자리에 겹침 (화면 크기로 계산)
try {
    Add-Type -Namespace KurumaW -Name Dpi -MemberDefinition '[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'; [void][KurumaW.Dpi]::SetProcessDPIAware()
    Add-Type -AssemblyName System.Windows.Forms; $b = [System.Windows.Forms.Screen]::PrimaryScreen; $full = [bool](Select-String -Path $opt -Pattern '^fullscreen:true' -Quiet)
    $sw = $(if ($full) { $b.Bounds.Width } else { $b.WorkingArea.Width }); $shh = $(if ($full) { $b.Bounds.Height } else { $b.WorkingArea.Height - 30 })
    $gs = [int][Math]::Max(1, [Math]::Min([Math]::Floor($sw / 320), [Math]::Floor($shh / 240))); $m = Select-String -Path $opt -Pattern '^guiScale:(\d+)' | Select-Object -First 1
    if ($m) { $g = [int]$m.Matches[0].Groups[1].Value; if ($g -gt 0 -and $g -lt $gs) { $gs = $g } }
    Set-Kv $vcf ([ordered]@{ 'hud_icon_pos_x' = [string]([int][Math]::Floor([Math]::Ceiling($sw / $gs) / 2) + 96); 'hud_icon_pos_y' = '-2' }) '='
} catch { }

# 7-2) 내 캐릭터 표시(Paper Doll): 달리거나 앉을 때만 → 항상 보이게 (기본값 15일 때만 0으로, 직접 바꾼 값은 그대로)
$pd = Join-Path $Game 'config\paperdoll-client.toml'
if (Test-Path $pd) {
    $t = [IO.File]::ReadAllText($pd)
    $t2 = [regex]::Replace($t, '(?m)^(\s*display_time\s*=\s*)15(?=\s*$)', '${1}0')
    if ($t2 -ne $t) { Write-Utf8 $pd $t2; Say '내 캐릭터 항상 표시 켬 / キャラ表示をオン' }
} else { Write-Utf8 $pd "display_time = 0`r`n" }

# 7-3) 미니맵은 오른쪽 위 (왼쪽 위에는 내 캐릭터가 있음). 처음 한 번만
$xh = Join-Path $Game 'config\xaerohud.txt'
if (-not (Test-Path $xh)) { Write-Utf8 $xh "module;id=xaerominimap:minimap;active=true;x=0;y=20;centered=false;fromRight=true;fromBottom=false;flippedVer=false;flippedHor=false;`r`n" }

# 8) 서버 목록 (리소스팩 자동 수락)
function Nbt-Str($bw, $s) { $b = [Text.Encoding]::UTF8.GetBytes($s); $bw.Write([byte[]]@([byte]($b.Length -shr 8), [byte]($b.Length -band 255))); $bw.Write($b) }
$sd = Join-Path $Game 'servers.dat'
if ((Test-Path $sd) -and (Get-Item $sd).Length -lt 300 -and -not ([Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($sd))).Contains($Server)) { Remove-Item $sd -Force }   # 서버 주소가 바뀌면 목록도 새로
if (-not (Test-Path $sd)) {
    $ms = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter $ms
    $bw.Write([byte]10); Nbt-Str $bw ''
    $bw.Write([byte]9); Nbt-Str $bw 'servers'; $bw.Write([byte]10); $bw.Write([byte[]]@(0, 0, 0, 1))
    $bw.Write([byte]8); Nbt-Str $bw 'name'; Nbt-Str $bw '쿠루마 하늘섬'
    $bw.Write([byte]8); Nbt-Str $bw 'ip'; Nbt-Str $bw $Server
    $bw.Write([byte]1); Nbt-Str $bw 'acceptTextures'; $bw.Write([byte]1)
    $bw.Write([byte]0)   # 서버 항목 끝
    $bw.Write([byte]0)   # 루트 끝
    [IO.File]::WriteAllBytes($sd, $ms.ToArray())
}

# 9) 바탕화면 아이콘 (이 스크립트를 다시 실행 = 업데이트 + 실행)
$self = Join-Path $Root 'kuruma-client.ps1'
if ($PSCommandPath -and ($PSCommandPath -ne $self)) { Copy-Item $PSCommandPath $self -Force }
# 한국어 윈도우가 아니면 한글 이름으로는 저장이 안 돼서, 영어 이름으로 만든 뒤 이름만 바꿈. 실패해도 게임은 켜짐
$desk = [Environment]::GetFolderPath('Desktop'); $lnk = Join-Path $desk '쿠루마 마크.lnk'; $lnkEn = Join-Path $desk 'KurumaMC.lnk'
if ($desk -and (-not (Test-Path $lnk)) -and (-not (Test-Path $lnkEn)) -and (-not (Test-Path 'C:\dev\kuruma-mc\server'))) {   # 서버 PC 는 C:\dev\쿠루마 마크.bat 으로 켬
    try {
        $boot = Join-Path $Root 'start.ps1'      # 켤 때마다 최신 스크립트를 받아서 실행 (못 받으면 지금 것으로)
        [IO.File]::WriteAllText($boot, "`$f = Join-Path `$PSScriptRoot 'kuruma-client.ps1'`r`ntry { [Net.ServicePointManager]::SecurityProtocol = 'Tls12'; Invoke-WebRequest 'https://chatmdgus.github.io/kuruma-downloads/files/mc/kuruma-client.ps1' -OutFile (`$f + '.new') -UseBasicParsing; Move-Item (`$f + '.new') `$f -Force } catch { }`r`n& `$f`r`n", (New-Object Text.UTF8Encoding $false))
        $sh = New-Object -ComObject WScript.Shell; $s = $sh.CreateShortcut($lnkEn)
        $s.TargetPath = 'powershell.exe'
        $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$boot`""
        $s.IconLocation = (Join-Path $Prism 'prismlauncher.exe') + ',0'
        $s.WorkingDirectory = $Root; $s.Save()
        try { [IO.File]::Move($lnkEn, $lnk) } catch { }
        Say '바탕화면에 「쿠루마 마크」 아이콘 만듦 / デスクトップにアイコンを作成'
    } catch { Say "– 바탕화면 아이콘은 못 만듦 ($($_.Exception.Message))" }
}

# 10) 실행 → 바로 서버 접속
if (-not $NoLaunch) {
    Step "실행 → $Server 접속 / 起動して接続"
    Start-Process -FilePath (Join-Path $Prism 'prismlauncher.exe') -ArgumentList @('--launch', 'KurumaMC', '--server', $Server) -WorkingDirectory $Prism
    Say '처음 한 번은 Prism 창에서 마이크로소프트 계정 로그인 필요 (계정 추가 → Microsoft).'
    Say '初回だけPrismでMicrosoftアカウントにログインしてね (アカウント追加 → Microsoft)'
    Start-Sleep -Seconds 4
}
