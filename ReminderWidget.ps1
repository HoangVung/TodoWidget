Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# P/Invoke for Console Hiding and Frosted Glass
$WinApiCode = @"
using System;
using System.Runtime.InteropServices;

public static class ConsoleHelper {
    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("kernel32.dll")]
    public static extern IntPtr GetConsoleWindow();
}

public enum AccentState {
    ACCENT_DISABLED = 0,
    ACCENT_ENABLE_GRADIENT = 1,
    ACCENT_ENABLE_TRANSPARENTGRADIENT = 2,
    ACCENT_ENABLE_BLURBEHIND = 3,
    ACCENT_ENABLE_ACRYLICBLURBEHIND = 4,
    ACCENT_INVALID_STATE = 5
}

[StructLayout(LayoutKind.Sequential)]
public struct AccentPolicy {
    public AccentState AccentState;
    public int AccentFlags;
    public int GradientColor;
    public int AnimationId;
}

[StructLayout(LayoutKind.Sequential)]
public struct WindowCompositionAttributeData {
    public int Attribute;
    public IntPtr Data;
    public int SizeOfData;
}

public static class WindowHelper {
    [DllImport("user32.dll")]
    public static extern int SetWindowCompositionAttribute(IntPtr hwnd, ref WindowCompositionAttributeData data);
}
"@

if (-not ([System.Management.Automation.PSTypeName]"ConsoleHelper").Type) {
    Add-Type -TypeDefinition $WinApiCode
}

# Hide console window immediately on startup
$consoleHwnd = [ConsoleHelper]::GetConsoleWindow()
if ($consoleHwnd -ne [IntPtr]::Zero) {
    [void][ConsoleHelper]::ShowWindow($consoleHwnd, 0) # 0 = SW_HIDE
}

# Paths
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $ScriptDir) { $ScriptDir = Get-Location }
$TasksPath = Join-Path $ScriptDir "tasks.json"
$SettingsPath = Join-Path $ScriptDir "settings.json"

. (Join-Path $ScriptDir "TaskStore.ps1")

function Show-TaskError ($Message) {
    $hint = "Đã dừng ghi công việc để giữ dữ liệu. Kiểm tra $TasksPath và bản dự phòng tasks.json.bak (nếu có), sau đó mở lại ứng dụng."
    [void][System.Windows.MessageBox]::Show("$Message`n`n$hint", "Reminder Widget", "OK", "Warning")
}

function Save-WidgetTasks {
    try {
        Save-Tasks $global:TasksList
    } catch {
        # Khôi phục giao diện từ lần đọc/ghi thành công gần nhất, không đọc lại tệp hỏng.
        $ListTasks.IsEnabled = $false
        $BtnAdd.IsEnabled = $false
        $TxtInput.IsEnabled = $false
        $global:TasksList = @()
        if ($null -ne $script:TaskStoreText) {
            $global:TasksList = @(ConvertFrom-TaskText $script:TaskStoreText)
        }
        Render-Tasks
        Show-TaskError "Không lưu được thay đổi. $($_.Exception.Message)"
    }
}

# Load Settings
function Load-Settings {
    if (Test-Path $SettingsPath) {
        try {
            Get-Content $SettingsPath -Raw | ConvertFrom-Json
        } catch {
            $null
        }
    }
}

# Save Settings
function Save-Settings ($left, $top, $width, $height) {
    @{
        Left = $left
        Top = $top
        Width = $width
        Height = $height
    } | ConvertTo-Json | Out-File $SettingsPath -Encoding utf8
}

# Theme Colors State (Highly transparent default values)
$global:CurrentThemeColors = @{
    Background = "#331A1E24"
    Border = "#55FFFFFF"
    Input = "#66242A32"
    Task = "#55242A32"
}

