<# :
@echo off
set "DESKPAINT=%~f0"
powershell -NoProfile -WindowStyle Hidden -Command "Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile -STA -Command . ([scriptblock]::Create([IO.File]::ReadAllText($env:DESKPAINT)))'"
exit
#>
# Desktop Paint: draw and type on the Windows desktop. Nothing is installed.
# Your drawing is saved in %APPDATA%\DesktopPaint. Delete that folder and this file to remove everything.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$isNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'DesktopPaint_SingleInstance', [ref]$isNew)
if (-not $isNew) { exit }

try {
Add-Type -Namespace DeskPaint -Name Native -MemberDefinition @'
[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
[DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
[DllImport("kernel32.dll")] public static extern bool FreeConsole();
public static double[] Smooth(double[] v, int passes) {
    for (int k = 0; k < passes; k++) {
        double prev = v[0];
        for (int i = 1; i < v.Length - 1; i++) {
            double cur = v[i];
            v[i] = (prev + 2 * cur + v[i + 1]) / 4;
            prev = cur;
        }
    }
    return v;
}
'@

# Let go of the hidden console, it is not needed
[void][DeskPaint.Native]::FreeConsole()

$dir = Join-Path $env:APPDATA 'DesktopPaint'
[void][IO.Directory]::CreateDirectory($dir)
$inkFile  = Join-Path $dir 'drawing.isf'
$textFile = Join-Path $dir 'text.json'
$barFile  = Join-Path $dir 'toolbar.json'

[xml]$pageXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Desktop Paint" WindowStyle="None" AllowsTransparency="True" Background="{x:Null}"
        ResizeMode="NoResize" ShowInTaskbar="False" WindowStartupLocation="Manual">
  <Grid>
    <InkCanvas x:Name="Ink" Background="#01000000"/>
    <Canvas x:Name="Notes"/>
  </Grid>
</Window>
'@

[xml]$barXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Desktop Paint" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        FontFamily="Segoe UI" ResizeMode="NoResize" Topmost="True" ShowInTaskbar="False"
        SizeToContent="WidthAndHeight" WindowStartupLocation="Manual">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="#FFF1F2F6"/>
      <Setter Property="Background" Value="#00FFFFFF"/>
      <Setter Property="Padding" Value="8"/>
      <Setter Property="Margin" Value="2"/>
      <Setter Property="FontSize" Value="13.5"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="HorizontalContentAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Border Background="{TemplateBinding Background}" CornerRadius="11"/>
              <Border x:Name="Glow" Background="White" CornerRadius="11" Opacity="0"/>
              <ContentPresenter Margin="{TemplateBinding Padding}" VerticalAlignment="Center"
                                HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Glow" Property="Opacity" Value="0.12"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Glow" Property="Opacity" Value="0.24"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="MenuItem" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="Margin" Value="2,1"/>
      <Setter Property="MinWidth" Value="112"/>
      <Setter Property="HorizontalContentAlignment" Value="Left"/>
    </Style>
    <Style TargetType="Slider">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Slider">
            <Grid Background="Transparent">
              <Border x:Name="Line" Height="4" CornerRadius="2" Background="#38FFFFFF" VerticalAlignment="Center"/>
              <Track x:Name="PART_Track" Orientation="{TemplateBinding Orientation}">
                <Track.Thumb>
                  <Thumb Cursor="Hand">
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Ellipse Width="16" Height="16" Fill="White"/>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
              </Track>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="Orientation" Value="Vertical">
                <Setter TargetName="Line" Property="Height" Value="Auto"/>
                <Setter TargetName="Line" Property="Width" Value="4"/>
                <Setter TargetName="Line" Property="VerticalAlignment" Value="Stretch"/>
                <Setter TargetName="Line" Property="HorizontalAlignment" Value="Center"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Grid x:Name="Frame" Margin="14" Cursor="SizeAll" HorizontalAlignment="Left" VerticalAlignment="Top">
    <Border Background="#FF23252D" CornerRadius="17">
      <Border.Effect><DropShadowEffect BlurRadius="14" ShadowDepth="2" Direction="270" Opacity="0.45"/></Border.Effect>
    </Border>
    <Border CornerRadius="17" BorderThickness="1" BorderBrush="#30FFFFFF" Padding="5">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
          <GradientStop Color="#FF32353F" Offset="0"/><GradientStop Color="#FF23252D" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
    <StackPanel x:Name="Body">
    <StackPanel x:Name="Row" Orientation="Horizontal" HorizontalAlignment="Left" VerticalAlignment="Top">
      <Button x:Name="BMouse" ToolTip="Mouse: use the computer normally (Esc)">
        <Canvas Width="24" Height="24">
          <Path Data="M 6,4 L 6,18.5 L 10,15 L 12.6,20.6 L 14.8,19.6 L 12.3,14.2 L 17.4,13.8 Z" Fill="#FFF1F2F6" Stroke="#FFF1F2F6" StrokeThickness="1.4" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        </Canvas>
      </Button>
      <Button x:Name="BDraw" ToolTip="Pencil: press for colors and size">
        <Canvas Width="24" Height="24">
          <Path Data="M 7.4,12.6 L 15.8,4.2 L 19.8,8.2 L 11.4,16.6 Z" Fill="#FFF1F2F6" Stroke="#FFF1F2F6" StrokeThickness="1.4" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
          <Path x:Name="Tip" Data="M 4,20 L 6.4,13.6 L 10.4,17.6 Z" Fill="#FFFF5A5F" Stroke="#FFF1F2F6" StrokeThickness="0.7" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        </Canvas>
      </Button>
      <Button x:Name="BErase" ToolTip="Eraser: touch a line or some text to remove it">
        <Canvas Width="24" Height="24">
          <Path Data="M 9,18 L 4,13 L 13,4 L 20,11 L 13,18 Z" Fill="#FFF1F2F6" Stroke="#FFF1F2F6" StrokeThickness="1.4" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
          <Path Data="M 9,18 L 4,13 L 8,9 L 15,16 L 13,18 Z" Fill="#FFFF9EB0" Stroke="#FFFF9EB0" StrokeThickness="1.4" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
          <Path Data="M 9,21 L 20,21" Stroke="#FFF1F2F6" StrokeThickness="1.8" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        </Canvas>
      </Button>
      <Border x:Name="Sep" Background="#2CFFFFFF"/>
      <Button x:Name="BTurn" ToolTip="Turn vertical">
        <Canvas Width="24" Height="24">
          <Path Data="M 19,12 A 7,7 0 1 1 16.95,7.05" Stroke="#FFF1F2F6" StrokeThickness="2" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
          <Path Data="M 17.8,2.8 L 17.8,7.8 L 12.8,7.8" Stroke="#FFF1F2F6" StrokeThickness="2" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        </Canvas>
      </Button>
      <Button x:Name="BClose" ToolTip="Close (your drawing is saved)">
        <Canvas Width="24" Height="24">
          <Path Data="M 7,7 L 17,17 M 17,7 L 7,17" Stroke="#FFFF8080" StrokeThickness="2.2" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        </Canvas>
      </Button>
      <Button x:Name="BMore" ToolTip="More">
        <Canvas Width="24" Height="24">
          <Ellipse Canvas.Left="3.6" Canvas.Top="10.2" Width="3.6" Height="3.6" Fill="#FFF1F2F6"/>
          <Ellipse Canvas.Left="10.2" Canvas.Top="10.2" Width="3.6" Height="3.6" Fill="#FFF1F2F6"/>
          <Ellipse Canvas.Left="16.8" Canvas.Top="10.2" Width="3.6" Height="3.6" Fill="#FFF1F2F6"/>
        </Canvas>
      </Button>
      <Thumb x:Name="Grip" Width="16" Margin="2" Cursor="SizeNWSE" Focusable="False" ToolTip="Drag to resize">
        <Thumb.Template>
          <ControlTemplate TargetType="Thumb">
            <Grid Background="Transparent">
              <Path Data="M 1,9 L 9,1 M 6,9 L 9,6" Stroke="#80FFFFFF" StrokeThickness="1.6"
                    StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                    HorizontalAlignment="Right" VerticalAlignment="Bottom" Margin="0,0,3,3"/>
            </Grid>
          </ControlTemplate>
        </Thumb.Template>
      </Thumb>
    </StackPanel>
    <StackPanel x:Name="PColors" Visibility="Collapsed" Orientation="Horizontal">
      <StackPanel x:Name="Colors" Orientation="Horizontal" HorizontalAlignment="Center" VerticalAlignment="Center"/>
      <Slider x:Name="Size" Width="90" Minimum="2" Maximum="30" Value="5" Margin="8" IsMoveToPointEnabled="True"
              HorizontalAlignment="Center" VerticalAlignment="Center" Focusable="False" ToolTip="Pen and text size"/>
    </StackPanel>
    <StackPanel x:Name="PMore" Visibility="Collapsed" HorizontalAlignment="Left">
      <Button x:Name="BText" Style="{StaticResource MenuItem}" Content="Write" ToolTip="Click anywhere, then type"/>
      <Button x:Name="BMove" Style="{StaticResource MenuItem}" Content="Move" ToolTip="Drag to move, pull the handles to resize. Scroll over text to resize it"/>
      <Button x:Name="BUndo" Style="{StaticResource MenuItem}" Content="Undo" ToolTip="Ctrl+Z"/>
      <Button x:Name="BClear" Style="{StaticResource MenuItem}" Content="Clear"/>
    </StackPanel>
    </StackPanel>
    </Border>
  </Grid>
</Window>
'@

$page  = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $pageXaml))
$bar   = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $barXaml))
$ink   = $page.FindName('Ink')
$notes = $page.FindName('Notes')
$size  = $bar.FindName('Size')
$modeButtons = @{ Mouse = $bar.FindName('BMouse'); Draw = $bar.FindName('BDraw'); Text = $bar.FindName('BText'); Erase = $bar.FindName('BErase'); Move = $bar.FindName('BMove') }

