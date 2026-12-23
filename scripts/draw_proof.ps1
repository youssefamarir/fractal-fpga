# Builds docs/proof.png from the real source, simulation logs and Vivado reports.
# Usage: draw_proof.ps1 [-Fpga build\fpga]
param([string]$Fpga = 'build\fpga')
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot
$src = Get-Content "$root\rtl\mandel_engine.sv"
$a = ($src | Select-String -SimpleMatch 'Stages 1-4').LineNumber - 1
$b = ($src | Select-String -SimpleMatch 'x7 <= x6').LineNumber - 1
$code = $src[$a..$b] | ForEach-Object { $_ -replace '^        ', '' }
$tests = 'fifo','render','stalled','system' | ForEach-Object { (Select-String "$root\build\sim\$_.log" -Pattern '^(PASS|FAIL)').Line }
$util = Get-Content "$root\$Fpga\utilization.rpt" -Raw; $tim = Get-Content "$root\$Fpga\timing.rpt" -Raw
function Get-Use($n) { if ($util -match "\|\s*$n\s*\|\s*([\d.]+)\s*\|[^|]*\|[^|]*\|\s*(\d+)") { '{0:N0} / {1:N0}' -f [double]$Matches[1], [int]$Matches[2] } else { throw $n } }
if ($tim -notmatch 'All user specified timing constraints are met') { throw 'timing not met' }
$null = $tim -match 'WNS\(ns\)[^\n]*\n[^\n]*\n\s*([\d.-]+)'; $wns = $Matches[1]
$tiles = @(@('200 MHz', "timing met, +$wns ns"), @((Get-Use 'DSPs'), 'DSP slices'), @((Get-Use 'Slice LUTs'), 'LUTs'), @('7.9 of 8', 'iterations per clock'))
$W = 1600; $m = 50; $lh = 33
$cH = $code.Count*$lh + 80; $tH = $tests.Count*36 + 80
$y1 = 110; $y2 = $y1 + $cH + 30; $y3 = $y2 + $tH + 30; $H = $y3 + 150 + 40
$bmp = New-Object Drawing.Bitmap $W, $H; $g = [Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
function New-Brush($r,$gg,$bb) { New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb($r,$gg,$bb)) }
function New-Font($n,$s) { New-Object Drawing.Font $n, $s, ([Drawing.FontStyle]::Regular), ([Drawing.GraphicsUnit]::Pixel) }
$g.Clear([Drawing.Color]::FromArgb(13,17,23))
$panel = New-Brush 22 27 34; $txt = New-Brush 230 237 243; $dim = New-Brush 139 148 158; $grn = New-Brush 63 185 80; $org = New-Brush 255 170 60; $blu = New-Brush 80 190 255
$h1 = New-Font 'Segoe UI Semibold' 40; $h2 = New-Font 'Segoe UI Semibold' 22; $big = New-Font 'Segoe UI Semibold' 44; $mono = New-Font 'Consolas' 25; $mono2 = New-Font 'Consolas' 21
$fmt = [Drawing.StringFormat]::GenericTypographic.Clone(); $fmt.FormatFlags = $fmt.FormatFlags -bor [Drawing.StringFormatFlags]::MeasureTrailingSpaces
$cw = $g.MeasureString('0'*50, $mono, 9999, $fmt).Width / 50
$g.DrawString('Fractal renderer: the code and the results', $h1, $txt, $m-6, 30)
$g.FillRectangle($panel, $m, $y1, $W-2*$m, $cH); $g.DrawString('mandel_engine.sv: one Mandelbrot iteration, pipelined', $h2, $dim, $m+20, $y1+16)
for ($i=0; $i -lt $code.Count; $i++) {
  $y = $y1 + 60 + $i*$lh
  foreach ($t in [regex]::Matches($code[$i], "//.*|<=|\`$\w+|\b[A-Z_]{2,}\b|\s+|\w+|.")) {
    $br = if ($t.Value -like '//*') { $dim } elseif ($t.Value -eq '<=') { $org } elseif ($t.Value -cmatch '^(\$\w+|[A-Z_]{2,})$') { $blu } else { $txt }
    if ($t.Value.Trim()) { $g.DrawString($t.Value, $mono, $br, [single]($m+24+$t.Index*$cw), [single]$y, $fmt) }
  }
}
$g.FillRectangle($panel, $m, $y2, $W-2*$m, $tH); $g.DrawString('Simulation output (Vivado xsim)', $h2, $dim, $m+20, $y2+16)
for ($i=0; $i -lt $tests.Count; $i++) { $y = $y2+62+$i*36
  $g.DrawString($tests[$i].Substring(0,4), $mono2, $(if ($tests[$i] -like 'PASS*') {$grn} else {$org}), $m+20, $y); $g.DrawString($tests[$i].Substring(5), $mono2, $txt, $m+80, $y) }
$tw = ($W-2*$m-60)/4
for ($i=0; $i -lt 4; $i++) { $x = $m + $i*($tw+20); $g.FillRectangle($panel, [single]$x, $y3, [single]$tw, 150)
  $g.DrawString($tiles[$i][0], $big, $txt, [single]($x+16), $y3+24); $g.DrawString($tiles[$i][1], $h2, $dim, [single]($x+20), $y3+92) }
$bmp.Save("$root\docs\proof.png"); $g.Dispose(); $bmp.Dispose()
