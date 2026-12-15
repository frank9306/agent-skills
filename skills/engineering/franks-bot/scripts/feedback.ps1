param(
    [Parameter(Mandatory)][string]$Events,
    [long]$WindowId,
    [int]$OwnerId,
    [long]$StartedTick = [Diagnostics.Stopwatch]::GetTimestamp(),
    [string]$EvidenceDirectory, [string]$ReadyFile, [int]$TaskOwnerId, [switch]$Transient
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class FrankFeedback {
    [StructLayout(LayoutKind.Sequential)]
    public struct Rect { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    public struct Point { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out Point point);
    [DllImport("user32.dll")] public static extern IntPtr MonitorFromPoint(Point point, uint flags);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out Rect rect);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out int pid);
    [DllImport("user32.dll")] public static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint flags);
    [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr hwnd);
    [DllImport("shcore.dll")] public static extern int GetDpiForMonitor(IntPtr monitor, int kind, out uint x, out uint y);
    [StructLayout(LayoutKind.Sequential)]
    public struct MonitorInfo { public int Size; public Rect Monitor, Work; public uint Flags; }
    [DllImport("user32.dll", CharSet=CharSet.Auto)]
    public static extern bool GetMonitorInfo(IntPtr monitor, ref MonitorInfo info);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after,
        int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr hwnd, int index);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr hwnd, int index, int value);
}
'@
[void][FrankFeedback]::SetProcessDpiAwarenessContext([IntPtr](-4))

function New-Overlay([Windows.UIElement]$content) {
    $window = [Windows.Window]::new()
    $window.WindowStyle = 'None'
    $window.ResizeMode = 'NoResize'
    $window.AllowsTransparency = $true
    $window.Background = [Windows.Media.Brushes]::Transparent
    $window.ShowInTaskbar = $false
    $window.ShowActivated = $false
    $window.Focusable = $false
    $window.Topmost = $true
    $window.Content = $content
    $window.Add_SourceInitialized({
        param($sender, $eventArgs)
        $hwnd = [Windows.Interop.WindowInteropHelper]::new($sender).Handle
        $style = [FrankFeedback]::GetWindowLong($hwnd, -20)
        [void][FrankFeedback]::SetWindowLong($hwnd, -20, ($style -bor 0x080000A0))
    })
    return $window
}

function New-Label([double]$size, [string]$color) {
    $label = [Windows.Controls.TextBlock]::new()
    $label.FontFamily = 'Segoe UI'
    $label.FontSize = $size
    $label.Foreground = $color
    $label.VerticalAlignment = 'Center'
    $label.TextTrimming = 'CharacterEllipsis'
    return $label
}

Add-Type -Path (Join-Path $PSScriptRoot 'feedback-tide.cs') -ReferencedAssemblies @(
    'System', 'WindowsBase', 'PresentationCore', 'PresentationFramework', 'System.Xaml'
)
$statusSurface = [Windows.Controls.Grid]::new()
$capsule = [FrankTide.Capsule]::new((Join-Path $PSScriptRoot 'tide-cat.png'))
[void]$statusSurface.Children.Add($capsule)
$grid = [Windows.Controls.Grid]::new()
$grid.Margin = '62,0,13,2'
foreach ($width in '114','*','61') {
    $column = [Windows.Controls.ColumnDefinition]::new()
    $column.Width = [Windows.GridLengthConverter]::new().ConvertFromString($width)
    [void]$grid.ColumnDefinitions.Add($column)
}
$brand = New-Label 16 '#F6FBFF'
$brand.Text = "frank's-bot"
$brand.FontFamily = 'Montserrat, Segoe UI'
$brand.FontWeight = 'Bold'
$label = New-Label 14 '#F4FBFF'
$label.FontFamily = 'Microsoft YaHei UI, Segoe UI'
$label.Margin = '0,0,40,0'
$elapsedLabel = New-Label 14 '#EDF9FF'
$elapsedLabel.FontFamily = 'Cascadia Mono, Consolas'
$elapsedLabel.FontWeight = 'SemiBold'
$elapsedLabel.HorizontalAlignment = 'Right'
$items = @($brand, $label, $elapsedLabel)
for ($i = 0; $i -lt $items.Count; $i++) {
    [Windows.Controls.Grid]::SetColumn($items[$i], $i)
    [void]$grid.Children.Add($items[$i])
}
[void]$statusSurface.Children.Add($grid)
$outline = [Windows.Controls.Border]::new()
$outline.BorderBrush = '#CA64DFFF'
$outline.BorderThickness = 2
$outline.CornerRadius = 10
$statusWindow = New-Overlay $statusSurface
$focusWindow = New-Overlay $outline
$halo = [FrankTide.Halo]::new()
$pointerWindow = New-Overlay $halo
$wake = [FrankTide.Wake]::new()
$wakeWindow = New-Overlay $wake
$script:clickAt = -1.0
$app = [Windows.Application]::new()
$app.ShutdownMode = 'OnExplicitShutdown'
$script:target = [IntPtr]$WindowId
$script:targetOwner = $OwnerId
$script:monitor = [IntPtr]::Zero
$taskOwner = if ($TaskOwnerId) { Get-Process -Id $TaskOwnerId }
$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(50)
$script:lastLine = 0
$script:clock = [Diagnostics.Stopwatch]::StartNew()
$script:lastEvent = 0
$script:phase = 'observe'
$script:ready = $false
$script:finishAt = $null
$script:ringAt = $null
$script:ring = $null
$script:reducedMotion = -not [Windows.SystemParameters]::ClientAreaAnimation
$script:terminalElapsed = $null
$script:frame = 0
$script:captures = @{}
$script:labelAt = 0
$label.Text = '正在准备桌面任务'