$frame = $bar.FindName('Frame')
$zoom  = New-Object Windows.Media.ScaleTransform 1, 1
$frame.LayoutTransform = $zoom

$st = @{ Drag = $null; Vertical = $false; HomeX = $null; HomeY = $null; Gripping = $false; Mode = 'Draw'; Color = '#FFFF5A5F'; Busy = $false; Undo = (New-Object System.Collections.Stack) }

function New-Brush($hex) { New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($hex)) }

function Save-All {
    try {
        $fs = [IO.File]::Create($inkFile)
        try { $ink.Strokes.Save($fs) } finally { $fs.Dispose() }
        $list = @(foreach ($n in $notes.Children) {
            if ($n.Text.Trim()) {
                @{ x = [Windows.Controls.Canvas]::GetLeft($n); y = [Windows.Controls.Canvas]::GetTop($n)
                   text = $n.Text; color = $n.Foreground.Color.ToString(); size = $n.FontSize }
            }
        })
        [IO.File]::WriteAllText($textFile, (ConvertTo-Json -InputObject $list))
        [IO.File]::WriteAllText($barFile, (ConvertTo-Json @{ left = $st.HomeX; top = $st.HomeY; scale = $zoom.ScaleX; vertical = $st.Vertical }))
    } catch { }
}

