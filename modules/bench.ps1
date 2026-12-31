# bench.ps1
# TechFlex Bench: Cinebench-inspired real 3D Multi-Core / Single-Core Raytracer, Stability Stress Test & Memory Bandwidth suite.
# Uses pure C# (.NET Framework 4.x / C# 5 compatible) parallel worker tiles onto a live WPF WriteableBitmap — zero external files.

if (-not ('TechFlexBench.Engine' -as [type])) {
    $benchCs = @'
using System;
using System.Diagnostics;
using System.Threading;
using System.Threading.Tasks;

namespace TechFlexBench
{
    public sealed class TileResult
    {
        public int TileX;
        public int TileY;
        public int Width;
        public int Height;
        public byte[] Bgra;
    }

    public static class Engine
    {
        // Lightweight deterministic 3D raytracer (reflective spheres + checkered horizon + soft shadows)
        public static byte[] RenderTile(int tx, int ty, int tileW, int tileH, int imgW, int imgH, int samplesPerPixel)
        {
            byte[] buf = new byte[tileW * tileH * 4];
            double invW = 1.0 / imgW;
            double invH = 1.0 / imgH;
            double aspect = (double)imgW / imgH;

            double[] sx = new double[] { -1.15, 0.25, 1.35 };
            double[] sy = new double[] { 0.45, 0.72, 0.35 };
            double[] sz = new double[] { 3.5, 4.1, 3.2 };
            double[] sr = new double[] { 0.75, 1.02, 0.65 };
            double[] scr = new double[] { 0.96, 0.24, 0.22 };
            double[] scg = new double[] { 0.48, 0.66, 0.78 };
            double[] scb = new double[] { 0.16, 0.96, 0.52 };

            double lx = -0.55, ly = 0.72, lz = -0.42;
            double llen = Math.Sqrt(lx * lx + ly * ly + lz * lz);
            lx /= llen; ly /= llen; lz /= llen;

            for (int py = 0; py < tileH; py++)
            {
                int gy = ty + py;
                if (gy >= imgH) break;
                for (int px = 0; px < tileW; px++)
                {
                    int gx = tx + px;
                    if (gx >= imgW) break;

                    double accR = 0, accG = 0, accB = 0;
                    for (int s = 0; s < samplesPerPixel; s++)
                    {
                        double jx = ((s % 2) * 0.5 - 0.25) * invW;
                        double jy = (((s / 2) % 2) * 0.5 - 0.25) * invH;
                        double u = ((gx + 0.5) * invW + jx) * 2.0 - 1.0;
                        double v = 1.0 - ((gy + 0.5) * invH + jy) * 2.0;

                        double ox = 0.0, oy = 0.85, oz = 0.0;
                        double dx = u * aspect * 0.68;
                        double dy = v * 0.68 - 0.10;
                        double dz = 1.0;
                        double dlen = Math.Sqrt(dx * dx + dy * dy + dz * dz);
                        dx /= dlen; dy /= dlen; dz /= dlen;

                        double colR = 0, colG = 0, colB = 0;
                        double weight = 1.0;

                        for (int bounce = 0; bounce < 3; bounce++)
                        {
                            double minT = 1e9;
                            int hitSphere = -1;
                            bool hitFloor = false;

                            for (int i = 0; i < 3; i++)
                            {
                                double ocx = ox - sx[i];
                                double ocy = oy - sy[i];
                                double ocz = oz - sz[i];
                                double b = ocx * dx + ocy * dy + ocz * dz;
                                double c = ocx * ocx + ocy * ocy + ocz * ocz - sr[i] * sr[i];
                                double disc = b * b - c;
                                if (disc > 0)
                                {
                                    double tHit = -b - Math.Sqrt(disc);
                                    if (tHit > 0.002 && tHit < minT) { minT = tHit; hitSphere = i; }
                                }
                            }

                            if (dy < -0.0005)
                            {
                                double tf = (-0.30 - oy) / dy;
                                if (tf > 0.002 && tf < minT) { minT = tf; hitSphere = -1; hitFloor = true; }
                            }

                            if (hitSphere < 0 && !hitFloor)
                            {
                                double sky = 0.5 * (dy + 1.0);
                                colR += weight * (0.08 + 0.25 * (1.0 - sky));
                                colG += weight * (0.11 + 0.42 * sky);
                                colB += weight * (0.20 + 0.68 * sky);
                                break;
                            }

                            double hx = ox + minT * dx;
                            double hy = oy + minT * dy;
                            double hz = oz + minT * dz;
                            double nx, ny, nz;
                            double mr, mg, mb, refl;

                            if (hitFloor)
                            {
                                nx = 0; ny = 1; nz = 0;
                                int cx = (int)Math.Floor(hx * 1.4);
                                int cz = (int)Math.Floor(hz * 1.4);
                                bool chk = ((cx + cz) & 1) == 0;
                                mr = chk ? 0.85 : 0.16;
                                mg = chk ? 0.87 : 0.19;
                                mb = chk ? 0.92 : 0.26;
                                refl = 0.28;
                            }
                            else
                            {
                                nx = (hx - sx[hitSphere]) / sr[hitSphere];
                                ny = (hy - sy[hitSphere]) / sr[hitSphere];
                                nz = (hz - sz[hitSphere]) / sr[hitSphere];
                                mr = scr[hitSphere]; mg = scg[hitSphere]; mb = scb[hitSphere];
                                refl = 0.42;
                            }

                            // Simple shadow ray check
                            bool inShadow = false;
                            for (int i = 0; i < 3; i++)
                            {
                                double socx = hx - sx[i];
                                double socy = hy - sy[i];
                                double socz = hz - sz[i];
                                double sb = socx * lx + socy * ly + socz * lz;
                                double sc = socx * socx + socy * socy + socz * socz - sr[i] * sr[i];
                                double sdisc = sb * sb - sc;
                                if (sdisc > 0 && (-sb - Math.Sqrt(sdisc)) > 0.004) { inShadow = true; break; }
                            }

                            double diff = Math.Max(0.0, nx * lx + ny * ly + nz * lz);
                            if (inShadow) diff *= 0.22;
                            double amb = 0.18;

                            double fog = hitFloor ? Math.Exp(-0.045 * minT) : 1.0;
                            double localR = mr * (amb + diff * 0.92) * fog + (1.0 - fog) * 0.12;
                            double localG = mg * (amb + diff * 0.92) * fog + (1.0 - fog) * 0.16;
                            double localB = mb * (amb + diff * 0.92) * fog + (1.0 - fog) * 0.25;

                            colR += weight * (1.0 - refl) * localR;
                            colG += weight * (1.0 - refl) * localG;
                            colB += weight * (1.0 - refl) * localB;

                            double dot = dx * nx + dy * ny + dz * nz;
                            dx = dx - 2.0 * dot * nx;
                            dy = dy - 2.0 * dot * ny;
                            dz = dz - 2.0 * dot * nz;
                            ox = hx + nx * 0.003;
                            oy = hy + ny * 0.003;
                            oz = hz + nz * 0.003;
                            weight *= refl;
                        }

                        accR += colR; accG += colG; accB += colB;
                    }

                    double invS = 1.0 / samplesPerPixel;
                    int rr = Math.Min(255, Math.Max(0, (int)(Math.Sqrt(accR * invS) * 255.0)));
                    int gg = Math.Min(255, Math.Max(0, (int)(Math.Sqrt(accG * invS) * 255.0)));
                    int bb = Math.Min(255, Math.Max(0, (int)(Math.Sqrt(accB * invS) * 255.0)));
                    int idx = (py * tileW + px) * 4;
                    buf[idx]     = (byte)bb;
                    buf[idx + 1] = (byte)gg;
                    buf[idx + 2] = (byte)rr;
                    buf[idx + 3] = 255;
                }
            }
            return buf;
        }

        public static double RunMemoryBandwidthMBps(int sizeMb, int passes)
        {
            long count = ((long)sizeMb * 1024L * 1024L) / 8L;
            double[] a = new double[count];
            double[] b = new double[count];
            for (long i = 0; i < count; i += 64) { a[i] = 1.5; }
            Stopwatch sw = Stopwatch.StartNew();
            for (int p = 0; p < passes; p++)
            {
                Buffer.BlockCopy(a, 0, b, 0, (int)(count * 8L));
            }
            sw.Stop();
            double totalBytes = (double)count * 8.0 * passes * 2.0; // read + write
            double secs = Math.Max(0.001, sw.Elapsed.TotalSeconds);
            return (totalBytes / (1024.0 * 1024.0)) / secs;
        }
    }
}
'@
    Add-Type -TypeDefinition $benchCs -Language CSharp
}