function Place($window, [int]$x, [int]$y, [int]$w, [int]$h, [double]$scale) {
    $helper = [Windows.Interop.WindowInteropHelper]::new($window)
    $hwnd = $helper.EnsureHandle()
    [void][FrankFeedback]::SetWindowPos($hwnd, [IntPtr](-1), $x, $y, $w, $h, 0x10)
    if (-not $window.IsVisible) { $window.Show() }
    # Win32 places the HWND in physical pixels. WPF can retain the host monitor's DPI.
    $dpi = [Windows.Media.VisualTreeHelper]::GetDpi($window)
    $scaleX = $scale / $dpi.DpiScaleX
    $scaleY = $scale / $dpi.DpiScaleY
    $transform = $window.Content.LayoutTransform.Value
    if ($transform.M11 -ne $scaleX -or $transform.M22 -ne $scaleY) {
        $window.Content.LayoutTransform = [Windows.Media.ScaleTransform]::new($scaleX, $scaleY)
    }
}

function Save-Evidence($window, [string]$name) {
    if (-not $EvidenceDirectory -or $captures.ContainsKey($name)) { return }
    $window.UpdateLayout()
    $dpi = [Windows.Media.VisualTreeHelper]::GetDpi($window)
    $width = [int][Math]::Ceiling($window.ActualWidth * $dpi.DpiScaleX)
    $height = [int][Math]::Ceiling($window.ActualHeight * $dpi.DpiScaleY)
    if ($width -lt 1 -or $height -lt 1) { return }
    $image = [Windows.Media.Imaging.RenderTargetBitmap]::new(
        $width, $height, $dpi.PixelsPerInchX, $dpi.PixelsPerInchY, [Windows.Media.PixelFormats]::Pbgra32)
    $image.Render($window)
    $encoder = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($image))
    $path = Join-Path $EvidenceDirectory "$name.png"
    $stream = [IO.File]::Open($path, [IO.FileMode]::CreateNew)
    try { $encoder.Save($stream) } finally { $stream.Dispose() }
    $rect = New-Object FrankFeedback+Rect
    $hwnd = [Windows.Interop.WindowInteropHelper]::new($window).Handle
    if ([FrankFeedback]::GetWindowRect($hwnd, [ref]$rect)) {
        $metadata = @{ x = $rect.Left; y = $rect.Top; width = $width; height = $height
            styles = [FrankFeedback]::GetWindowLong($hwnd, -20); reducedMotion = $reducedMotion }
        [IO.File]::WriteAllText("$path.json", ($metadata | ConvertTo-Json -Compress))
    }
    $captures[$name] = $true
}

