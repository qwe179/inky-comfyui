# INKY WORLD 와이프 노트북(윈도우) 한 번에 설치
# PowerShell에 붙여 넣기:  irm https://raw.githubusercontent.com/qwe179/inky-comfyui/main/inky_setup_windows.ps1 | iex
# 여러 번 돌려도 된다 (이미 된 단계는 건너뜀). 먼저 ComfyUI Desktop(https://www.comfy.org/download)을 설치해 둘 것.
$ErrorActionPreference = "Continue"
function Say($m) { Write-Host "`n== $m" -ForegroundColor Cyan }
function Ask($m) { Write-Host $m -ForegroundColor Yellow; [void](Read-Host "끝나면 Enter") }
function RefreshPath { $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User") }

# 1) ComfyUI 폴더 찾기
Say "1/8 ComfyUI 폴더 찾기"
$cands = @()
$cfg = "$env:APPDATA\ComfyUI\config.json"  # ComfyUI Desktop이 설치 때 고른 폴더를 여기 적어 둔다
if (Test-Path $cfg) { try { $cands += (Get-Content $cfg -Raw | ConvertFrom-Json).basePath } catch {} }
$docs = [Environment]::GetFolderPath("MyDocuments")  # OneDrive 문서 폴더일 수도 있음
$cands += "$env:LOCALAPPDATA\Comfy-Desktop\ComfyUI-Shared", "$docs\ComfyUI", "$env:USERPROFILE\Documents\ComfyUI", "$env:USERPROFILE\OneDrive\Documents\ComfyUI", "$env:USERPROFILE\ComfyUI", "C:\ComfyUI", "D:\ComfyUI"
$comfy = $cands | Where-Object { $_ -and (Test-Path "$_\custom_nodes") } | Select-Object -First 1
if (-not $comfy) {
    $comfy = Read-Host "ComfyUI 폴더를 못 찾았어요. ComfyUI Desktop 설치 때 고른 폴더 경로를 붙여 넣어 주세요 (custom_nodes 폴더가 있는 곳)"
    if (-not (Test-Path "$comfy\custom_nodes")) { Write-Host "그 폴더에 custom_nodes가 없어요. ComfyUI Desktop을 먼저 설치하고 다시 실행하세요." -ForegroundColor Red; return }
}
Write-Host "ComfyUI: $comfy"

# 2) 프로그램 설치
Say "2/8 프로그램 설치 (ffmpeg, 파이썬, Git, 크롬, 구글 드라이브)"
foreach ($id in "Gyan.FFmpeg", "Python.Python.3.12", "Git.Git", "Google.Chrome", "Google.GoogleDrive") {
    $chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe")
    if ($id -eq "Google.Chrome" -and ($chrome | Where-Object { Test-Path $_ })) { Write-Host "  있음: $id"; continue }  # 직접 깐 크롬
    winget list -e --id $id --accept-source-agreements *> $null
    if ($LASTEXITCODE -eq 0) { Write-Host "  있음: $id"; continue }
    Write-Host "  설치: $id"
    winget install -e --id $id --accept-source-agreements --accept-package-agreements --silent
}
RefreshPath
$py = (Get-Command python -ErrorAction SilentlyContinue | Where-Object { $_.Source -notlike "*WindowsApps*" } | Select-Object -First 1).Source
if (-not $py) { $py = Get-ChildItem "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName }
if (-not $py) { Write-Host "파이썬을 못 찾았어요. PowerShell을 새로 열고 다시 실행하세요." -ForegroundColor Red; return }
& $py -m pip install --quiet --upgrade numpy playwright

# 3) 노드, 워크플로, 모델
Say "3/8 곡 목록 노드와 워크플로"
$raw = "https://raw.githubusercontent.com/qwe179/inky-comfyui/main"
curl.exe -sL -o "$comfy\custom_nodes\inky_song_list.py" "$raw/custom_nodes/inky_song_list.py"
New-Item -ItemType Directory -Force "$comfy\user\default\workflows" | Out-Null
curl.exe -sL -o "$comfy\user\default\workflows\audio_stable_audio_3_library.json" "$raw/workflows/audio_stable_audio_3_library.json"

Say "4/8 모델 받기 (처음엔 약 14GB, 오래 걸림)"
$hf = "https://huggingface.co/Comfy-Org"
$models = @(
    @("checkpoints", "stable_audio_3_medium.safetensors", "$hf/stable-audio-3/resolve/main/checkpoints/stable_audio_3_medium.safetensors"),
    @("text_encoders", "t5gemma_b_b_ul2.safetensors", "$hf/stable-audio-3/resolve/main/text_encoders/t5gemma_b_b_ul2.safetensors"),
    @("text_encoders", "qwen3.5_2b_bf16.safetensors", "$hf/Qwen3.5/resolve/main/text_encoders/qwen3.5_2b_bf16.safetensors")
)
foreach ($m in $models) {
    $dir = "$comfy\models\$($m[0])"; $f = "$dir\$($m[1])"
    New-Item -ItemType Directory -Force $dir | Out-Null
    if ((Test-Path $f) -and (Get-Item $f).Length -gt 100MB) { Write-Host "  있음: $($m[1])"; continue }
    Write-Host "  받는 중: $($m[1])"
    curl.exe -L -C - -o $f $m[2]
}

# 4) youtube 저장소
Say "5/8 youtube 저장소 받기 (GitHub 로그인 창이 뜨면 qwe179 계정으로 로그인)"
if (Test-Path "C:\youtube\.git") { git -C C:\youtube pull -q } else { git clone https://qwe179@github.com/qwe179/youtube C:\youtube }
if (-not (Test-Path "C:\youtube\tools\auto_video.py")) { Write-Host "저장소를 못 받았어요. 로그인 후 다시 실행하세요." -ForegroundColor Red; return }

# 5) 구글 드라이브 이미지 폴더
Say "6/8 구글 드라이브"
Start-Process "$env:ProgramFiles\Google\Drive File Stream\launch.bat" -ErrorAction SilentlyContinue
$img = Get-ChildItem -Path ((Get-PSDrive -PSProvider FileSystem).Root) -Depth 1 -Directory -Filter "inky-images" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if (-not $img) {
    Ask "구글 드라이브 앱에 상진 계정으로 로그인하고, 드라이브에 inky-images 폴더가 보일 때까지 기다려 주세요."
    $img = Get-ChildItem -Path ((Get-PSDrive -PSProvider FileSystem).Root) -Depth 1 -Directory -Filter "inky-images" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $img) { $img = Read-Host "inky-images 폴더를 못 찾았어요. 경로를 붙여 넣어 주세요 (예: G:\내 드라이브\inky-images)" }
Write-Host "이미지 폴더: $img"
@{ images = $img; comfy_output = $(if (Test-Path "$env:LOCALAPPDATA\Comfy-Desktop\ComfyUI-Shared\output") { "$env:LOCALAPPDATA\Comfy-Desktop\ComfyUI-Shared\output\audio" } else { "$comfy\output\audio" }) } | ConvertTo-Json | Set-Content -Encoding UTF8 "C:\youtube\tools\auto_config.local.json"

# 6) 유튜브 로그인
Say "7/8 유튜브 로그인"
& $py C:\youtube\tools\upload_studio.py --login
Ask "열린 크롬 창에서 INKY WORLD 채널 계정으로 로그인해 주세요. 이 크롬 창은 업로드 전용이에요."

# 7) 절전 끄기, 자동 실행 등록
Say "8/8 절전 끄기 + 1시간마다 자동 실행 등록"
powercfg /change standby-timeout-ac 0
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0
powercfg /setactive SCHEME_CURRENT
schtasks /create /f /sc hourly /tn inky-auto /tr "`"$py`" C:\youtube\tools\auto_video.py auto" | Out-Null
Write-Host "  등록됨: inky-auto (1시간마다). 기록은 C:\youtube\output\auto_log.txt"

Write-Host "`n설치 끝! 오늘 밤: ComfyUI에서 워크플로 audio_stable_audio_3_library 열기 -> Run 옆 횟수 96 -> Run." -ForegroundColor Green
Write-Host "노트북은 전원에 꽂아 두세요 (덮개 닫아도 안 꺼지게 해 뒀어요)." -ForegroundColor Green
