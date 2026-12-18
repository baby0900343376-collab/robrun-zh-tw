<#
  ROB RUN 繁體中文化 — 解除安裝

  1. 讓遊戲回到原版資源：
     · 2026-12 起的遊戲：從備份還原 aa\catalog.bin
     · 更早的遊戲：用遊戲原版 catalog 重寫快取
  2. 刪除遊戲資料夾裡的 *_zht.bundle（catalog 還原成功後才刪，免得遊戲找不到檔案）
  3. 清除產生器留下的暫存（專用 Python、產生的檔案）

  參數：-GameDir "<遊戲資料夾>"
#>
param(
    [string]$GameDir,
    [string]$CacheRoot,          # 測試用
    [switch]$SkipRunningCheck    # 測試用
)

. (Join-Path $PSScriptRoot 'scripts\common.ps1')

Write-Host ''
Write-Host '  ROB RUN 繁體中文化 — 解除安裝' -ForegroundColor White
Write-Log '===== uninstall ====='
Assert-GameNotRunning -Skip:$SkipRunningCheck

Show-Title '1/3 尋找遊戲'
$game = Find-GameDir $GameDir
if (-not $game) { $game = Read-GameDirFromUser }
if (-not $game) { Stop-WithError '沒有找到遊戲，解除安裝取消。' }
Show-Ok "遊戲資料夾：$game"
$paths = Get-GamePaths $game $CacheRoot

Show-Title '2/3 移除中文化檔案'
$canRemove = $true
$mode = $null
if ([System.IO.File]::Exists($paths.Catalog)) { $mode = Get-CatalogMode $paths }

# 不管目前是哪種載入方式，aa\catalog.bin 只要被改過就先還原（例如裝的是新版、之後又換回舊版遊戲）
$r = 'clean'
try { $r = Restore-DirectCatalog $paths } catch { $r = 'error'; Show-Err "還原 catalog.bin 失敗：$($_.Exception.Message)" }
switch ($r) {
    'restored' { Show-Ok 'catalog.bin 已從備份還原成原版'; Remove-CatalogBackup }
    'clean'    { if ($mode -and $mode.Mode -eq 'direct') { Show-Ok 'catalog.bin 本來就是原版' }; Remove-CatalogBackup }
    'nobackup' {
        $canRemove = $false
        Show-Err ('catalog.bin 指向中文化檔案，但找不到原版備份。請在 Steam 對遊戲按右鍵 → 內容 → 已安裝的檔案 → ' +
                  '驗證遊戲檔案的完整性，完成後再執行一次「解除安裝.bat」。')
    }
    default    { $canRemove = $false }
}

if ($mode -and $mode.Mode -eq 'cache') {
    $catalogName = $mode.Name
    $cacheBin = [System.IO.Path]::Combine($paths.CacheDir, "$catalogName.bin")
    $needRestore = $true
    if ([System.IO.File]::Exists($cacheBin)) {
        $text = [System.Text.Encoding]::GetEncoding(28591).GetString([System.IO.File]::ReadAllBytes($cacheBin))
        $needRestore = $text.Contains($Script:ModSuffix)
    }
    if ($needRestore) {
        Write-CacheCatalog $paths $catalogName $false | Out-Null
        Show-Ok '快取 catalog 已還原成原版'
    } else {
        Show-Ok '快取 catalog 本來就是原版'
    }
} elseif (-not $mode) {
    Show-Warn '找不到遊戲的 catalog 設定，略過 catalog 還原'
}

if ($canRemove) {
    $removed = 0
    foreach ($b in $Script:Bundles) {
        $f = [System.IO.Path]::Combine($paths.Win, (Get-ModName $b))
        if (Test-Path -LiteralPath $f) {
            try { Remove-Item -LiteralPath $f -Force; $removed++ } catch { Show-Err "刪不掉 $f：$($_.Exception.Message)" }
        }
    }
    if ($removed -gt 0) { Show-Ok "已刪除 $removed 個 *_zht.bundle" } else { Show-Warn '沒有找到中文化檔案（可能已經解除安裝過）' }
} else {
    Show-Warn '為了讓遊戲還能啟動，先保留 *_zht.bundle'
}

Show-Title '3/3 清除暫存'
foreach ($sub in 'build', 'python') {
    $d = Join-Path $Script:WorkDir $sub
    if (Test-Path -LiteralPath $d) {
        try { Remove-Item -LiteralPath $d -Recurse -Force; Show-Ok "已清除 $d" } catch { Show-Warn "清不掉 $d：$($_.Exception.Message)" }
    }
}

Write-Host ''
if ($Script:Errors -gt 0) {
    Write-Host "  解除安裝有 $($Script:Errors) 個問題，請看上面的紅字。記錄：$Script:LogFile" -ForegroundColor Red
    exit 1
}
Write-Host '  已回到原版。' -ForegroundColor Green
Write-Log 'uninstall finished'
exit 0