# Save shortly after the last change
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(800)
$timer.Add_Tick({
    # Never save in the middle of a line, it would make the pencil stutter
    if ([Windows.Input.Mouse]::LeftButton -eq 'Pressed') { return }
    $timer.Stop(); Save-All
})
function Request-Save { $timer.Stop(); $timer.Start() }

function Set-Pen {
    $da = New-Object Windows.Ink.DrawingAttributes
    $da.Color = [Windows.Media.ColorConverter]::ConvertFromString($st.Color)
    $da.Width = $size.Value; $da.Height = $size.Value; $da.FitToCurve = $true
    $ink.DefaultDrawingAttributes = $da
    $bar.FindName('Tip').Fill = New-Brush $st.Color
}

# Only one panel (colors or the menu) is open at a time; '' closes both
function Show-Panel($name) {
    foreach ($k in 'PColors', 'PMore') {
        $bar.FindName($k).Visibility = if ($k -eq $name) { 'Visible' } else { 'Collapsed' }
    }
}

# Panels open below a horizontal bar and beside a vertical one
function Set-Layout($vertical) {
    $st.Vertical = [bool]$vertical
    $along  = if ($vertical) { 'Vertical' } else { 'Horizontal' }
    $across = if ($vertical) { 'Horizontal' } else { 'Vertical' }
    $bar.FindName('Body').Orientation = $across
    foreach ($k in 'Row', 'PColors', 'Colors') { $bar.FindName($k).Orientation = $along }
    $gap = if ($vertical) { New-Object Windows.Thickness 6, 0, 0, 0 } else { New-Object Windows.Thickness 0, 6, 0, 0 }
    foreach ($k in 'PColors', 'PMore') { $bar.FindName($k).Margin = $gap }
    $size.Orientation = $along
    $sep = $bar.FindName('Sep')
    if ($vertical) { $sep.Width = [double]::NaN; $sep.Height = 1; $sep.Margin = New-Object Windows.Thickness 8, 4, 8, 4 }
    else           { $sep.Height = [double]::NaN; $sep.Width = 1; $sep.Margin = New-Object Windows.Thickness 4, 8, 4, 8 }
    $g = $bar.FindName('Grip')
    if ($vertical) { $size.Width = [double]::NaN; $size.Height = 90; $g.Width = [double]::NaN; $g.Height = 16 }
    else           { $size.Height = [double]::NaN; $size.Width = 90; $g.Height = [double]::NaN; $g.Width = 16 }
    $bar.FindName('BTurn').ToolTip = if ($vertical) { 'Turn horizontal' } else { 'Turn vertical' }
}

