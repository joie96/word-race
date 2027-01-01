[CmdletBinding()]
param(
    [ValidateSet('both','first','second','encode','demo','demoencode','scenery','scenerytest')][string]$Part = 'both',
    [string]$Godot = 'godot_console.exe',
    [string]$Encoder = 'ffmpeg.exe',
    [switch]$KeepRaw
)
# Record the real game losslessly, in a copy of the project. Its startup
# resolution governs the Movie Maker's output. No user preferences change.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$build = Join-Path $root 'Build'
$game = Join-Path $root 'Game'
$root = (Resolve-Path -LiteralPath $root).ProviderPath
$work = Join-Path $build 'Tour26'
$scenery = $Part -in 'scenery','scenerytest'
if ($scenery -and $KeepRaw) { throw 'The scenery tour streams directly into FFmpeg.' }
$transient = !$KeepRaw -and ($scenery -or $Part -in 'both','demo')
$links = [System.IO.FileAttributes]::ReparsePoint
if ($transient) {
    $serial = 'Capture-' + [guid]::NewGuid().ToString('N')
    $null = New-Item -ItemType Directory -Force -Path $build
    if ((Get-Item -Force -LiteralPath $build).Attributes -band $links -or
        (Resolve-Path -LiteralPath $build).ProviderPath -ne [IO.Path]::Combine($root,'Build')) {
        throw 'Use a local project Build folder for recordings.'
    }
    $work = [IO.Path]::Combine($build,$serial)
    $null = New-Item -ItemType Directory -Path $work
}

# A complete capture owns an exclusive temporary directory. Partial takes
# and -KeepRaw use the named editing directory and are never cleaned here.
function Remove-TransientCapture {
    if (!$transient) { return }
    $targetPath = (Resolve-Path -LiteralPath $work).ProviderPath
    if ($serial -cnotmatch '^Capture-[0-9a-f]{32}$' -or
        $targetPath -ne [IO.Path]::Combine($root,'Build',$serial) -or
        (Get-Item -Force -LiteralPath $build).Attributes -band $links -or
        (Get-Item -Force -LiteralPath $targetPath).Attributes -band $links) {
        throw 'Cannot verify the temporary capture folder.'
    }
    $prefix = $targetPath + [System.IO.Path]::DirectorySeparatorChar
    foreach ($node in Get-ChildItem -LiteralPath $targetPath -Force -Recurse) {
        if (($node.Attributes -band $links) -or !$node.FullName.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) {
            throw 'Unexpected link in the temporary recording.'
        }
    }
    Remove-Item -LiteralPath $targetPath -Recurse -Force -ErrorAction Stop
    if (Test-Path -LiteralPath $targetPath) { throw 'Temporary capture remains.' }
}