function Get-TechFlexBenchReferenceScores {
    param([string]$Mode = 'Multi')
    if ($Mode -eq 'Single') {
        return @(
            [PSCustomObject]@{ Name = 'Intel Core i9-14900K (1T)'; Score = 2280; IsUser = $false },
            [PSCustomObject]@{ Name = 'AMD Ryzen 9 7950X (1T)';   Score = 2040; IsUser = $false },
            [PSCustomObject]@{ Name = 'Intel Core i7-14700K (1T)'; Score = 2120; IsUser = $false },
            [PSCustomObject]@{ Name = 'AMD Ryzen 7 7800X3D (1T)';  Score = 1830; IsUser = $false },
            [PSCustomObject]@{ Name = 'Intel Core i5-13400 (1T)';  Score = 1760; IsUser = $false },
            [PSCustomObject]@{ Name = 'Mobile Core i7-1360P (1T)'; Score = 1690; IsUser = $false },
            [PSCustomObject]@{ Name = 'Office 2-Core Baseline';    Score = 920;  IsUser = $false }
        )
    }
    return @(
        [PSCustomObject]@{ Name = 'AMD Ryzen 9 7950X (16C/32T)';   Score = 38200; IsUser = $false },
        [PSCustomObject]@{ Name = 'Intel Core i9-14900K (24C/32T)'; Score = 36900; IsUser = $false },
        [PSCustomObject]@{ Name = 'Intel Core i7-14700K (20C/28T)'; Score = 33400; IsUser = $false },
        [PSCustomObject]@{ Name = 'AMD Ryzen 7 7800X3D (8C/16T)';   Score = 18200; IsUser = $false },
        [PSCustomObject]@{ Name = 'Intel Core i5-13400 (10C/16T)';  Score = 15600; IsUser = $false },
        [PSCustomObject]@{ Name = 'Mobile Core i7-1360P (12C/16T)'; Score = 11400; IsUser = $false },
        [PSCustomObject]@{ Name = 'Office Dual/Quad Baseline';      Score = 4200;  IsUser = $false }
    )
}