# Nudge the bar when an open panel would leave the screen; it returns when the panel closes
function Update-BarPlace {
    if ($null -eq $st.HomeX -or $st.Gripping) { return }
    $bar.Left = [Math]::Max($page.Left - 14, [Math]::Min($st.HomeX, $page.Left + $page.Width - $bar.ActualWidth + 14))
    $bar.Top  = [Math]::Max($page.Top - 14,  [Math]::Min($st.HomeY, $page.Top + $page.Height - $bar.ActualHeight + 14))
}

function Raise-Bar {
    $h = (New-Object Windows.Interop.WindowInteropHelper $bar).Handle
    if ($h -ne [IntPtr]::Zero) { [void][DeskPaint.Native]::SetWindowPos($h, [IntPtr](-1), 0, 0, 0, 0, 0x13) }
}

function Set-Mode($mode) {
    $st.Mode = $mode
    foreach ($k in $modeButtons.Keys) {
        $modeButtons[$k].Background = New-Brush $(if ($k -eq $mode) { '#FF5B7CFA' } else { '#00FFFFFF' })
    }
    if ($mode -in 'Text', 'Move') { $bar.FindName('BMore').Background = New-Brush '#FF5B7CFA' }
    else { $bar.FindName('BMore').Background = New-Brush '#00FFFFFF' }
    $ink.EditingMode = switch ($mode) { 'Draw' { 'Ink' } 'Erase' { 'EraseByStroke' } 'Move' { 'Select' } default { 'None' } }
    $ink.Cursor = switch ($mode) { 'Text' { [Windows.Input.Cursors]::IBeam } 'Draw' { [Windows.Input.Cursors]::Pen } default { $null } }
    $ink.UseCustomCursor = ($mode -in 'Text', 'Draw')
    $notes.IsHitTestVisible = ($mode -in 'Text', 'Erase', 'Move')
    foreach ($n in $notes.Children) { $n.Cursor = if ($mode -eq 'Move') { [Windows.Input.Cursors]::SizeAll } else { $null } }
    # Start with the whole drawing selected, handles showing
    if ($mode -eq 'Move' -and $ink.Strokes.Count) { $ink.Select($ink.Strokes) }

    $h = (New-Object Windows.Interop.WindowInteropHelper $page).Handle
    if ($h -eq [IntPtr]::Zero) { return }
    $style = [DeskPaint.Native]::GetWindowLong($h, -20) -bor 0x80
    if ($mode -eq 'Mouse') {
        # Clicks pass through, and the drawing sits behind all windows
        [Windows.Input.Keyboard]::ClearFocus()
        [void][DeskPaint.Native]::SetWindowLong($h, -20, ($style -bor 0x20))
        $page.Topmost = $false
        [void][DeskPaint.Native]::SetWindowPos($h, [IntPtr]1, 0, 0, 0, 0, 0x13)
    } else {
        [void][DeskPaint.Native]::SetWindowLong($h, -20, ($style -band (-bnot 0x20)))
        $page.Topmost = $true
        [void]$page.Activate()
    }
    Raise-Bar
}