# XAML UI
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Reminder Widget" Width="300" Height="400"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="True" ResizeMode="NoResize">
    <Border Name="MainBorder" Background="#331A1E24" CornerRadius="12" BorderBrush="#55FFFFFF" BorderThickness="1.5">
        <Grid Margin="12">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
            </Grid.RowDefinitions>
 
            <!-- Header / Drag Area -->
            <Grid Grid.Row="0" Name="HeaderBar" Background="Transparent" Cursor="SizeAll" Margin="0,0,0,10">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock Text="Nhiệm vụ" Foreground="#FFFFFF" FontSize="14" FontWeight="SemiBold" VerticalAlignment="Center">
                    <TextBlock.Effect>
                        <DropShadowEffect BlurRadius="4" Color="Black" Direction="0" ShadowDepth="0" Opacity="0.6"/>
                    </TextBlock.Effect>
                </TextBlock>
                <Button Grid.Column="1" Name="BtnSettings" Content="⚙" Width="24" Height="24" Margin="0,0,6,0" Background="Transparent" Foreground="White" BorderThickness="0" FontSize="14" Cursor="Hand">
                    <Button.Effect>
                        <DropShadowEffect BlurRadius="4" Color="Black" Direction="0" ShadowDepth="0" Opacity="0.6"/>
                    </Button.Effect>
                    <Button.Style>
                        <Style TargetType="Button">
                            <Setter Property="Template">
                                <Setter.Value>
                                    <ControlTemplate TargetType="Button">
                                        <Border Background="{TemplateBinding Background}" CornerRadius="4">
                                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                    </ControlTemplate>
                                </Setter.Value>
                            </Setter>
                            <Style.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter Property="Background" Value="#44FFFFFF"/>
                                    <Setter Property="Foreground" Value="White"/>
                                </Trigger>
                            </Style.Triggers>
                        </Style>
                    </Button.Style>
                </Button>
                <Button Grid.Column="2" Name="BtnMinimize" Content="—" Width="24" Height="24" Margin="0,0,6,0" Background="Transparent" Foreground="White" BorderThickness="0" FontSize="14" FontWeight="Bold" Cursor="Hand">
                    <Button.Effect>
                        <DropShadowEffect BlurRadius="4" Color="Black" Direction="0" ShadowDepth="0" Opacity="0.6"/>
                    </Button.Effect>
                    <Button.Style>
                        <Style TargetType="Button">
                            <Setter Property="Template">
                                <Setter.Value>
                                    <ControlTemplate TargetType="Button">
                                        <Border Background="{TemplateBinding Background}" CornerRadius="4">
                                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                    </ControlTemplate>
                                </Setter.Value>
                            </Setter>
                            <Style.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter Property="Background" Value="#44FFFFFF"/>
                                    <Setter Property="Foreground" Value="White"/>
                                </Trigger>
                            </Style.Triggers>
                        </Style>
                    </Button.Style>
                </Button>
                <Button Grid.Column="3" Name="BtnClose" Content="X" Width="24" Height="24" Background="Transparent" Foreground="White" BorderThickness="0" FontSize="14" FontWeight="Bold" Cursor="Hand">
                    <Button.Effect>
                        <DropShadowEffect BlurRadius="4" Color="Black" Direction="0" ShadowDepth="0" Opacity="0.6"/>
                    </Button.Effect>
                    <Button.Style>
                        <Style TargetType="Button">
                            <Setter Property="Template">
                                <Setter.Value>
                                    <ControlTemplate TargetType="Button">
                                        <Border Background="{TemplateBinding Background}" CornerRadius="4">
                                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                    </ControlTemplate>
                                </Setter.Value>
                            </Setter>
                            <Style.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter Property="Background" Value="#FF4444"/>
                                    <Setter Property="Foreground" Value="White"/>
                                </Trigger>
                            </Style.Triggers>
                        </Style>
                    </Button.Style>
                </Button>
            </Grid>

            <!-- Input area -->
            <Grid Grid.Row="1" Margin="0,0,0,12">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBox Name="TxtInput" FontSize="13" Padding="8,6" Background="#66242A32" Foreground="White" BorderBrush="#55FFFFFF" BorderThickness="1" SelectionBrush="#555555" CaretBrush="White">
                    <TextBox.Resources>
                        <Style TargetType="{x:Type Border}">
                            <Setter Property="CornerRadius" Value="6"/>
                        </Style>
                    </TextBox.Resources>
                </TextBox>
                <Button Grid.Column="1" Name="BtnAdd" Content="+" Width="32" Height="30" Margin="6,0,0,0" Background="#28A745" Foreground="White" BorderThickness="0" FontSize="16" FontWeight="Bold" Cursor="Hand">
                    <Button.Style>
                        <Style TargetType="Button">
                            <Setter Property="Template">
                                <Setter.Value>
                                    <ControlTemplate TargetType="Button">
                                        <Border Background="{TemplateBinding Background}" CornerRadius="6">
                                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                    </ControlTemplate>
                                </Setter.Value>
                            </Setter>
                            <Style.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter Property="Background" Value="#218838"/>
                                </Trigger>
                            </Style.Triggers>
                        </Style>
                    </Button.Style>
                </Button>
            </Grid>

            <!-- Tasks List -->
            <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" CanContentScroll="False">
                <ScrollViewer.Resources>
                    <Style TargetType="{x:Type ScrollBar}">
                        <Setter Property="Width" Value="10"/>
                        <Setter Property="Background" Value="Transparent"/>
                        <Setter Property="Template">
                            <Setter.Value>
                                <ControlTemplate TargetType="{x:Type ScrollBar}">
                                    <Grid Background="Transparent">
                                        <Grid.RowDefinitions>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="*"/>
                                            <RowDefinition Height="Auto"/>
                                        </Grid.RowDefinitions>
                                        
                                        <RepeatButton Grid.Row="0" Command="ScrollBar.LineUpCommand" Height="12" Focusable="False">
                                            <RepeatButton.Template>
                                                <ControlTemplate TargetType="{x:Type RepeatButton}">
                                                    <Border Background="Transparent">
                                                        <Path Name="Arrow" Data="M 1 5 L 5 1 L 9 5" Stroke="#88FFFFFF" StrokeThickness="1.5" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                    </Border>
                                                    <ControlTemplate.Triggers>
                                                        <Trigger Property="IsMouseOver" Value="True">
                                                            <Setter TargetName="Arrow" Property="Stroke" Value="#FFFFFFFF"/>
                                                        </Trigger>
                                                    </ControlTemplate.Triggers>
                                                </ControlTemplate>
                                            </RepeatButton.Template>
                                        </RepeatButton>
                                        
                                        <Track Name="PART_Track" Grid.Row="1" IsDirectionReversed="True">
                                            <Track.Thumb>
                                                <Thumb>
                                                    <Thumb.Template>
                                                        <ControlTemplate TargetType="{x:Type Thumb}">
                                                            <Border Name="thumbBorder" CornerRadius="4" Background="#55FFFFFF" Margin="1,0,1,0" BorderThickness="0"/>
                                                            <ControlTemplate.Triggers>
                                                                <Trigger Property="IsMouseOver" Value="True">
                                                                    <Setter TargetName="thumbBorder" Property="Background" Value="#88FFFFFF"/>
                                                                </Trigger>
                                                            </ControlTemplate.Triggers>
                                                        </ControlTemplate>
                                                    </Thumb.Template>
                                                </Thumb>
                                            </Track.Thumb>
                                        </Track>
                                        
                                        <RepeatButton Grid.Row="2" Command="ScrollBar.LineDownCommand" Height="12" Focusable="False">
                                            <RepeatButton.Template>
                                                <ControlTemplate TargetType="{x:Type RepeatButton}">
                                                    <Border Background="Transparent">
                                                        <Path Name="Arrow" Data="M 1 1 L 5 5 L 9 1" Stroke="#88FFFFFF" StrokeThickness="1.5" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                    </Border>
                                                    <ControlTemplate.Triggers>
                                                        <Trigger Property="IsMouseOver" Value="True">
                                                            <Setter TargetName="Arrow" Property="Stroke" Value="#FFFFFFFF"/>
                                                        </Trigger>
                                                    </ControlTemplate.Triggers>
                                                </ControlTemplate>
                                            </RepeatButton.Template>
                                        </RepeatButton>
                                    </Grid>
                                </ControlTemplate>
                            </Setter.Value>
                        </Setter>
                    </Style>
                </ScrollViewer.Resources>
                <StackPanel Name="ListTasks" Margin="0,0,4,0"/>
            </ScrollViewer>

            <!-- Settings Overlay Grid -->
            <Grid Grid.Row="1" Grid.RowSpan="2" Name="SettingsOverlay" Visibility="Collapsed" Background="#221A1E24" Margin="0,0,0,0">
                <Grid.Resources>
                    <Style TargetType="{x:Type Border}">
                        <Setter Property="CornerRadius" Value="12"/>
                    </Style>
                </Grid.Resources>
                <Border Name="SettingsPanel" VerticalAlignment="Top" Margin="0,8,0,0" CornerRadius="8" Background="#B8586474" BorderBrush="#80FFFFFF" BorderThickness="1">
                    <Border.Effect>
                        <DropShadowEffect BlurRadius="18" Color="Black" Direction="270" ShadowDepth="4" Opacity="0.32"/>
                    </Border.Effect>
                    <Grid Margin="16">
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>
                        
                        <TextBlock Grid.Row="0" Text="Cài đặt" Foreground="#FFFFFF" FontSize="15" FontWeight="Bold" Margin="0,0,0,14"/>
                        
                        <StackPanel Grid.Row="1" VerticalAlignment="Top">
                            <CheckBox Name="ChkStartup" Content="Khởi động cùng Windows" Foreground="#F5F7FA" FontSize="13" Margin="0,0,0,18" Cursor="Hand" VerticalContentAlignment="Center"/>
                        </StackPanel>
                        
                        <Button Grid.Row="2" Name="BtnSaveSettings" Content="Hoàn tất" Height="30" Background="#28A745" Foreground="White" BorderThickness="0" FontSize="13" FontWeight="SemiBold" Cursor="Hand">
                            <Button.Style>
                                <Style TargetType="Button">
                                    <Setter Property="Template">
                                        <Setter.Value>
                                            <ControlTemplate TargetType="Button">
                                                <Border Background="{TemplateBinding Background}" CornerRadius="6">
                                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                </Border>
                                            </ControlTemplate>
                                        </Setter.Value>
                                    </Setter>
                                    <Style.Triggers>
                                        <Trigger Property="IsMouseOver" Value="True">
                                            <Setter Property="Background" Value="#218838"/>
                                        </Trigger>
                                    </Style.Triggers>
                                </Style>
                            </Button.Style>
                        </Button>
                    </Grid>
                </Border>
            </Grid>
        </Grid>
    </Border>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