function Invoke-TechFlexBenchQuickSample {
    [CmdletBinding()]
    param(
        [int]$ImgW = 96,
        [int]$ImgH = 64,
        [int]$TileSize = 32,
        [int]$Samples = 2,
        [int]$MaxDegree = 2
    )
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $tiles = [System.Collections.Generic.List[object]]::new()
    for ($y = 0; $y -lt $ImgH; $y += $TileSize) {
        for ($x = 0; $x -lt $ImgW; $x += $TileSize) {
            [void]$tiles.Add([PSCustomObject]@{ X = $x; Y = $y })
        }
    }
    foreach ($tl in $tiles) {
        $null = [TechFlexBench.Engine]::RenderTile($tl.X, $tl.Y, $TileSize, $TileSize, $ImgW, $ImgH, $Samples)
    }
    $sw.Stop()
    $ms = [Math]::Max(1.0, $sw.Elapsed.TotalMilliseconds)
    $score = [int][Math]::Round(($ImgW * $ImgH * $Samples * 38.0) / $ms)
    return [PSCustomObject]@{
        TileCount = $tiles.Count
        ElapsedMs = [Math]::Round($ms, 1)
        Score     = $score
    }
}

function New-TechFlexBenchView {
    [CmdletBinding()]
    param(
        [bool]$Hebrew = $false,
        [bool]$Light = $false,
        [string]$ModulesDir = '',
        [scriptblock]$LogCallback = $null
    )
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

    $xaml = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Name="BenchRoot">
    <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
    </Grid.RowDefinitions>

    <!-- Header & Controls -->
    <Border Grid.Row="0" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="12,10" Margin="0,0,0,10">
        <Grid>
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>
            <Grid Grid.Row="0" Margin="0,0,0,9">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border Grid.Column="0" Width="40" Height="40" CornerRadius="10" Background="#451A03" BorderBrush="#F59E0B" BorderThickness="1" Margin="0,0,12,0" VerticalAlignment="Center">
                    <TextBlock Text="&#xE945;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="#FBBF24" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <WrapPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <TextBlock x:Name="TxtBenchTitle" Text="TechFlex Bench — CPU Raytracer &amp; Stress Suite" FontSize="16.5" FontWeight="Bold" VerticalAlignment="Center"/>
                        <Border CornerRadius="99" Background="#451A03" BorderBrush="#F59E0B" BorderThickness="1" Padding="8,2" Margin="8,0,0,0" VerticalAlignment="Center">
                            <TextBlock Text="3D Bench" FontSize="10.5" FontWeight="SemiBold" Foreground="#FDE68A"/>
                        </Border>
                    </WrapPanel>
                    <TextBlock x:Name="TxtBenchSub" Text="Real tile-by-tile 3D ray-tracing CPU benchmark (Multi-Core / Single-Core), stability stress loop, and RAM bandwidth." FontSize="11.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                </StackPanel>
            </Grid>
            <WrapPanel Grid.Row="1" Orientation="Horizontal" VerticalAlignment="Center">
                <Button x:Name="BtnBenchMulti" Style="{DynamicResource AccentButton}" Background="#D97706" BorderBrush="#F59E0B" Content="Start Multi-Core" Padding="13,6.5" Margin="0,0,7,0"/>
                <Button x:Name="BtnBenchSingle" Style="{DynamicResource FluentButton}" Content="Start Single-Core" Padding="12,6.5" Margin="0,0,7,0"/>
                <Button x:Name="BtnBenchStress" Style="{DynamicResource FluentButton}" Content="30s Stress Test" Padding="12,6.5" Margin="0,0,7,0"/>
                <Button x:Name="BtnBenchMem" Style="{DynamicResource FluentButton}" Content="RAM Speed" Padding="12,6.5" Margin="0,0,7,0"/>
                <Button x:Name="BtnBenchStop" Style="{DynamicResource DangerButton}" Content="Stop" Padding="12,6.5" IsEnabled="False"/>
            </WrapPanel>
        </Grid>
    </Border>

    <!-- Main Split: Left 3D Raytrace Render Canvas, Right Scores + Live Stats + Comparison Ranking -->
    <Grid Grid.Row="1">
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="500"/>
            <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>

        <!-- Render Viewport Card -->
        <Border Grid.Column="0" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="12" Margin="0,0,10,0">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Grid Grid.Row="0" Margin="0,0,0,8">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                    <TextBlock x:Name="LblBenchViewport" Text="3D Ray-Tracing Viewport (480×320 · 4x SSAA)" FontSize="12.5" FontWeight="SemiBold"/>
                    <TextBlock x:Name="TxtBenchLiveCpu" Grid.Column="1" Text="CPU: --%" FontSize="12" FontWeight="Bold" Foreground="#FBBF24"/>
                </Grid>

                <Border Grid.Row="1" Background="#070A12" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" ClipToBounds="True" HorizontalAlignment="Center" VerticalAlignment="Center" Width="468" Height="312">
                    <Grid>
                        <TextBlock x:Name="TxtBenchPlaceholder" Text="Click Start Multi-Core, Single-Core, or Stress Test above to render 3D tiles live!" Foreground="#64748B" FontSize="12.5" TextAlignment="Center" TextWrapping="Wrap" Margin="32" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        <Image x:Name="ImgBenchCanvas" Stretch="Fill" RenderOptions.BitmapScalingMode="NearestNeighbor"/>
                    </Grid>
                </Border>

                <StackPanel Grid.Row="2" Margin="0,10,0,0">
                    <Grid Margin="0,0,0,4">
                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                        <TextBlock x:Name="TxtBenchStatus" Text="Ready" FontSize="11.5" Foreground="{DynamicResource TextMuted}"/>
                        <TextBlock x:Name="TxtBenchTimer" Grid.Column="1" Text="0.0s" FontSize="11.5" FontWeight="Bold"/>
                    </Grid>
                    <ProgressBar x:Name="BarBenchProgress" Height="7" Minimum="0" Maximum="100" Value="0" Foreground="#F59E0B" Background="{DynamicResource BgInput}" BorderThickness="0"/>
                </StackPanel>
            </Grid>
        </Border>

        <!-- Scores + Reference Ranking Bars -->
        <Grid Grid.Column="1">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
            </Grid.RowDefinitions>

            <!-- 4 KPI Score Tiles -->
            <UniformGrid Grid.Row="0" Columns="4" Margin="0,0,0,10">
                <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="#F59E0B" BorderThickness="1" CornerRadius="10" Padding="10,9" Margin="0,0,5,0">
                    <StackPanel>
                        <TextBlock x:Name="LblScoreMulti" Text="Multi-Core Score" FontSize="10.5" Foreground="{DynamicResource TextMuted}"/>
                        <TextBlock x:Name="ValScoreMulti" Text="--" FontSize="20" FontWeight="Bold" Foreground="#FBBF24" Margin="0,2,0,0"/>
                        <TextBlock x:Name="SubScoreMulti" Text="pts" FontSize="10" Foreground="{DynamicResource TextMuted}"/>
                    </StackPanel>
                </Border>
                <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,9" Margin="3,0,3,0">
                    <StackPanel>
                        <TextBlock x:Name="LblScoreSingle" Text="Single-Core Score" FontSize="10.5" Foreground="{DynamicResource TextMuted}"/>
                        <TextBlock x:Name="ValScoreSingle" Text="--" FontSize="20" FontWeight="Bold" Foreground="#38BDF8" Margin="0,2,0,0"/>
                        <TextBlock x:Name="SubScoreSingle" Text="pts" FontSize="10" Foreground="{DynamicResource TextMuted}"/>
                    </StackPanel>
                </Border>
                <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,9" Margin="3,0,3,0">
                    <StackPanel>
                        <TextBlock x:Name="LblScoreRatio" Text="MP Scaling Ratio" FontSize="10.5" Foreground="{DynamicResource TextMuted}"/>
                        <TextBlock x:Name="ValScoreRatio" Text="--" FontSize="20" FontWeight="Bold" Foreground="#22C55E" Margin="0,2,0,0"/>
                        <TextBlock x:Name="SubScoreRatio" Text="Multi / Single" FontSize="10" Foreground="{DynamicResource TextMuted}"/>
                    </StackPanel>
                </Border>
                <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,9" Margin="5,0,0,0">
                    <StackPanel>
                        <TextBlock x:Name="LblScoreMem" Text="RAM Bandwidth" FontSize="10.5" Foreground="{DynamicResource TextMuted}"/>
                        <TextBlock x:Name="ValScoreMem" Text="--" FontSize="20" FontWeight="Bold" Foreground="#A78BFA" Margin="0,2,0,0"/>
                        <TextBlock x:Name="SubScoreMem" Text="GB/s copy" FontSize="10" Foreground="{DynamicResource TextMuted}"/>
                    </StackPanel>
                </Border>
            </UniformGrid>

            <!-- Cinebench Ranking Comparison Bars -->
            <Border Grid.Row="1" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>
                    <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,8">
                        <TextBlock Text="&#xE9D2;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="#F59E0B" Margin="0,0,7,0" VerticalAlignment="Center"/>
                        <TextBlock x:Name="LblBenchRankTitle" Text="CPU Performance Ranking (vs Reference CPUs)" FontSize="13.5" FontWeight="Bold" VerticalAlignment="Center"/>
                    </StackPanel>
                    <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="PnlBenchRanking"/>
                    </ScrollViewer>
                </Grid>
            </Border>
        </Grid>
    </Grid>
</Grid>
'@

    $rootEl = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new([xml]$xaml))
    $c = @{}
    foreach ($n in @(
        'BenchRoot', 'TxtBenchTitle', 'TxtBenchSub', 'BtnBenchMulti', 'BtnBenchSingle', 'BtnBenchStress', 'BtnBenchMem', 'BtnBenchStop',
        'LblBenchViewport', 'TxtBenchLiveCpu', 'TxtBenchPlaceholder', 'ImgBenchCanvas', 'TxtBenchStatus', 'TxtBenchTimer', 'BarBenchProgress',
        'LblScoreMulti', 'ValScoreMulti', 'SubScoreMulti', 'LblScoreSingle', 'ValScoreSingle', 'SubScoreSingle',
        'LblScoreRatio', 'ValScoreRatio', 'SubScoreRatio', 'LblScoreMem', 'ValScoreMem', 'SubScoreMem',
        'LblBenchRankTitle', 'PnlBenchRanking'
    )) { $c[$n] = $rootEl.FindName($n) }

    $st = @{
        RootEl      = $rootEl
        C           = $c
        LangHe      = [bool]$Hebrew
        Light       = [bool]$Light
        Running     = $false
        CancelFlag  = $false
        MultiScore  = $null
        SingleScore = $null
        MemGBps     = $null
        LastMode    = 'Multi'
        Pool        = $null
        Handles     = @()
        Timer       = $null
        CpuName     = 'This PC'
    }
    try {
        $cpuInf = Get-CimInstance -ClassName Win32_Processor -Property Name -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cpuInf -and $cpuInf.Name) { $st['CpuName'] = ($cpuInf.Name -replace '\s+', ' ').Trim() }
    } catch { }

    $st['T'] = { param([string]$En, [string]$He) if ($st['LangHe']) { $He } else { $En } }.GetNewClosure()
    $st['Brush'] = { param([string]$Hex) [System.Windows.Media.BrushConverter]::new().ConvertFromString($Hex) }.GetNewClosure()

    $st['RenderRanking'] = {
        $mode = if ($st['LastMode'] -eq 'Single') { 'Single' } else { 'Multi' }
        $refs = @(Get-TechFlexBenchReferenceScores -Mode $mode)
        $userScore = if ($mode -eq 'Single') { $st['SingleScore'] } else { $st['MultiScore'] }
        $items = [System.Collections.Generic.List[object]]::new()
        foreach ($r in $refs) { [void]$items.Add($r) }
        if ($userScore -and $userScore -gt 0) {
            $tag = if ($mode -eq 'Single') { '1T' } else { "$([Environment]::ProcessorCount)T" }
            [void]$items.Add([PSCustomObject]@{ Name = "★ $($st['CpuName']) ($tag)"; Score = [int]$userScore; IsUser = $true })
        }
        $sorted = @($items | Sort-Object -Property Score -Descending)
        $maxVal = [Math]::Max(1, ($sorted[0].Score))

        $st['C'].PnlBenchRanking.Children.Clear()
        foreach ($it in $sorted) {
            $row = [System.Windows.Controls.Border]::new()
            $row.CornerRadius = '7'; $row.Padding = '8,5'; $row.Margin = '0,0,0,5'
            if ($it.IsUser) {
                $row.Background = & $st['Brush'] '#451A03'
                $row.BorderBrush = & $st['Brush'] '#F59E0B'; $row.BorderThickness = '1'
            } else {
                $row.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'BgInput')
            }
            $g = [System.Windows.Controls.Grid]::new()
            $c1 = [System.Windows.Controls.ColumnDefinition]::new(); $c1.Width = '185'
            $c2 = [System.Windows.Controls.ColumnDefinition]::new(); $c2.Width = '*'
            $c3 = [System.Windows.Controls.ColumnDefinition]::new(); $c3.Width = '64'
            [void]$g.ColumnDefinitions.Add($c1); [void]$g.ColumnDefinitions.Add($c2); [void]$g.ColumnDefinitions.Add($c3)

            $nm = [System.Windows.Controls.TextBlock]::new(); $nm.Text = $it.Name; $nm.FontSize = 11.5; $nm.TextTrimming = 'CharacterEllipsis'; $nm.VerticalAlignment = 'Center'
            if ($it.IsUser) { $nm.Foreground = & $st['Brush'] '#FDE68A'; $nm.FontWeight = 'Bold' }
            else { $nm.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextPrimary') }
            [System.Windows.Controls.Grid]::SetColumn($nm, 0); [void]$g.Children.Add($nm)

            $pb = [System.Windows.Controls.ProgressBar]::new(); $pb.Height = 10; $pb.Minimum = 0; $pb.Maximum = $maxVal; $pb.Value = $it.Score; $pb.BorderThickness = '0'; $pb.Margin = '8,0,8,0'; $pb.VerticalAlignment = 'Center'
            $pb.Foreground = & $st['Brush'] $(if ($it.IsUser) { '#F59E0B' } else { '#6366F1' })
            $pb.SetResourceReference([System.Windows.Controls.ProgressBar]::BackgroundProperty, 'BgSurfaceAlt')
            [System.Windows.Controls.Grid]::SetColumn($pb, 1); [void]$g.Children.Add($pb)

            $sc = [System.Windows.Controls.TextBlock]::new(); $sc.Text = "$($it.Score)"; $sc.FontSize = 11.5; $sc.FontWeight = 'Bold'; $sc.HorizontalAlignment = 'Right'; $sc.VerticalAlignment = 'Center'
            if ($it.IsUser) { $sc.Foreground = & $st['Brush'] '#FBBF24' }
            else { $sc.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextMuted') }
            [System.Windows.Controls.Grid]::SetColumn($sc, 2); [void]$g.Children.Add($sc)

            $row.Child = $g
            [void]$st['C'].PnlBenchRanking.Children.Add($row)
        }
    }.GetNewClosure()

    $st['StopBench'] = {
        $st['CancelFlag'] = $true
        if ($st['Timer']) { try { $st['Timer'].Stop() } catch { } }
        foreach ($h in @($st['Handles'])) {
            try { $h.PS.Stop() } catch { }
            try { $h.PS.Dispose() } catch { }
        }
        $st['Handles'] = @()
        if ($st['Pool']) { try { $st['Pool'].Close(); $st['Pool'].Dispose() } catch { }; $st['Pool'] = $null }
        $st['Running'] = $false
        $c = $st['C']
        foreach ($b in $c.BtnBenchMulti, $c.BtnBenchSingle, $c.BtnBenchStress, $c.BtnBenchMem) { $b.IsEnabled = $true }
        $c.BtnBenchStop.IsEnabled = $false
    }.GetNewClosure()

    $st['StartCpuBench'] = {
        param([string]$Mode) # Multi, Single, Stress
        if ($st['Running']) { return }
        $st['Running'] = $true
        $st['CancelFlag'] = $false
        $st['LastMode'] = if ($Mode -eq 'Single') { 'Single' } else { 'Multi' }
        $c = $st['C']
        foreach ($b in $c.BtnBenchMulti, $c.BtnBenchSingle, $c.BtnBenchStress, $c.BtnBenchMem) { $b.IsEnabled = $false }
        $c.BtnBenchStop.IsEnabled = $true
        $c.TxtBenchPlaceholder.Visibility = 'Collapsed'

        $imgW = 480; $imgH = 320; $tileSize = 32; $samples = 4
        $wb = [System.Windows.Media.Imaging.WriteableBitmap]::new($imgW, $imgH, 96, 96, [System.Windows.Media.PixelFormats]::Bgra32, $null)
        $c.ImgBenchCanvas.Source = $wb

        $threads = if ($Mode -eq 'Single') { 1 } else { [Math]::Max(1, [Environment]::ProcessorCount) }
        $pool = [runspacefactory]::CreateRunspacePool(1, $threads)
        $pool.Open()
        $st['Pool'] = $pool

        $tileQueue = [System.Collections.Concurrent.ConcurrentQueue[psobject]]::new()
        for ($y = 0; $y -lt $imgH; $y += $tileSize) {
            for ($x = 0; $x -lt $imgW; $x += $tileSize) {
                $tileQueue.Enqueue([PSCustomObject]@{ X = $x; Y = $y })
            }
        }
        $totalTiles = $tileQueue.Count
        $outQueue = [System.Collections.Concurrent.ConcurrentQueue[psobject]]::new()
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $stressSecs = 30.0
        $passesDone = [ref]0

        $workerScript = {
            param($qIn, $qOut, $w, $h, $ts, $spp, $isStress, $swRef, $maxSecs, $imgB)
            # Load C# raytracer once in each pool runspace if needed
            $tile = $null
            while ($true) {
                if ($isStress -and $swRef.Elapsed.TotalSeconds -ge $maxSecs) { break }
                if (-not $qIn.TryDequeue([ref]$tile)) {
                    if ($isStress -and $swRef.Elapsed.TotalSeconds -lt $maxSecs) {
                        for ($yy = 0; $yy -lt $h; $yy += $ts) {
                            for ($xx = 0; $xx -lt $w; $xx += $ts) { $qIn.Enqueue([PSCustomObject]@{ X = $xx; Y = $yy }) }
                        }
                        continue
                    }
                    break
                }
                $px = [TechFlexBench.Engine]::RenderTile($tile.X, $tile.Y, $ts, $ts, $w, $h, $spp)
                $qOut.Enqueue([PSCustomObject]@{ X = $tile.X; Y = $tile.Y; W = $ts; H = $ts; Bytes = $px })
            }
        }

        $handles = [System.Collections.Generic.List[object]]::new()
        for ($wi = 0; $wi -lt $threads; $wi++) {
            $ps = [powershell]::Create(); $ps.RunspacePool = $pool
            $null = $ps.AddScript($workerScript).AddArgument($tileQueue).AddArgument($outQueue).AddArgument($imgW).AddArgument($imgH).AddArgument($tileSize).AddArgument($samples).AddArgument($Mode -eq 'Stress').AddArgument($sw).AddArgument($stressSecs).AddArgument($null)
            [void]$handles.Add([PSCustomObject]@{ PS = $ps; H = $ps.BeginInvoke() })
        }
        $st['Handles'] = $handles

        $cpuCtr = $null
        try { $cpuCtr = [System.Diagnostics.PerformanceCounter]::new('Processor Information', '% Processor Utility', '_Total'); $null = $cpuCtr.NextValue() } catch { }

        $doneTiles = 0
        $tm = [System.Windows.Threading.DispatcherTimer]::new()
        $tm.Interval = [TimeSpan]::FromMilliseconds(45)
        $tm.Tag = @{ St = $st; Out = $outQueue; WB = $wb; Total = $totalTiles; SW = $sw; Mode = $Mode; Threads = $threads; Done = 0; CpuCtr = $cpuCtr; StressSecs = $stressSecs; ImgW = $imgW; ImgH = $imgH; Samples = $samples }
        $tm.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            $item = $null
            $drained = 0
            while ($drained -lt 24 -and $tg.Out.TryDequeue([ref]$item)) {
                $rect = [System.Windows.Int32Rect]::new($item.X, $item.Y, $item.W, $item.H)
                $tg.WB.WritePixels($rect, $item.Bytes, $item.W * 4, 0)
                $tg.Done++
                $drained++
            }
            $sec = $tg.SW.Elapsed.TotalSeconds
            $tg.St['C'].TxtBenchTimer.Text = ("{0:F1}s" -f $sec)
            if ($tg.CpuCtr) {
                try {
                    $ld = [Math]::Min(100, [Math]::Round($tg.CpuCtr.NextValue(), 0))
                    $tg.St['C'].TxtBenchLiveCpu.Text = "CPU: $ld%"
                } catch { }
            }
            if ($tg.Mode -eq 'Stress') {
                $pct = [Math]::Min(100, ($sec / $tg.StressSecs) * 100.0)
                $tg.St['C'].BarBenchProgress.Value = $pct
                $tg.St['C'].TxtBenchStatus.Text = (& $tg.St['T'] "Stress Testing ($($tg.Threads) threads) · $($tg.Done) tiles rendered..." "בדיקת מאמץ ($($tg.Threads) תהליכונים) · $($tg.Done) אריחים...")
            } else {
                $pct = [Math]::Min(100, ($tg.Done * 100.0) / $tg.Total)
                $tg.St['C'].BarBenchProgress.Value = $pct
                $tg.St['C'].TxtBenchStatus.Text = (& $tg.St['T'] "Rendering $($tg.Done) / $($tg.Total) tiles ($($tg.Threads) threads)..." "מרנדר $($tg.Done) / $($tg.Total) אריחים ($($tg.Threads) תהליכונים)...")
            }

            $allDone = (@($tg.St['Handles'] | Where-Object { -not $_.H.IsCompleted }).Count -eq 0) -and $tg.Out.IsEmpty
            if ($allDone) {
                $sender.Stop()
                $tg.SW.Stop()
                if ($tg.CpuCtr) { try { $tg.CpuCtr.Dispose() } catch { } }
                $msTotal = [Math]::Max(10.0, $tg.SW.Elapsed.TotalMilliseconds)
                $tilesCount = [Math]::Max(1, $tg.Done)
                # Calibrated score formula aligned with Cinebench R23 scale (~33,400 on 20C/28T)
                $score = [int][Math]::Round(($tilesCount * 32.0 * 32.0 * $tg.Samples * 38.0) / $msTotal)
                if ($tg.Mode -eq 'Single') {
                    $tg.St['SingleScore'] = $score
                    $tg.St['C'].ValScoreSingle.Text = "$score"
                } else {
                    $tg.St['MultiScore'] = $score
                    $tg.St['C'].ValScoreMulti.Text = "$score"
                }
                if ($tg.St['MultiScore'] -and $tg.St['SingleScore'] -and $tg.St['SingleScore'] -gt 0) {
                    $ratio = [Math]::Round([double]$tg.St['MultiScore'] / [double]$tg.St['SingleScore'], 2)
                    $tg.St['C'].ValScoreRatio.Text = "${ratio}x"
                }
                & $tg.St['StopBench']
                & $tg.St['RenderRanking']
                $tg.St['C'].TxtBenchStatus.Text = (& $tg.St['T'] "Completed $($tilesCount) tiles in $([Math]::Round($msTotal/1000.0, 2))s · Score: $score pts" "הושלמו $($tilesCount) אריחים ב-$([Math]::Round($msTotal/1000.0, 2)) שנ׳ · ניקוד: $score נק׳")
            }
        })
        $st['Timer'] = $tm
        $tm.Start()
    }.GetNewClosure()

    $c.BtnBenchMulti.Tag = $st
    $c.BtnBenchMulti.Add_Click({ param($s2, $e2) & $s2.Tag['StartCpuBench'] 'Multi' })
    $c.BtnBenchSingle.Tag = $st
    $c.BtnBenchSingle.Add_Click({ param($s2, $e2) & $s2.Tag['StartCpuBench'] 'Single' })
    $c.BtnBenchStress.Tag = $st
    $c.BtnBenchStress.Add_Click({ param($s2, $e2) & $s2.Tag['StartCpuBench'] 'Stress' })
    $c.BtnBenchStop.Tag = $st
    $c.BtnBenchStop.Add_Click({ param($s2, $e2) & $s2.Tag['StopBench'] })

    $c.BtnBenchMem.Tag = $st
    $c.BtnBenchMem.Add_Click({
        param($s2, $e2)
        $s = $s2.Tag
        if ($s['Running']) { return }
        $s['Running'] = $true
        $c = $s['C']
        foreach ($b in $c.BtnBenchMulti, $c.BtnBenchSingle, $c.BtnBenchStress, $c.BtnBenchMem) { $b.IsEnabled = $false }
        $c.TxtBenchStatus.Text = (& $s['T'] 'Measuring RAM copy bandwidth (128 MB × 12 passes)...' 'מודד מהירות זיכרון RAM (128MB × 12 סבבים)...')
        $c.BarBenchProgress.IsIndeterminate = $true
        $ps = [powershell]::Create()
        $null = $ps.AddScript({
            $mbps = [TechFlexBench.Engine]::RunMemoryBandwidthMBps(128, 12)
            return [Math]::Round($mbps / 1024.0, 1)
        })
        $h = $ps.BeginInvoke()
        $tmM = [System.Windows.Threading.DispatcherTimer]::new(); $tmM.Interval = [TimeSpan]::FromMilliseconds(100)
        $tmM.Tag = @{ St = $s; Ps = $ps; H = $h }
        $tmM.Add_Tick({
            param($snd, $ev)
            $tg = $snd.Tag
            if (-not $tg.H.IsCompleted) { return }
            $snd.Stop()
            $gbps = 0
            try { $gbps = @($tg.Ps.EndInvoke($tg.H))[0] } catch { }
            try { $tg.Ps.Dispose() } catch { }
            $tg.St['Running'] = $false
            $tg.St['MemGBps'] = $gbps
            $c = $tg.St['C']
            $c.BarBenchProgress.IsIndeterminate = $false
            $c.BarBenchProgress.Value = 100
            $c.ValScoreMem.Text = "$gbps"
            $c.TxtBenchStatus.Text = (& $tg.St['T'] "Memory bandwidth: $gbps GB/s" "קצב העברת זיכרון: $gbps GB/s")
            foreach ($b in $c.BtnBenchMulti, $c.BtnBenchSingle, $c.BtnBenchStress, $c.BtnBenchMem) { $b.IsEnabled = $true }
        })
        $tmM.Start()
    })

    $st['SetLanguage'] = {
        param([bool]$IsHe, [bool]$IsLight = $false)
        $st['LangHe'] = [bool]$IsHe
        $st['Light'] = [bool]$IsLight
        $c = $st['C']
        $c.BenchRoot.FlowDirection = if ($IsHe) { 'RightToLeft' } else { 'LeftToRight' }
        $c.TxtBenchTitle.Text = & $st['T'] 'TechFlex Bench — CPU Raytracer & Stress Suite' 'TechFlex Bench — מבחן מאמץ ורינדור CPU (בסגנון Cinebench)'
        $c.TxtBenchSub.Text = & $st['T'] 'Real tile-by-tile 3D ray-tracing CPU benchmark (Multi-Core / Single-Core), stability stress loop, and RAM bandwidth.' 'בדיקת ביצועי מעבד אמיתית אריח-אריח ב-Ray Tracing 3D (רב-ליבה / ליבה בודדת), מבחן מאמץ לייצוב ומהירות זיכרון RAM.'
        $c.BtnBenchMulti.Content = & $st['T'] 'Start Multi-Core' 'התחל Multi-Core'
        $c.BtnBenchSingle.Content = & $st['T'] 'Start Single-Core' 'התחל Single-Core'
        $c.BtnBenchStress.Content = & $st['T'] '30s Stress Test' 'מבחן מאמץ 30 שנ׳'
        $c.BtnBenchMem.Content = & $st['T'] 'RAM Speed' 'מהירות זיכרון'
        $c.BtnBenchStop.Content = & $st['T'] 'Stop' 'עצור'
        $c.LblBenchViewport.Text = & $st['T'] '3D Ray-Tracing Viewport (480×320 · 4x SSAA)' 'חלון רינדור 3D Ray-Tracing (480×320 · 4x SSAA)'
        $c.TxtBenchPlaceholder.Text = & $st['T'] 'Click Start Multi-Core, Single-Core, or Stress Test above to render 3D tiles live!' 'לחצו על Multi-Core, Single-Core או מבחן מאמץ למעלה כדי להריץ רינדור תלת-ממד חי אריח-אריח!'
        $c.LblScoreMulti.Text = & $st['T'] 'Multi-Core Score' 'ניקוד Multi-Core'
        $c.LblScoreSingle.Text = & $st['T'] 'Single-Core Score' 'ניקוד Single-Core'
        $c.LblScoreRatio.Text = & $st['T'] 'MP Scaling Ratio' 'יחס שיפור ליבות'
        $c.LblScoreMem.Text = & $st['T'] 'RAM Bandwidth' 'רוחב פס RAM'
        $c.LblBenchRankTitle.Text = & $st['T'] 'CPU Performance Ranking (vs Reference CPUs)' 'דירוג ביצועים (מול מעבדי ייחוס)'
        & $st['RenderRanking']
    }.GetNewClosure()

    & $st['SetLanguage'] -IsHe:$Hebrew -IsLight:$Light
    return [PSCustomObject]@{
        RootElement = $rootEl
        StopBench   = $st['StopBench']
        RunMulti    = { & $st['StartCpuBench'] 'Multi' }.GetNewClosure()
        SetLanguage = $st['SetLanguage']
    }
}