function Add-Note($x, $y, $text, $color, $fontSize) {
    $t = New-Object Windows.Controls.TextBox
    $t.Background = [Windows.Media.Brushes]::Transparent
    $t.BorderThickness = New-Object Windows.Thickness 0
    $t.Foreground = New-Brush $color
    $t.CaretBrush = New-Brush $color
    $t.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI'
    $t.FontSize = $fontSize
    $t.MinWidth = 30
    $t.AcceptsReturn = $true
    $t.Text = $text
    [Windows.Controls.Canvas]::SetLeft($t, $x)
    [Windows.Controls.Canvas]::SetTop($t, $y)
    $t.Add_TextChanged({ Request-Save })
    $t.Add_LostKeyboardFocus({ param($o, $e)
        if (-not $o.Text.Trim()) { $notes.Children.Remove($o) }
    })
    $t.Add_PreviewMouseDown({ param($o, $e)
        if ($st.Mode -eq 'Erase') {
            $e.Handled = $true
            $notes.Children.Remove($o)
            $st.Undo.Push(@{ NotesRemoved = @($o) })
            Request-Save
        }
        elseif ($st.Mode -eq 'Move' -and $e.ChangedButton -eq 'Left') {
            $e.Handled = $true
            $p = $e.GetPosition($notes)
            $l = [Windows.Controls.Canvas]::GetLeft($o); $tp = [Windows.Controls.Canvas]::GetTop($o)
            $st.Drag = @{ Note = $o; X = $l; Y = $tp; DX = $p.X - $l; DY = $p.Y - $tp; Size = $o.FontSize }
            [void]$o.CaptureMouse()
        }
    })
    $t.Add_PreviewMouseMove({ param($o, $e)
        if ($st.Drag -and $st.Drag.Note -eq $o) {
            $e.Handled = $true
            $p = $e.GetPosition($notes)
            [Windows.Controls.Canvas]::SetLeft($o, $p.X - $st.Drag.DX)
            [Windows.Controls.Canvas]::SetTop($o, $p.Y - $st.Drag.DY)
        }
    })
    $t.Add_PreviewMouseLeftButtonUp({ param($o, $e)
        if ($st.Drag) {
            $e.Handled = $true
            $st.Undo.Push(@{ NoteBefore = $st.Drag })
            $st.Drag = $null
            $o.ReleaseMouseCapture()
            Request-Save
        }
    })
    $t.Add_PreviewMouseWheel({ param($o, $e)
        if ($st.Mode -eq 'Move' -and -not $st.Drag) {
            $e.Handled = $true
            $st.Undo.Push(@{ NoteBefore = @{ Note = $o; X = [Windows.Controls.Canvas]::GetLeft($o); Y = [Windows.Controls.Canvas]::GetTop($o); Size = $o.FontSize } })
            $factor = if ($e.Delta -gt 0) { 1.1 } else { 1 / 1.1 }
            $o.FontSize = [Math]::Max(8, [Math]::Min(300, $o.FontSize * $factor))
            Request-Save
        }
    })
    [void]$notes.Children.Add($t)
    return $t
}