function Publish-Gameplay {
    $project = Join-Path $work 'Game'
    $oldData = $env:APPDATA
    $utf8 = [System.Text.UTF8Encoding]::new($false)
    $null = New-Item -ItemType Directory -Force -Path $project
    $null = New-Item -ItemType Directory -Force -Path (Join-Path $work 'User')
    $demo = $Part -in 'demo','demoencode'
    $width = if ($demo) {1920} else {3840}
    $height = if ($demo) {1080} else {2160}
    $resolution = "${width}x$height"
    $runner = Join-Path $PSScriptRoot 'render_windows.py'

    function Invoke-TourCapture([string]$Reel) {
        $out = Join-Path $work "$Reel.out"
        $log = Join-Path $work "$Reel.log"
        if ($Reel -eq 'import') {
            & $Godot --headless --path $project --log-file $log --import *> $out
        } else {
            $dir = New-Item -ItemType Directory -Force -Path (Join-Path $work $Reel)
            $movie = Join-Path $dir.FullName 'frame.png'
            $script = if ($demo) {'handling_demo'} else {'showcase'}
            $options = @('--path',$project,'--resolution',$resolution,'--verbose','--log-file',$log,
                '--write-movie',$movie,'--fixed-fps','60','--quit-after','5100',
                '--script',"res://tests/$script.gd",'--','--test',"--$Reel")
            if (!$demo) { $options += '--4k' }
            python $runner @options *> $out
        }
        $code = $LASTEXITCODE
        if ($code -ne 0 -or !(Test-Path -LiteralPath $log) -or
                (Select-String -LiteralPath $log -Pattern '^(SCRIPT |SHADER )?ERROR:|[1-9]\d* failures' -Quiet)) {
            Get-Content -LiteralPath $out -Tail 12
            throw "$Reel failed ($code). See $log"
        }
        if ($Reel -ne 'import') {
            if (!(Select-String -LiteralPath $log -Pattern '^Recorded .*, 0 failures\.' -Quiet) -or
                    !(Select-String -LiteralPath $out -Pattern 'Verified removal of test desktop' -Quiet) -or
                    !(Select-String -LiteralPath $log -Pattern "recording movie in ${width}.$height @ 60 FPS" -Quiet)) {
                throw "Incomplete recording. See $log and $out"
            }
            Get-Content -LiteralPath $log | Where-Object { $_ -match '^Drive |^RESULT |^Recorded ' }
        }
    }

    try {
        $env:APPDATA = Join-Path $work 'User'
        if ($Part -notin 'encode','demoencode') {
            foreach ($name in 'assets','core','menu','race','tests','ui','world') {
                Copy-Item -LiteralPath (Join-Path $game $name) -Destination $project -Recurse -Force
            }
            $cache = Join-Path $project '.godot'
            $source = Join-Path $game '.godot/imported'
            if (!(Test-Path -LiteralPath $cache) -and (Test-Path -LiteralPath $source)) {
                $null = New-Item -ItemType Directory -Path $cache
                Copy-Item -LiteralPath $source -Destination $cache -Recurse
            }
            $settings = Get-Content -Raw -LiteralPath (Join-Path $game 'project.godot')
            $settings = $settings.Replace('viewport_width=1280',"viewport_width=$width")
            $settings = $settings.Replace('viewport_height=720',"viewport_height=$height")
            $settings = $settings.Replace('window/size/mode=2','window/size/mode=0')
            [System.IO.File]::WriteAllText((Join-Path $project 'project.godot'),$settings,$utf8)
            Invoke-TourCapture 'import'
            if ($scenery) {
                $options = @($project,'--encoder',$Encoder)
                if ($Part -eq 'scenerytest') { $options += '--preview' }
                python (Join-Path $PSScriptRoot 'scenery_film.py') @options
                if ($LASTEXITCODE -ne 0) { throw 'Scenery recording failed.' }
                return
            }
            if ($Part -in 'both','first') { Invoke-TourCapture 'first' }
            if ($Part -in 'both','second') { Invoke-TourCapture 'second' }
            if ($Part -eq 'demo') {
                Invoke-TourCapture 'demo-a'
                Invoke-TourCapture 'demo-b'
            }
        }
    } finally {
        $env:APPDATA = $oldData
    }

    if ($Part -in 'first','second') { return }
    $reels = if ($demo) {'demo-a','demo-b'} else {'first','second'}

    # Read cut points from the same clock that controls the steering. Keep one
    # uninterrupted picture, with optional chapter navigation in a media player.
    $cuts = foreach ($reel in $reels) {
        foreach ($line in (Get-Content -Encoding utf8 -LiteralPath (Join-Path $work "$reel.log"))) {
            if ($line -match '^CUT (\d+) (\d+) (.+)$') {
                [pscustomobject]@{First=[int]$Matches[1]; Next=[int]$Matches[2]; Name=$Matches[3]; Reel=$reel}
            }
        }
    }
    $frames = $cuts[-1].Next
    if ($demo) {
        if ($cuts.Count -ne 22 -or $cuts[0].Name -ne 'Garage' -or $frames -ne 8060) {
            throw 'Missing comparison shots.'
        }
        $mid = ($cuts | Where-Object { $_.Reel -eq 'demo-b' } | Select-Object -First 1).First
        if ($mid -ne 4087) { throw 'Incorrect duration in the first driving reel.' }
        $marks = $cuts
        $file = 'WorldRace-Handling-2.6.2'
        $title = 'Handling demo'
        $stem = 'demo'
        $music = 'score2'
    } else {
        $vehicles = @($cuts | Where-Object { $_.Name.Contains(' / ') })
        if ($vehicles.Count -ne 15 -or $cuts[-1].Name -ne 'Finish line') { throw 'Missing races in recording.' }
        $mid = ($cuts | Where-Object { $_.Reel -eq 'second' } | Select-Object -First 1).First
        if ($frames -ne 6982 -or $mid -ne 3600) { throw 'Unexpected recording durations.' }
        $marks = @($cuts[0],[pscustomobject]@{First=$cuts[2].First; Name='Garage'},
                   [pscustomobject]@{First=$cuts[7].First; Name=$vehicles[0].Name})
        $marks += $vehicles[1..14]
        $marks += $cuts[-1]
        $file = 'WorldRace-Gameplay-2.6.2-4K'
        $title = '15 tracks'
        $stem = 'chapters'
        $music = 'score1'
    }
    $metadata = @(';FFMETADATA1',"title=World Race · $title",
                  "comment=Version 2.6.2 · Gameplay captured in Godot 4.8 · $resolution 60 fps")
    for ($i=0; $i -lt $marks.Count; $i++) {
        $from = $marks[$i].First
        $until = if ($i+1 -lt $marks.Count) {$marks[$i+1].First} else {$frames}
        $name = $marks[$i].Name
        $metadata += @('[CHAPTER]','TIMEBASE=1/60',"START=$from","END=$until","title=$name")
    }
    $index = Join-Path $work "$stem.ffmetadata"
    [System.IO.File]::WriteAllLines($index,[string[]]$metadata,$utf8)
    # PNG frames use the monitor's full RGB range. Convert to BT.709 once at
    # final encoding, and trim any empty frames written during orderly shutdown.
    $inputs = @()
    foreach ($reel in $reels) {
        $folder = Join-Path $work $reel
        $inputs += @('-framerate','60','-threads','3','-i',(Join-Path $folder 'frame%08d.png'),
            '-i',(Join-Path $folder 'frame.wav'))
    }
    $tail = $frames-$mid
    $composition = @(
        "[0:v]trim=end_frame=$mid,setpts=PTS-STARTPTS[v0]",
        "[2:v]trim=end_frame=$tail,setpts=PTS-STARTPTS[v1]",
        "[1:a]atrim=end_sample=$($mid*800),asetpts=N/SR/TB[a0]",
        "[3:a]atrim=end_sample=$($tail*800),asetpts=N/SR/TB[a1]",
        '[v0][a0][v1][a1]concat=n=2:v=1:a=1[play][engine]'
    )
    $score = 4
    $filter = ($composition + @(
        "[play]scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p,fade=in:n=12,fade=out:s=$($frames-48):n=48[movie]",
        "[${score}:a]aresample=48000,volume=0.257[music]",
        "[engine][music]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.927:level=false:latency=true,afade=in:ns=14400,afade=out:ss=$($frames*800-78400):ns=78400[mix]"
    )) -join ';'
    $target = Join-Path $build "$file.mp4"
    $pending = Join-Path $work "$file.tmp.mp4"
    $metadataId = [string]($score+1)
    $flags = @('-hide_banner','-nostdin','-v','error','-y','-filter_complex_threads','3') + $inputs + @(
        '-stream_loop','-1','-i',(Join-Path $game "assets/audio/$music.ogg"),
        '-f','ffmetadata','-i',$index,'-filter_complex',$filter,
        '-map','[movie]','-map','[mix]','-map_metadata',$metadataId,'-map_chapters',$metadataId,
        '-c:v','libx264','-preset','fast','-crf','16','-pix_fmt','yuv420p',
        '-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709',
        '-threads','6','-r','60','-video_track_timescale','60000','-c:a','aac','-b:a','224k','-movflags','+faststart',$pending)
    & $Encoder @flags
    if ($LASTEXITCODE) { throw 'FFmpeg encoding failed.' }
    $probe = & ffprobe.exe -v error -show_streams -show_chapters -of json $pending | ConvertFrom-Json
    $v = $probe.streams | Where-Object { $_.codec_type -eq 'video' }
    $a = $probe.streams | Where-Object { $_.codec_type -eq 'audio' }
    if ($LASTEXITCODE -ne 0 -or $v.nb_frames -ne $frames -or $v.width -ne $width -or
            $v.height -ne $height -or $v.avg_frame_rate -ne '60/1' -or
            $probe.chapters.Count -ne $marks.Count -or $a.channels -ne 2 -or $a.sample_rate -ne 48000) {
        throw 'The movie is incomplete.'
    }
    Move-Item -LiteralPath $pending -Destination $target -Force
    Write-Output "Gameplay $frames frames, $($marks.Count) chapters"
    Get-Item -LiteralPath $target | Select-Object Name,Length
}

try {
    Publish-Gameplay
} finally {
    if ($transient) {
        try {
            # Save the small diagnostics even when Godot or FFmpeg fails.
            $notes = Join-Path $build 'Tour26-last'
            $null = New-Item -ItemType Directory -Force -Path $notes
            if ((Get-Item -Force -LiteralPath $notes).Attributes -band $links) { throw 'Invalid log folder.' }
            foreach ($item in Get-ChildItem -LiteralPath $work -File) {
                if ($item.Extension -in '.log','.out','.ffmetadata' -and !($item.Attributes -band $links)) {
                    Copy-Item -LiteralPath $item.FullName -Destination $notes -Force
                }
            }
        } finally {
            Remove-TransientCapture
        }
    }
}