# Elements lookup
$MainBorder = $window.FindName("MainBorder")
$BtnClose = $window.FindName("BtnClose")
$BtnMinimize = $window.FindName("BtnMinimize")
$BtnSettings = $window.FindName("BtnSettings")
$HeaderBar = $window.FindName("HeaderBar")
$TxtInput = $window.FindName("TxtInput")
$BtnAdd = $window.FindName("BtnAdd")
$ListTasks = $window.FindName("ListTasks")
$SettingsOverlay = $window.FindName("SettingsOverlay")
$SettingsPanel = $window.FindName("SettingsPanel")
$ChkStartup = $window.FindName("ChkStartup")
$BtnSaveSettings = $window.FindName("BtnSaveSettings")

# Get Wallpaper Path
function Get-WallpaperPath {
    $cachedDir = Join-Path $env:APPDATA "Microsoft\Windows\Themes\CachedFiles"
    if (Test-Path $cachedDir) {
        $files = Get-ChildItem $cachedDir -File -Filter *.* | Sort-Object LastWriteTime -Descending
        if ($files.Count -gt 0) {
            return $files[0].FullName
        }
    }
    
    $transcoded = Join-Path $env:APPDATA "Microsoft\Windows\Themes\TranscodedWallpaper"
    if (Test-Path $transcoded) {
        return $transcoded
    }
    
    $regPath = (Get-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'Wallpaper' -ErrorAction SilentlyContinue).Wallpaper
    if ($regPath -and (Test-Path $regPath) -and (Get-Item $regPath).Extension -ne "") {
        return $regPath
    }
    
    return $null
}