function Invoke-Undo {
    if ($st.Undo.Count -eq 0) { return }
    $u = $st.Undo.Pop()
    $st.Busy = $true
    try {
        if ($u.Added   -and $u.Added.Count)   { foreach ($k in @($u.Added)) { [void]$ink.Strokes.Remove($k) } }
        if ($u.Removed -and $u.Removed.Count) { foreach ($k in @($u.Removed)) { $ink.Strokes.Add($k) } }
        foreach ($n in $u.NotesRemoved) { if ($n -and -not $notes.Children.Contains($n)) { [void]$notes.Children.Add($n) } }
        if ($u.NoteBefore) {
            $b = $u.NoteBefore
            [Windows.Controls.Canvas]::SetLeft($b.Note, $b.X); [Windows.Controls.Canvas]::SetTop($b.Note, $b.Y)
            $b.Note.FontSize = $b.Size
        }
        if ($u.Moved) {
            $u.Moved.Transform($u.Back, $false)
            if ($st.Mode -eq 'Move') { $ink.Select($u.Moved) }
        }
        if ($u.NoteAdded) { $notes.Children.Remove($u.NoteAdded) }
    } finally { $st.Busy = $false }
    Request-Save
}

# Load the last drawing
if (Test-Path -LiteralPath $inkFile) {
    try {
        $fs = [IO.File]::OpenRead($inkFile)
        try { if ($fs.Length) { $ink.Strokes = New-Object Windows.Ink.StrokeCollection $fs } } finally { $fs.Dispose() }
    } catch { Copy-Item -LiteralPath $inkFile "$inkFile.bad" -Force }
}
if (Test-Path -LiteralPath $textFile) {
    try {
        $saved = ConvertFrom-Json ([IO.File]::ReadAllText($textFile))
        foreach ($n in $saved) { [void](Add-Note $n.x $n.y $n.text $n.color $n.size) }
    } catch { Copy-Item -LiteralPath $textFile "$textFile.bad" -Force }
}
$timer.Stop()

$ink.Strokes.Add_StrokesChanged({ param($o, $e)
    if (-not $st.Busy) { $st.Undo.Push(@{ Added = $e.Added; Removed = $e.Removed }) }
    Request-Save
})

# Take the shake out of each finished line; its two ends stay where they were
$ink.Add_StrokeCollected({ param($o, $e)
    $pts = $e.Stroke.StylusPoints.Clone()
    $n = $pts.Count
    if ($n -lt 5) { return }
    $xs = New-Object 'double[]' $n; $ys = New-Object 'double[]' $n
    for ($i = 0; $i -lt $n; $i++) { $q = $pts[$i]; $xs[$i] = $q.X; $ys[$i] = $q.Y }
    $xs = [DeskPaint.Native]::Smooth($xs, 4); $ys = [DeskPaint.Native]::Smooth($ys, 4)
    for ($i = 1; $i -lt $n - 1; $i++) { $q = $pts[$i]; $q.X = $xs[$i]; $q.Y = $ys[$i]; $pts[$i] = $q }
    $e.Stroke.StylusPoints = $pts
})

# With a pen or touch screen, start drawing at once instead of waiting for a long press
[Windows.Input.Stylus]::SetIsPressAndHoldEnabled($ink, $false)
[Windows.Input.Stylus]::SetIsFlicksEnabled($ink, $false)
[Windows.Input.Stylus]::SetIsTapFeedbackEnabled($ink, $false)

# Remember how to reverse a move or resize of drawn lines
$beforeChange = { param($o, $e)
    $a = $e.OldRectangle; $b = $e.NewRectangle
    $sx = if ($b.Width -gt 0) { $a.Width / $b.Width } else { 1 }
    $sy = if ($b.Height -gt 0) { $a.Height / $b.Height } else { 1 }
    $back = New-Object Windows.Media.Matrix $sx, 0, 0, $sy, ($a.X - $b.X * $sx), ($a.Y - $b.Y * $sy)
    $st.Undo.Push(@{ Moved = $ink.GetSelectedStrokes(); Back = $back })
}
$ink.Add_SelectionMoving($beforeChange)
$ink.Add_SelectionResizing($beforeChange)
$ink.Add_SelectionMoved({ Request-Save })
$ink.Add_SelectionResized({ Request-Save })