$script:lastTracking = 0.0
$timer.Add_Tick({
    try {
        $now = $clock.Elapsed.TotalSeconds
        if ($taskOwner -and $taskOwner.HasExited) {
            $app.Shutdown()
            return
        }
        $lines = @()
        try {
            $stream = [IO.File]::Open($Events, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
            $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::UTF8)
            try { $lines = @($reader.ReadToEnd().Split([string[]]@("`r`n", "`n"), [StringSplitOptions]::RemoveEmptyEntries)) }
            finally { $reader.Dispose() }
        }
        catch [IO.IOException] {}
        while ($lastLine -lt $lines.Count) {
            try { $event = ConvertFrom-Json -InputObject $lines[$lastLine] -ErrorAction Stop }
            catch { break }
            $script:lastLine++
            if ($event.phase -eq 'foreground') { continue }
            if ($taskOwner -and $event.phase -eq 'bind') {
                $script:target = [IntPtr][long]$event.windowId
                $script:targetOwner = [int]$event.processId
                $script:ring = $null
                continue
            }
            $script:lastEvent = $now
            $script:phase = $event.phase
            $label.Text = [string]$event.message
            $script:labelAt = $now
            if ($phase -eq 'pressed' -and $event.action -in 'click','tray-open','tray-menu','tray-select') {
                $script:clickAt = $now
            }
            if ($phase -eq 'focus') {
                $script:ring = $event
                $script:ringAt = $now
                $script:frame++
            } elseif ($phase -eq 'pressed' -and $ring) {
                $script:ringAt = $now
            } elseif ($phase -in 'failure','cancel','success') {
                $script:ring = $null
                $script:terminalElapsed = if ($null -ne $event.elapsedSeconds) {
                    [double]$event.elapsedSeconds
                } else {
                    ([Diagnostics.Stopwatch]::GetTimestamp() - $StartedTick) / [Diagnostics.Stopwatch]::Frequency
                }
                $script:finishAt = $now + $(if ($phase -eq 'success') { 2 } else { 4 })
            }
        }
        $pidOfWindow = 0
        [void][FrankFeedback]::GetWindowThreadProcessId($target, [ref]$pidOfWindow)
        $bound = $pidOfWindow -ne 0 -and $pidOfWindow -eq $targetOwner
        if (($null -ne $finishAt -and $now -ge $finishAt) -or
            (!$taskOwner -and (!$bound -or $now - $lastEvent -gt 90))) {
            $app.Shutdown()
            return
        }
        if ($bound) { $script:monitor = [FrankFeedback]::MonitorFromWindow($target, 2) }
        if ($monitor -eq [IntPtr]::Zero) { return }
        $info = New-Object FrankFeedback+MonitorInfo
        $info.Size = [Runtime.InteropServices.Marshal]::SizeOf($info)
        if (-not [FrankFeedback]::GetMonitorInfo($monitor, [ref]$info)) { return }
        $dpiX = [uint32]96
        $dpiY = [uint32]96
        [void][FrankFeedback]::GetDpiForMonitor($monitor, 0, [ref]$dpiX, [ref]$dpiY)
        $scale = $dpiX / 96.0
        $margin = [int](12 * $scale)
        $statusScale = [Math]::Min($scale, ($info.Work.Right - $info.Work.Left - 2 * $margin) / 440.0)
        $width = [int](440 * $statusScale)
        $height = [int](44 * $statusScale)
        Place $statusWindow ([int](($info.Work.Left + $info.Work.Right - $width) / 2)) ($info.Work.Top + $margin) $width $height $statusScale
        $seconds = [int][Math]::Floor($(if ($null -ne $terminalElapsed) { $terminalElapsed } else {
            ([Diagnostics.Stopwatch]::GetTimestamp() - $StartedTick) / [Diagnostics.Stopwatch]::Frequency
        }))
        $elapsedLabel.Text = '{0:00}:{1:00}' -f [Math]::Floor($seconds / 60), ($seconds % 60)
        $label.Opacity = if ($reducedMotion) { 1 } else { 0.8 + 0.2 * [Math]::Min(1, ($now - $labelAt) / 0.18) }
        $capsule.Update($phase, $now, $reducedMotion)
        $cursor = New-Object FrankFeedback+Point
        if ($null -eq $terminalElapsed -and [FrankFeedback]::GetCursorPos([ref]$cursor)) {
            $pointerDpi = [uint32]96
            $pointerDpiY = [uint32]96
            $pointerMonitor = [FrankFeedback]::MonitorFromPoint($cursor, 2)
            [void][FrankFeedback]::GetDpiForMonitor($pointerMonitor, 0, [ref]$pointerDpi, [ref]$pointerDpiY)
            $diameter = [int](36 * $pointerDpi / 96)
            $half = [int]($diameter / 2)
            $pointerScale = $pointerDpi / 96.0
            $clickAge = $now - $clickAt
            $halo.Update($now, $clickAge, $reducedMotion)
            if (!$reducedMotion -and $wake.Track($cursor.X, $cursor.Y, $pointerScale, $now, $clickAge)) {
                $radius = [int](72 * $pointerScale)
                Place $wakeWindow ($cursor.X - $radius) ($cursor.Y - $radius) (2*$radius) (2*$radius) $pointerScale
            } elseif ($wakeWindow.IsVisible) { $wakeWindow.Hide() }
            Place $pointerWindow ($cursor.X - $half) ($cursor.Y - $half) $diameter $diameter $pointerScale
        } else {
            $pointerWindow.Hide()
            $wakeWindow.Hide()
        }
        if ($ReadyFile -and !$script:ready -and $statusWindow.IsVisible -and $pointerWindow.IsVisible) {
            [IO.File]::WriteAllText($ReadyFile, 'ready')
            $script:ready = $true
        }
        if ($EvidenceDirectory -and ($now - $lastTracking -ge 0.10)) {
            $script:lastTracking = $now
            $pointer = New-Object FrankFeedback+Rect
            $pointerHandle = [Windows.Interop.WindowInteropHelper]::new($pointerWindow).Handle
            $pointerVisible = $pointerWindow.IsVisible -and [FrankFeedback]::GetWindowRect($pointerHandle, [ref]$pointer)
            $sample = @{
                ms = [int]($now * 1000); phase = $phase; statusVisible = $statusWindow.IsVisible
                mouseX = $cursor.X; mouseY = $cursor.Y; pointerVisible = [bool]$pointerVisible
                ringX = if ($pointerVisible) { ($pointer.Left + $pointer.Right) / 2 } else { $null }
                ringY = if ($pointerVisible) { ($pointer.Top + $pointer.Bottom) / 2 } else { $null }
            }
            [IO.File]::AppendAllText((Join-Path $EvidenceDirectory 'tracking.jsonl'), ($sample | ConvertTo-Json -Compress) + [Environment]::NewLine)
        }
        if ($phase -in 'decide','verify','success','failure','fallback','wait','cancel') { Save-Evidence $statusWindow "status-$phase" }
        if ($pointerWindow.IsVisible -and $clickAge -ge 0 -and $clickAge -lt 0.16) {
            Save-Evidence $pointerWindow 'pointer-click'
        }
        if ($wakeWindow.IsVisible -and $clickAge -ge 0.12 -and $clickAge -lt 0.49) {
            Save-Evidence $wakeWindow 'pointer-ripple'
        }
        if ($phase -eq 'decide') {
            Save-Evidence $pointerWindow 'pointer'
            if ($now - $lastEvent -ge 0.7) { Save-Evidence $statusWindow 'status-decide-later' }
        }

        if (-not $ring -or !$bound -or [FrankFeedback]::IsIconic($target)) {
            $focusWindow.Hide()
            return
        }
        $age = $now - $ringAt
        $pressed = $phase -ne 'focus'
        if ($age -gt 2 -or ($pressed -and $age -gt 0.55)) {
            $script:ring = $null
            $focusWindow.Hide()
            return
        }
        $bounds = New-Object FrankFeedback+Rect
        if (-not [FrankFeedback]::GetWindowRect($target, [ref]$bounds) -or
            $ring.windowWidth -ne ($bounds.Right - $bounds.Left) -or
            $ring.windowHeight -ne ($bounds.Bottom - $bounds.Top) -or
            $ring.dpi -ne [FrankFeedback]::GetDpiForWindow($target)) {
            $script:ring = $null
            $focusWindow.Hide()
            return
        }
        # A point click already has a halo. Keep the focus evidence without drawing a second box over it.
        if ($ring.action -eq 'click') {
            $focusWindow.Hide()
            if (!$pressed -and $pointerWindow.IsVisible) {
                Save-Evidence $statusWindow "step-$frame-status"
                Save-Evidence $pointerWindow "step-$frame-focus"
                Save-Evidence $pointerWindow "step-$frame-pointer"
            }
            return
        }
        $pad = if ($reducedMotion) { 4 } elseif ($pressed) { 4 + [int]($age * 18) } else { 4 + [int](4 * [Math]::Max(0, 1 - $age * 6)) }
        $outline.Opacity = if ($pressed -and -not $reducedMotion) { [Math]::Max(0, 1 - $age / 0.55) } else { 1 }
        Place $focusWindow ($bounds.Left + $ring.x - $pad) ($bounds.Top + $ring.y - $pad) ($ring.width + 2*$pad) ($ring.height + 2*$pad) $scale
        if ($phase -eq 'focus') {
            Save-Evidence $statusWindow "step-$frame-status"
            Save-Evidence $focusWindow "step-$frame-focus"
            Save-Evidence $pointerWindow "step-$frame-pointer"
        }
    } catch {
        [IO.File]::WriteAllText("$Events.error", $_.ToString())
        $app.Shutdown(1)
    }
})
$timer.Start()
[void]$app.Run()
if ($Transient) {
    foreach ($file in @($Events,$ReadyFile) | Where-Object { $_ }) {
        if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file }
    }
}