# Calculate average color from the wallpaper
function Get-ThemeColors ($path) {
    $default = @{
        Background = "#331A1E24"
        Border = "#55FFFFFF"
        Input = "#66242A32"
        Task = "#55242A32"
    }
    
    if (-not $path -or -not (Test-Path $path)) {
        return $default
    }
    
    try {
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
        
        $stream = [System.IO.File]::OpenRead($path)
        $bitmap = New-Object System.Drawing.Bitmap($stream)
        
        $stepX = [Math]::Max(1, [Math]::Floor($bitmap.Width / 15))
        $stepY = [Math]::Max(1, [Math]::Floor($bitmap.Height / 15))

        $totalR = 0; $totalG = 0; $totalB = 0; $count = 0

        for ($x = 0; $x -lt $bitmap.Width; $x += $stepX) {
            for ($y = 0; $y -lt $bitmap.Height; $y += $stepY) {
                $pixel = $bitmap.GetPixel($x, $y)
                $totalR += $pixel.R
                $totalG += $pixel.G
                $totalB += $pixel.B
                $count++
            }
        }
        $bitmap.Dispose()
        $stream.Dispose()
        
        if ($count -eq 0) { return $default }
        
        $avgR = [Math]::Floor($totalR / $count)
        $avgG = [Math]::Floor($totalG / $count)
        $avgB = [Math]::Floor($totalB / $count)
        
        $factor = 0.45
        $bgR = [Math]::Min(120, [Math]::Max(24, [Math]::Floor($avgR * $factor)))
        $bgG = [Math]::Min(120, [Math]::Max(24, [Math]::Floor($avgG * $factor)))
        $bgB = [Math]::Min(120, [Math]::Max(24, [Math]::Floor($avgB * $factor)))
        
        $borderR = [Math]::Min(255, [Math]::Max(0, $bgR + 40))
        $borderG = [Math]::Min(255, [Math]::Max(0, $bgG + 40))
        $borderB = [Math]::Min(255, [Math]::Max(0, $bgB + 40))
        
        $inputR = [Math]::Min(255, [Math]::Max(0, $bgR + 25))
        $inputG = [Math]::Min(255, [Math]::Max(0, $bgG + 25))
        $inputB = [Math]::Min(255, [Math]::Max(0, $bgB + 25))
        
        $taskR = [Math]::Min(255, [Math]::Max(0, $bgR + 15))
        $taskG = [Math]::Min(255, [Math]::Max(0, $bgG + 15))
        $taskB = [Math]::Min(255, [Math]::Max(0, $bgB + 15))
        
        return @{
            Background = [String]::Format("#33{0:X2}{1:X2}{2:X2}", $bgR, $bgG, $bgB)
            Border     = [String]::Format("#55{0:X2}{1:X2}{2:X2}", $borderR, $borderG, $borderB)
            Input      = [String]::Format("#66{0:X2}{1:X2}{2:X2}", $inputR, $inputG, $inputB)
            Task       = [String]::Format("#55{0:X2}{1:X2}{2:X2}", $taskR, $taskG, $taskB)
        }
    } catch {
        return $default
    }
}

$global:LastWallpaperPath = ""
$global:LastWallpaperWriteTime = $null