$ink.Add_PreviewMouseLeftButtonDown({ param($o, $e)
    if ($st.Mode -ne 'Text') { return }
    $p = $e.GetPosition($notes)
    $e.Handled = $true
    $fontSize = 14 + $size.Value * 2
    $t = Add-Note $p.X ($p.Y - $fontSize * 0.7) '' $st.Color $fontSize
    $st.Undo.Push(@{ NoteAdded = $t })
    $t.UpdateLayout()
    [void]$t.Focus()
})

foreach ($hex in '#FFFF5A5F', '#FFFFC145', '#FF3DCB7F', '#FF4C9BFF', '#FFB07CFF', '#FFFFFFFF', '#FF000000') {
    $c = New-Object Windows.Controls.Border
    # A color dot with a ring around the chosen one
    $c.Width = 28; $c.Height = 28; $c.CornerRadius = New-Object Windows.CornerRadius 14
    $c.Margin = New-Object Windows.Thickness 1
    $c.Padding = New-Object Windows.Thickness 2
    $c.BorderThickness = New-Object Windows.Thickness 2
    $c.Background = [Windows.Media.Brushes]::Transparent
    $dot = New-Object Windows.Shapes.Ellipse
    $dot.Fill = New-Brush $hex
    $dot.Stroke = New-Brush '#50FFFFFF'
    $dot.StrokeThickness = 1
    $c.Child = $dot
    $c.BorderBrush = New-Brush $(if ($hex -eq $st.Color) { '#FFFFFFFF' } else { '#00FFFFFF' })
    $c.Cursor = [Windows.Input.Cursors]::Hand
    $c.Tag = $hex
    $c.Add_MouseLeftButtonDown({ param($o, $e)
        $e.Handled = $true
        $st.Color = $o.Tag
        foreach ($b in $bar.FindName('Colors').Children) {
            $b.BorderBrush = New-Brush $(if ($b.Tag -eq $st.Color) { '#FFFFFFFF' } else { '#00FFFFFF' })
        }
        Set-Pen
        if ($st.Mode -ne 'Text') { Set-Mode 'Draw' }
    })
    [void]$bar.FindName('Colors').Children.Add($c)
}

$size.Add_ValueChanged({ Set-Pen })
$modeButtons.Mouse.Add_Click({ Show-Panel ''; Set-Mode 'Mouse' })
$modeButtons.Draw.Add_Click({
    $wasOpen = $st.Mode -eq 'Draw' -and $bar.FindName('PColors').Visibility -eq 'Visible'
    Set-Mode 'Draw'
    Show-Panel $(if ($wasOpen) { '' } else { 'PColors' })
})
$bar.FindName('BMore').Add_Click({
    Show-Panel $(if ($bar.FindName('PMore').Visibility -eq 'Visible') { '' } else { 'PMore' })
})
$bar.FindName('BTurn').Add_Click({ Show-Panel ''; Set-Layout (-not $st.Vertical); Request-Save })
$bar.Add_SizeChanged({ Update-BarPlace })
$modeButtons.Text.Add_Click({ Set-Mode 'Text'; Show-Panel 'PColors' })
$modeButtons.Move.Add_Click({ Show-Panel ''; Set-Mode 'Move' })
$modeButtons.Erase.Add_Click({ Show-Panel ''; Set-Mode 'Erase' })
$bar.FindName('BUndo').Add_Click({ Invoke-Undo })
$bar.FindName('BClear').Add_Click({
    $oldInk = $ink.Strokes.Clone(); $oldNotes = @($notes.Children)
    if ($oldInk.Count + $oldNotes.Count -eq 0) { return }
    $st.Busy = $true
    try { $ink.Strokes.Clear(); $notes.Children.Clear() } finally { $st.Busy = $false }
    # Older undo steps point at strokes that are gone
    $st.Undo.Clear()
    $st.Undo.Push(@{ Removed = $oldInk; NotesRemoved = $oldNotes })
    Request-Save
})
$bar.FindName('BClose').Add_Click({ $bar.Close() })
$frame.Add_MouseLeftButtonDown({ param($o, $e) if ($e.ButtonState -eq 'Pressed') { $bar.DragMove(); $st.HomeX = $bar.Left; $st.HomeY = $bar.Top; Request-Save } })

