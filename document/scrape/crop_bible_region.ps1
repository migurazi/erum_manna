# 주보 이미지에서 성경 읽기 일정 표 영역(우측 하단)을 잘라내는 스크립트.
#
# 배경:
#   이룸교회 주보 이미지는 두 가지 방향으로 업로드된다.
#     - 세로(portrait, 예: 1357×1920): 주보 한 면만 스캔, 성경 표는 우측 하단에 작게 위치
#     - 가로(landscape, 예: 1920×1357): 주보 펼침 2면, 성경 표는 우측 하단(=뒷면 하단)
#   두 경우 모두 **우측 하단 모서리**에 성경 일정 표가 위치한다는 점이 동일해,
#   상대 좌표(%) 기반 크롭이 두 방향에 모두 통한다.
#
# 크롭 기준:
#   X: 이미지 너비의 60% ~ 100%  (우측 40%)
#   Y: 이미지 높이의 85% ~ 100%  (하단 15%)
#   세로 1357×1920 기준 = 543×288, 가로 1920×1357 기준 = 768×204 로 충분한 해상도.
#   이전에 72%~100% / 88%~100% 도 테스트했지만, 여백을 조금 더 확보해
#   레이아웃 변동(연말/특별판 등)에 견고하도록 60%/85%를 택했다.
#
# 실패 모드:
#   - 이미지 로드 실패(손상/비표준 포맷): 로그 남기고 다음 파일로 스킵
#   - 대상 폴더 없음: 자동 생성
#   - 결과 파일 이미 존재: -Force 옵션 없으면 스킵 (재실행 시 시간 절약)

param(
  [string]$ImagesDir = 'D:\work\1.source\manna\document\scrape\images',
  [string]$CropsDir  = 'D:\work\1.source\manna\document\scrape\crops',
  [double]$XRatio    = 0.60,   # 좌측 경계: 너비의 60%
  [double]$YRatio    = 0.85,   # 상단 경계: 높이의 85%
  [switch]$Force                # 기존 크롭 덮어쓰기
)

Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $CropsDir)) {
  New-Item -ItemType Directory -Path $CropsDir | Out-Null
}

$logPath = Join-Path $CropsDir 'crops_index.tsv'
"file`tsrc_w`tsrc_h`torientation`tcrop_w`tcrop_h`tstatus" | Out-File -FilePath $logPath -Encoding utf8

$images = Get-ChildItem -Path $ImagesDir -Filter '*.jpg' | Sort-Object Name
$total = $images.Count
$i = 0
$ok = 0
$skipped = 0
$failed = 0

foreach ($img in $images) {
  $i++
  $dstName = [System.IO.Path]::ChangeExtension($img.Name, '.png')
  $dstPath = Join-Path $CropsDir $dstName

  # 이미 존재하면 스킵 (강제 재실행 아니면)
  if ((Test-Path $dstPath) -and (-not $Force)) {
    $skipped++
    continue
  }

  $src = $null
  try {
    $src = [System.Drawing.Image]::FromFile($img.FullName)
    $w = $src.Width
    $h = $src.Height
    $orientation = if ($w -ge $h) { 'landscape' } else { 'portrait' }

    # 상대 좌표 → 실제 픽셀 좌표
    $cropX = [int]($w * $XRatio)
    $cropY = [int]($h * $YRatio)
    $cropW = $w - $cropX
    $cropH = $h - $cropY

    if ($cropW -le 0 -or $cropH -le 0) {
      throw "Invalid crop dimensions: ${cropW}x${cropH}"
    }

    # 크롭 대상 비트맵 생성 후 원본에서 해당 영역만 복사
    $bmp = New-Object System.Drawing.Bitmap $cropW, $cropH
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
      $srcRect = New-Object System.Drawing.Rectangle $cropX, $cropY, $cropW, $cropH
      $dstRect = New-Object System.Drawing.Rectangle 0, 0, $cropW, $cropH
      $g.DrawImage($src, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
      $bmp.Save($dstPath, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
      $g.Dispose()
      $bmp.Dispose()
    }

    "$($img.Name)`t$w`t$h`t$orientation`t$cropW`t$cropH`tok" | Out-File -FilePath $logPath -Append -Encoding utf8
    $ok++
  }
  catch {
    "$($img.Name)`t0`t0`terror`t0`t0`t$($_.Exception.Message)" | Out-File -FilePath $logPath -Append -Encoding utf8
    $failed++
    Write-Warning "FAIL $($img.Name): $($_.Exception.Message)"
  }
  finally {
    if ($src) { $src.Dispose() }
  }

  if ($i % 10 -eq 0) {
    Write-Output "progress: $i/$total"
  }
}

Write-Output ""
Write-Output "=== 크롭 결과 ==="
Write-Output "총 이미지: $total"
Write-Output "성공: $ok"
Write-Output "스킵(기존): $skipped"
Write-Output "실패: $failed"
Write-Output "인덱스: $logPath"