function Update-Theme {
    $path = Get-WallpaperPath
    $shouldUpdate = $false
    if ($path) {
        $writeTime = (Get-Item $path).LastWriteTime
        if ($path -ne $global:LastWallpaperPath -or $writeTime -ne $global:LastWallpaperWriteTime) {
            $global:LastWallpaperPath = $path
            $global:LastWallpaperWriteTime = $writeTime
            $shouldUpdate = $true
        }
    } else {
        if ($global:LastWallpaperPath -ne "default") {
            $global:LastWallpaperPath = "default"
            $global:LastWallpaperWriteTime = $null
            $shouldUpdate = $true
        }
    }

    if ($shouldUpdate) {
        $colors = Get-ThemeColors $path
        $global:CurrentThemeColors = $colors
        
        $brushConverter = New-Object System.Windows.Media.BrushConverter
        $bgBrush = $brushConverter.ConvertFromString($colors.Background)
        $borderBrush = $brushConverter.ConvertFromString($colors.Border)
        $inputBrush = $brushConverter.ConvertFromString($colors.Input)
        $bgColor = [System.Windows.Media.ColorConverter]::ConvertFromString($colors.Background)
        $settingsR = [Math]::Min(190, $bgColor.R + 70)
        $settingsG = [Math]::Min(200, $bgColor.G + 70)
        $settingsB = [Math]::Min(210, $bgColor.B + 70)
        $overlayBrush = $brushConverter.ConvertFromString(("#22" + $colors.Background.Substring(3)))
        $settingsBrush = $brushConverter.ConvertFromString(([String]::Format("#B8{0:X2}{1:X2}{2:X2}", $settingsR, $settingsG, $settingsB)))
        
        $window.Dispatcher.Invoke({
            $MainBorder.Background = $bgBrush
            $MainBorder.BorderBrush = $borderBrush
            $TxtInput.Background = $inputBrush
            $SettingsOverlay.Background = $overlayBrush
            $SettingsPanel.Background = $settingsBrush
            $SettingsPanel.BorderBrush = $borderBrush
            Render-Tasks
        })
    }
}

# Load saved size, then always start right-aligned and vertically centered.
$settings = Load-Settings
if ($settings) {
    if ($settings.Width -ne $null) { $window.Width = $settings.Width }
    if ($settings.Height -ne $null) { $window.Height = $settings.Height }
}

$screen = [System.Windows.SystemParameters]
$window.Left = $screen::WorkArea.Right - $window.Width
$window.Top = ($screen::WorkArea.Height - $window.Height) / 2

# Dragging behavior
$HeaderBar.Add_MouseLeftButtonDown({
    if ($_.LeftButton -eq 'Pressed') {
        $window.DragMove()
    }
})

$window.Add_PreviewMouseDown({
    param($sender, $eventArgs)
    if ($global:ActiveEditBox) {
        $clickedElement = $eventArgs.OriginalSource
        if ($clickedElement) {
            $isInside = ($clickedElement -eq $global:ActiveEditBox) -or ([System.Windows.Media.Visual]$global:ActiveEditBox).IsAncestorOf([System.Windows.DependencyObject]$clickedElement)
            if (-not $isInside) {
                Commit-Task-Edit $global:ActiveEditBox
            }
        }
    }
})

# Tasks Array
try {
    $global:TasksList = @(Load-Tasks)
} catch {
    Show-TaskError "Không đọc được danh sách công việc. $($_.Exception.Message)"
    return
}

function Render-Tasks {
    $ListTasks.Children.Clear()
    foreach ($task in @($global:TasksList)) {
        $taskItem = Create-Task-Item $task
        [void]$ListTasks.Children.Add($taskItem)
    }
}

function Commit-Task-Edit ($editBox) {
    $tag = $editBox.Tag
    if ($tag.State.Saved) { return }
    $tag.State.Saved = $true

    $newText = $editBox.Text.Trim()
    $task = $tag.Task
    if ($newText -ne "") {
        for ($i = 0; $i -lt $global:TasksList.Count; $i++) {
            if ($global:TasksList[$i].id -eq $task.id) {
                $global:TasksList[$i].text = $newText
                break
            }
        }
        $task.text = $newText
        Save-WidgetTasks
    }
    if ($global:ActiveEditBox -eq $editBox) {
        $global:ActiveEditBox = $null
    }
    Render-Tasks
}

function Cancel-Task-Edit ($editBox) {
    $tag = $editBox.Tag
    if ($tag.State.Saved) { return }
    $tag.State.Saved = $true
    if ($global:ActiveEditBox -eq $editBox) {
        $global:ActiveEditBox = $null
    }
    Render-Tasks
}

function Handle-Task-Edit-Key ($editBox, $eventArgs) {
    $key = $eventArgs.Key
    if ($key -eq 'ImeProcessed') { $key = $eventArgs.ImeProcessedKey }
    if ($key -eq 'System') { $key = $eventArgs.SystemKey }

    if ($key -eq 'Enter' -or $key -eq 'Return') {
        $eventArgs.Handled = $true
        Commit-Task-Edit $editBox
    } elseif ($key -eq 'Escape') {
        $eventArgs.Handled = $true
        Cancel-Task-Edit $editBox
    }
}