# Corner grip: the top-left corner stays put and the toolbar scales with the mouse
$grip = $bar.FindName('Grip')
function Get-GripPoint { $q = [Windows.Input.Mouse]::GetPosition($bar); if ($st.Vertical) { $q.Y - 14 } else { $q.X - 14 } }
$grip.Add_DragStarted({ $st.Gripping = $true; $st.GripAt = Get-GripPoint; $st.GripScale = $zoom.ScaleX })
$grip.Add_DragDelta({
    $new = [Math]::Max(0.5, [Math]::Min(3, $st.GripScale * (Get-GripPoint) / $st.GripAt))
    $zoom.ScaleX = $new; $zoom.ScaleY = $new
})
$grip.Add_DragCompleted({ $st.Gripping = $false; Update-BarPlace; Request-Save })

$keys = { param($o, $e)
    if ($e.Key -eq 'Escape') { $e.Handled = $true; Show-Panel ''; Set-Mode 'Mouse' }
    elseif ($e.Key -eq 'Z' -and [Windows.Input.Keyboard]::Modifiers -eq 'Control' -and
            -not ([Windows.Input.Keyboard]::FocusedElement -is [Windows.Controls.TextBox])) { $e.Handled = $true; Invoke-Undo }
}
$page.Add_PreviewKeyDown($keys)
$bar.Add_PreviewKeyDown($keys)

# Keep the toolbar reachable above the drawing
$page.Add_Activated({ [void]$page.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ Raise-Bar }) })
$page.Add_PreviewMouseDown({ Show-Panel '' })
$page.Add_PreviewMouseUp({ Raise-Bar })
$page.Add_Closed({ $bar.Close() })
$bar.Add_Closing({ $timer.Stop(); Save-All })

$sp = [Windows.SystemParameters]
$page.Left = $sp::VirtualScreenLeft; $page.Top = $sp::VirtualScreenTop
$page.Width = $sp::VirtualScreenWidth; $page.Height = $sp::VirtualScreenHeight

$place = $null
if (Test-Path -LiteralPath $barFile) {
    try {
        $place = ConvertFrom-Json ([IO.File]::ReadAllText($barFile))
        $k = [Math]::Max(0.5, [Math]::Min(3, [double]$place.scale))
        $zoom.ScaleX = $k; $zoom.ScaleY = $k
    } catch { $place = $null }
}

$bar.Add_ContentRendered({
    $st.HomeX = $sp::WorkArea.Left + ($sp::WorkArea.Width - $bar.ActualWidth) / 2
    $st.HomeY = $sp::WorkArea.Top + 12
    if ($place -and $null -ne $place.left -and $null -ne $place.top) { $st.HomeX = $place.left; $st.HomeY = $place.top }
    Update-BarPlace
    Set-Mode 'Draw'
})
Set-Layout ($place -and $place.vertical)
Set-Pen
$page.Show()
# A see-through window this big is copied from the graphics card on every frame.
# Drawing it on the processor updates only the part that changed.
$src = [Windows.Interop.HwndSource]::FromHwnd((New-Object Windows.Interop.WindowInteropHelper $page).Handle)
$src.CompositionTarget.RenderMode = [Windows.Interop.RenderMode]::SoftwareOnly
# Not ShowDialog: a modal toolbar would disable the drawing window
$bar.Add_Closed({ [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() })
$bar.Show()
# Started hidden, so make sure Windows does not hide our own two windows too
foreach ($w in $page, $bar) {
    [void][DeskPaint.Native]::ShowWindow((New-Object Windows.Interop.WindowInteropHelper $w).Handle, 5)
}
[Windows.Threading.Dispatcher]::Run()
}
catch {
    [void][Windows.MessageBox]::Show("Desktop Paint could not start:`n`n$($_.Exception.Message)", 'Desktop Paint')
}
finally { $mutex.ReleaseMutex() }
[Environment]::Exit(0)