function Create-Task-Item ($task) {
    $border = New-Object System.Windows.Controls.Border
    $border.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($global:CurrentThemeColors.Task)
    $border.CornerRadius = 6
    $border.Margin = "0,0,0,6"
    $border.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($global:CurrentThemeColors.Border)
    $border.BorderThickness = 1
    $border.Padding = 8
    $border.AllowDrop = $true

    $grid = New-Object System.Windows.Controls.Grid
    $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = [System.Windows.GridLength]::Auto
    $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = [System.Windows.GridLength]::Auto
    $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $col4 = New-Object System.Windows.Controls.ColumnDefinition; $col4.Width = [System.Windows.GridLength]::Auto
    $col5 = New-Object System.Windows.Controls.ColumnDefinition; $col5.Width = [System.Windows.GridLength]::Auto
    $col6 = New-Object System.Windows.Controls.ColumnDefinition; $col6.Width = [System.Windows.GridLength]::Auto

    [void]$grid.ColumnDefinitions.Add($col1)
    [void]$grid.ColumnDefinitions.Add($col2)
    [void]$grid.ColumnDefinitions.Add($col3)
    [void]$grid.ColumnDefinitions.Add($col4)
    [void]$grid.ColumnDefinitions.Add($col5)
    [void]$grid.ColumnDefinitions.Add($col6)

    # Drag Handle
    $dragHandle = New-Object System.Windows.Controls.TextBlock
    $dragHandle.Text = "☰"
    $dragHandle.Foreground = "#66CCCCCC"
    $dragHandle.VerticalAlignment = "Center"
    $dragHandle.Margin = "0,0,8,0"
    $dragHandle.Cursor = "SizeAll"
    
    $handleShadow = New-Object System.Windows.Media.Effects.DropShadowEffect
    $handleShadow.BlurRadius = 2
    $handleShadow.Color = [System.Windows.Media.Colors]::Black
    $handleShadow.ShadowDepth = 0.5
    $handleShadow.Opacity = 0.5
    $dragHandle.Effect = $handleShadow

    # Real-time Drag to Reorder logic via Mouse Capturing
    $dragHandle.Add_MouseLeftButtonDown({
        $global:ActiveDragTask = $task
        $global:ActiveDragBorder = $border
        $border.Opacity = 0.5
        [void]$dragHandle.CaptureMouse()
    }.GetNewClosure())

    $dragHandle.Add_MouseMove({
        if ($global:ActiveDragTask -and $global:ActiveDragBorder -and $global:ActiveDragBorder -eq $border) {
            $mousePos = $_.GetPosition($ListTasks)
            
            $targetIndex = -1
            $sourceIndex = -1
            
            # Find source index
            for ($i = 0; $i -lt $ListTasks.Children.Count; $i++) {
                if ($ListTasks.Children[$i] -eq $global:ActiveDragBorder) {
                    $sourceIndex = $i
                    break
                }
            }
            
            # Find target index based on mouse Y position crossing midpoint of other cards
            for ($i = 0; $i -lt $ListTasks.Children.Count; $i++) {
                if ($i -eq $sourceIndex) { continue }
                
                $child = $ListTasks.Children[$i]
                $childPos = $child.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ListTasks)
                $childHeight = $child.ActualHeight
                $midPointY = $childPos.Y + ($childHeight / 2)
                
                if ($sourceIndex -lt $i) {
                    if ($mousePos.Y -ge $midPointY) {
                        $targetIndex = $i
                    }
                } else {
                    if ($mousePos.Y -le $midPointY) {
                        $targetIndex = $i
                        break
                    }
                }
            }
            
            if ($sourceIndex -ne -1 -and $targetIndex -ne -1 -and $sourceIndex -ne $targetIndex) {
                # Swap UI Elements
                $ListTasks.Children.RemoveAt($sourceIndex)
                $ListTasks.Children.Insert($targetIndex, $global:ActiveDragBorder)
                
                # Swap elements in backing array
                $temp = $global:TasksList[$sourceIndex]
                $global:TasksList[$sourceIndex] = $global:TasksList[$targetIndex]
                $global:TasksList[$targetIndex] = $temp
            }
        }
    }.GetNewClosure())

    $dragHandle.Add_MouseLeftButtonUp({
        if ($global:ActiveDragTask -and $global:ActiveDragBorder) {
            $global:ActiveDragBorder.Opacity = 1.0
            $dragHandle.ReleaseMouseCapture()
            
            # Save the final array
            Save-WidgetTasks
            
            $global:ActiveDragTask = $null
            $global:ActiveDragBorder = $null
        }
    }.GetNewClosure())

    $checkbox = New-Object System.Windows.Controls.CheckBox
    $checkbox.IsChecked = $task.done
    $checkbox.VerticalAlignment = "Center"
    $checkbox.Margin = "0,0,8,0"
    $checkbox.Cursor = "Hand"

    $textBlock = New-Object System.Windows.Controls.TextBlock
    $textBlock.Text = $task.text
    $textBlock.Foreground = if ($task.done) { "#A0A0A0" } else { "#FFFFFF" }
    $textBlock.TextWrapping = "Wrap"
    $textBlock.VerticalAlignment = "Center"
    $textBlock.FontSize = 13
    $textBlock.Cursor = "Hand"
    $textBlock.Margin = "0,2,0,2"
    $textBlock.Background = [System.Windows.Media.Brushes]::Transparent
    $textBlock.ToolTip = "Double-click để sửa"
    if ($task.done) {
        $textBlock.TextDecorations = [System.Windows.TextDecorations]::Strikethrough
    }
    
    $shadow = New-Object System.Windows.Media.Effects.DropShadowEffect
    $shadow.BlurRadius = 3
    $shadow.Color = [System.Windows.Media.Colors]::Black
    $shadow.ShadowDepth = 0.5
    $shadow.Opacity = 0.5
    $textBlock.Effect = $shadow

    # Double-click the task row text area to edit inline.
    $startEdit = {
        if (-not $grid.Children.Contains($textBlock)) { return }

        $editBox = New-Object System.Windows.Controls.TextBox
        $editBox.Text = $task.text
        $editBox.FontSize = 13
        $editBox.TextWrapping = "Wrap"
        $editBox.AcceptsReturn = $false
        $editBox.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($global:CurrentThemeColors.Input)
        $editBox.Foreground = [System.Windows.Media.Brushes]::White
        $editBox.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($global:CurrentThemeColors.Border)
        $editBox.BorderThickness = 1
        $editBox.Padding = 2
        $editBox.Margin = "0,2,0,2"
        
        $editBox.Tag = [PSCustomObject]@{
            Task = $task
            State = [PSCustomObject]@{ Saved = $false }
        }

        $global:ActiveEditBox = $editBox

        [System.Windows.Controls.Grid]::SetColumn($editBox, 2)
        $grid.Children.Remove($textBlock)
        [void]$grid.Children.Add($editBox)
        [void]$editBox.Focus()
        $editBox.SelectAll()

        $editBox.Add_LostFocus({
            Commit-Task-Edit $args[0]
        })

        $editBox.Add_PreviewKeyDown({
            Handle-Task-Edit-Key $args[0] $args[1]
        })
    }.GetNewClosure()

    $textBlock.Add_MouseLeftButtonDown({
        param($sender, $eventArgs)
        if ($eventArgs.ClickCount -eq 2) {
            & $startEdit
            $eventArgs.Handled = $true
        }
    }.GetNewClosure())

    $checkbox.Add_Click({
        $task.done = $this.IsChecked
        if ($task.done) {
            $textBlock.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#A0A0A0")
            $textBlock.TextDecorations = [System.Windows.TextDecorations]::Strikethrough
        } else {
            $textBlock.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFFFFF")
            $textBlock.TextDecorations = $null
        }
        Save-WidgetTasks
    }.GetNewClosure())

    # Move Up Button
    $btnUp = New-Object System.Windows.Controls.Button
    $btnUp.Content = "▲"
    $btnUp.Width = 18
    $btnUp.Height = 18
    $btnUp.Background = "Transparent"
    $btnUp.Foreground = "#99CCCCCC"
    $btnUp.BorderThickness = 0
    $btnUp.FontSize = 10
    $btnUp.Cursor = "Hand"
    $btnUp.Margin = "2,0,2,0"
    $btnUp.Add_MouseEnter({ param($sender, $eventArgs) $sender.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFFFFF") })
    $btnUp.Add_MouseLeave({ param($sender, $eventArgs) $sender.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#99CCCCCC") })

    $btnUp.Add_Click({
        $index = -1
        for ($i = 0; $i -lt $global:TasksList.Count; $i++) {
            if ($global:TasksList[$i].id -eq $task.id) {
                $index = $i
                break
            }
        }
        if ($index -gt 0) {
            $temp = $global:TasksList[$index - 1]
            $global:TasksList[$index - 1] = $global:TasksList[$index]
            $global:TasksList[$index] = $temp
            Save-WidgetTasks
            Render-Tasks
        }
    }.GetNewClosure())

    # Move Down Button
    $btnDown = New-Object System.Windows.Controls.Button
    $btnDown.Content = "▼"
    $btnDown.Width = 18
    $btnDown.Height = 18
    $btnDown.Background = "Transparent"
    $btnDown.Foreground = "#99CCCCCC"
    $btnDown.BorderThickness = 0
    $btnDown.FontSize = 10
    $btnDown.Cursor = "Hand"
    $btnDown.Margin = "2,0,2,0"
    $btnDown.Add_MouseEnter({ param($sender, $eventArgs) $sender.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FFFFFF") })
    $btnDown.Add_MouseLeave({ param($sender, $eventArgs) $sender.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#99CCCCCC") })

    $btnDown.Add_Click({
        $index = -1
        for ($i = 0; $i -lt $global:TasksList.Count; $i++) {
            if ($global:TasksList[$i].id -eq $task.id) {
                $index = $i
                break
            }
        }
        if ($index -ge 0 -and $index -lt ($global:TasksList.Count - 1)) {
            $temp = $global:TasksList[$index + 1]
            $global:TasksList[$index + 1] = $global:TasksList[$index]
            $global:TasksList[$index] = $temp
            Save-WidgetTasks
            Render-Tasks
        }
    }.GetNewClosure())

    $btnDelete = New-Object System.Windows.Controls.Button
    $btnDelete.Content = "×"
    $btnDelete.Width = 20
    $btnDelete.Height = 20
    $btnDelete.Background = "Transparent"
    $btnDelete.Foreground = "#CCCCCC"
    $btnDelete.BorderThickness = 0
    $btnDelete.FontSize = 14
    $btnDelete.Cursor = "Hand"

    $btnDelete.Add_MouseEnter({ param($sender, $eventArgs) $sender.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#FF4444") })
    $btnDelete.Add_MouseLeave({ param($sender, $eventArgs) $sender.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#CCCCCC") })

    $btnDelete.Add_Click({
        $global:TasksList = @($global:TasksList | Where-Object { $_.id -ne $task.id })
        Save-WidgetTasks
        Render-Tasks
    }.GetNewClosure())

    $border.Add_MouseLeftButtonDown({
        param($sender, $eventArgs)
        if ($eventArgs.ClickCount -ne 2) { return }

        $pos = $eventArgs.GetPosition($grid)
        $editStart = $dragHandle.ActualWidth + $checkbox.ActualWidth + 16
        $editEnd = $grid.ActualWidth - ($btnUp.ActualWidth + $btnDown.ActualWidth + $btnDelete.ActualWidth + 20)

        if ($pos.X -ge $editStart -and $pos.X -le $editEnd) {
            & $startEdit
            $eventArgs.Handled = $true
        }
    }.GetNewClosure())

    [System.Windows.Controls.Grid]::SetColumn($dragHandle, 0)
    [System.Windows.Controls.Grid]::SetColumn($checkbox, 1)
    [System.Windows.Controls.Grid]::SetColumn($textBlock, 2)
    [System.Windows.Controls.Grid]::SetColumn($btnUp, 3)
    [System.Windows.Controls.Grid]::SetColumn($btnDown, 4)
    [System.Windows.Controls.Grid]::SetColumn($btnDelete, 5)

    [void]$grid.Children.Add($dragHandle)
    [void]$grid.Children.Add($checkbox)
    [void]$grid.Children.Add($textBlock)
    [void]$grid.Children.Add($btnUp)
    [void]$grid.Children.Add($btnDown)
    [void]$grid.Children.Add($btnDelete)

    $border.Child = $grid
    return $border
}

$AddTask = {
    $text = $TxtInput.Text.Trim()
    if ($text -ne "") {
        $maxId = 0
        foreach ($t in @($global:TasksList)) {
            if ($t.id -gt $maxId) { $maxId = $t.id }
        }
        $newTask = [PSCustomObject]@{
            id = $maxId + 1
            text = $text
            done = $false
        }
        $global:TasksList = @($newTask) + $global:TasksList
        Save-WidgetTasks
        Render-Tasks
        if ($script:TaskStoreReady) { $TxtInput.Text = "" }
    }
}

$BtnAdd.Add_Click($AddTask)
$TxtInput.Add_KeyDown({
    $eventArgs = $args[1]
    $key = $eventArgs.Key
    if ($key -eq 'ImeProcessed') { $key = $eventArgs.ImeProcessedKey }
    if ($key -eq 'System') { $key = $eventArgs.SystemKey }

    if ($key -eq 'Enter' -or $key -eq 'Return') {
        $eventArgs.Handled = $true
        & $AddTask
    }
})

# Apply initial theme when the window is ready.
$window.Add_SourceInitialized({
    Update-Theme
})

$window.Add_Deactivated({
    if ($global:ActiveEditBox) {
        Commit-Task-Edit $global:ActiveEditBox
    }
})

# Start timer to check wallpaper changes periodically (every 10 seconds)
$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromSeconds(10)
$timer.Add_Tick({
    Update-Theme
})
$timer.Start()

$BtnMinimize.Add_Click({
    $window.WindowState = [System.Windows.WindowState]::Minimized
})

$BtnClose.Add_Click({
    $timer.Stop()
    Save-Settings $window.Left $window.Top $window.Width $window.Height
    $window.Close()
})

# Settings overlay logic
$BtnSettings.Add_Click({
    $WshShell = New-Object -ComObject WScript.Shell
    $StartupFolder = $WshShell.SpecialFolders.Item("Startup")
    $ShortcutPath = Join-Path $StartupFolder "ReminderWidget.lnk"
    $ChkStartup.IsChecked = Test-Path $ShortcutPath
    
    if ($SettingsOverlay.Visibility -eq [System.Windows.Visibility]::Visible) {
        $SettingsOverlay.Visibility = [System.Windows.Visibility]::Collapsed
    } else {
        $SettingsOverlay.Visibility = [System.Windows.Visibility]::Visible
    }
})

$BtnSaveSettings.Add_Click({
    $WshShell = New-Object -ComObject WScript.Shell
    $StartupFolder = $WshShell.SpecialFolders.Item("Startup")
    $ShortcutPath = Join-Path $StartupFolder "ReminderWidget.lnk"
    
    if ($ChkStartup.IsChecked) {
        if (-not (Test-Path $ShortcutPath)) {
            $Shortcut = $WshShell.CreateShortcut($ShortcutPath)
            $ScriptPath = Join-Path $ScriptDir "Start-Widget.vbs"
            $Shortcut.TargetPath = "wscript.exe"
            $Shortcut.Arguments = "`"$ScriptPath`""
            $Shortcut.WorkingDirectory = $ScriptDir
            $Shortcut.Description = "Reminder Widget Startup"
            $Shortcut.Save()
        }
    } else {
        if (Test-Path $ShortcutPath) {
            Remove-Item $ShortcutPath -Force
        }
    }
    $SettingsOverlay.Visibility = [System.Windows.Visibility]::Collapsed
})

Render-Tasks
[void]$window.ShowDialog()

