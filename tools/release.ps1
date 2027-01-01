[CmdletBinding()]
param([string]$Godot = 'godot_console.exe', [switch]$SkipTests, [switch]$FullVerification,
      [switch]$BakeShaders = ($env:OS -eq 'Windows_NT'), [switch]$StageTour, [switch]$NoArchive,
      [string]$Template, [switch]$Headless)

$ErrorActionPreference = 'Stop'
if ($Headless) { $BakeShaders = $false }
if ($SkipTests -and $FullVerification) { throw 'Select either -SkipTests or -FullVerification.' }
$root = Split-Path $PSScriptRoot -Parent
$outputRoot = Join-Path $root 'Build'
$build = if ($StageTour) { Join-Path $outputRoot 'Review320' } else { $outputRoot }
$target = Join-Path $build $(if ($StageTour) { 'Windows' } else { 'WorldRace' })
$game = Join-Path $root 'Game'
$version = (& $Godot --version | Select-Object -First 1).Trim()
if ($version -notmatch '^4\.8\.stable\.') { throw "Godot 4.8 stable required, got $version" }

# Prefer an installed release template. An extracted local copy in Build is
# sufficient on a development machine with no globally installed templates.
$installed = if ($Template) {
    (Resolve-Path -LiteralPath $Template).Path
} else {
    Join-Path $env:APPDATA 'Godot/export_templates/4.8.stable/windows_release_x86_64.exe'
}
$local = Join-Path $outputRoot 'windows_release_x86_64.exe'
$null = New-Item -ItemType Directory -Force -Path $target
$oldData = $env:APPDATA
$pending = $null

function Invoke-WorldRaceGodot([string]$Name, [string[]]$Arguments, [string]$Project = $game) {
    $out = Join-Path $build "$Name.out"
    $log = Join-Path $build "$Name.log"
    if ($Name -eq 'import') {
        # Godot counts 0-100 twice: first during discovery and then for the
        # actual files. Match filenames so the scan cannot fill the display.
        $next = 0
        $progress = [Diagnostics.Stopwatch]::StartNew()
        & $Godot --headless --path $Project --log-file $log @Arguments 2>&1 |
            ForEach-Object {
                if ($_ -match '\[\s*(\d+)%\s*\].*?reimport\b.*?\|\s*(.+\.(?:png|jpg|svg|glb|wav|ogg))\b') {
                    $percent = [int]$Matches[1]
                    if ($percent -ge $next -or $progress.Elapsed.TotalSeconds -ge 45) {
                        Write-Host "Godot import $percent% - $($Matches[2])"
                        $next = 5 * ([Math]::Floor($percent / 5) + 1)
                        $progress.Restart()
                    }
                }
                $_
            } | Out-File -LiteralPath $out -Encoding utf8
    } else {
        & $Godot --headless --path $Project --log-file $log @Arguments *> $out
    }
    $code = $LASTEXITCODE
    if ($code -ne 0 -or (Select-String -LiteralPath $out -Pattern '^(SCRIPT |SHADER )?ERROR:' -Quiet)) {
        Get-Content -LiteralPath $out -Tail 35
        throw "$Name failed ($code). See $out"
    }
    Write-Output "$Name OK"
}

function Invoke-WorldRaceCheck([string]$Script, [string[]]$Flags = @(), [string]$Suffix = '') {
    $label = "$Script$Suffix"
    $options = @('--test')
    if ($Script -eq 'test_surfaces' -and !$FullVerification) { $options += '--build-inputs' }
    if ($Script -notin @('test_mix','test_audio','test_cup_music')) { $options += '--silent' }
    $options += $Flags
    Invoke-WorldRaceGodot $label (@('--quit-after','20000','--script',"res://tests/$Script.gd",'--') + $options)
    $log = Join-Path $build "$label.out"
    if (!(Select-String -LiteralPath $log -Pattern '\b0 failures\b' -Quiet)) {
        throw "$label did not report a successful run. See $log"
    }
}

function Invoke-WorldRaceRenderCheck([string]$Name) {
    $out = Join-Path $build ($Name + '_gpu.log')
    $report = Join-Path $build ($Name + '_gpu.out')
    $runner = Join-Path $PSScriptRoot 'render_windows.py'
    $scriptPath = Join-Path $game ("tests/$Name.gd")
    # Each distance subject draws four frames per depth and detail tier plus
    # warmup and teardown. At 65 subjects this already exceeds 20,000 frames.
    # Require the final summary below even on a clean exit at the safety limit.
    $limit = if ($Name -eq 'test_distance') { 120000 } else { 20000 }
    python $runner --path $game --resolution 640x480 --disable-vsync --quit-after $limit --log-file $out --script $scriptPath -- --test --silent *> $report
    $code = $LASTEXITCODE
    if ($code -ne 0 -or !(Test-Path -LiteralPath $out) -or
            (Select-String -LiteralPath $out -Pattern '^(SCRIPT |SHADER )?ERROR:' -Quiet) -or
            !(Select-String -LiteralPath $out -Pattern '\b0 failures\b' -Quiet)) {
        Get-Content -LiteralPath $report -Tail 15
        throw "$Name GPU test failed ($code). See $out"
    }
    Write-Output "$Name GPU OK"
}

try {
    $env:APPDATA = Join-Path $build 'User'
    $private = Join-Path $env:APPDATA 'Godot/export_templates/4.8.stable'
    $null = New-Item -ItemType Directory -Force -Path $private
    if (Test-Path -LiteralPath $installed) {
        Copy-Item -LiteralPath $installed -Destination $private -Force
    } elseif (Test-Path -LiteralPath $local) {
        Copy-Item -LiteralPath $local -Destination $private -Force
    } elseif (!(Test-Path -LiteralPath (Join-Path $private 'windows_release_x86_64.exe'))) {
        throw 'Install the official Godot 4.8 export templates or put windows_release_x86_64.exe in Build.'
    }
    if (-not $SkipTests -or $FullVerification) {
        python -B (Join-Path $root 'Art/Tour/test_progression.py')
        if ($LASTEXITCODE -ne 0) { throw 'Cup profile verification failed.' }
        python -B (Join-Path $root 'Art/Tour/test_stunt_mix.py')
        if ($LASTEXITCODE -ne 0) { throw 'Loop, vertical bend or fire-wheel distribution failed.' }
    }
    if ($FullVerification) {
        python -B (Join-Path $root 'Art/guardrails.py') --strict
        if ($LASTEXITCODE -ne 0) { throw 'Road junction verification failed.' }
        python -B (Join-Path $root 'Art/Tour/test_weaving.py')
        if ($LASTEXITCODE -ne 0) { throw 'Track crossing verification failed.' }
        python -B (Join-Path $root 'Art/Audio/check_scores.py')
        if ($LASTEXITCODE -ne 0) { throw 'Race recording verification failed.' }
        python -B (Join-Path $root 'Art/Environment/watershed.py') --check
        if ($LASTEXITCODE -ne 0) { throw 'Terrain survey validation failed.' }
        python -B (Join-Path $root 'Art/Tour/wetland.py') --check
        if ($LASTEXITCODE -ne 0) { throw 'Oasis root and shoreline validation failed.' }
        python -B (Join-Path $root 'Art/Audio/test_variety.py')
        if ($LASTEXITCODE -ne 0) { throw 'Repeated backing in the race arrangements.' }
        python -B (Join-Path $root 'Art/Tour/test_ice.py') --probe (Join-Path $build 'ice-paths.json')
        if ($LASTEXITCODE -ne 0) { throw 'Ice coverage verification failed.' }
        python (Join-Path $PSScriptRoot 'cc0_check.py')
        if ($LASTEXITCODE -ne 0) { throw 'CC0 source verification failed.' }
    }
    # Dynamic ShaderMaterials have no serialized scene of their own.
    # Register new weather, scenery and menu shaders before the baker scans.
    if ($BakeShaders -or $FullVerification) {
        python -B (Join-Path $root 'Art/Environment/coatings.py')
        if ($LASTEXITCODE -ne 0) { throw 'Material bank generation failed.' }
    }
    Write-Output 'Importing resources. The first run may take 30 minutes or more.'
    Invoke-WorldRaceGodot 'import' @('--import')
    if (!$SkipTests) {
        foreach ($script in 'test_ownership','test_garage','test_bodywork','test_design_grid','test_cups','test_duel','test_graph','test_ground','test_weather','test_light','test_surfaces','test_form_levels','test_leaf_coverage','test_junction','test_guardrails','test_launch',
                 'test_banks','test_fields','test_clearance','test_weight','test_chassis','test_ratings','test_assistance','test_motion','test_freeflight','test_airinput','test_subtick','test_handling','test_contact','test_impacts','test_ghost',
                 'test_devices','test_haptics','test_grid','test_fair_play','test_rival_grid','test_nitrox','test_crests','test_combo','test_traffic','test_switches','test_pickups',
                 'test_wall_impact','test_airways','test_districts','test_wetland','test_access','test_vertical','test_pressure','test_glacier',
                 'test_tour_menu','test_cup_focus','test_tour_progress','test_tour_flow','test_tour_save','test_licences','test_language','test_event_tasks','test_unlock_menu','test_unlock_paths','test_unlocks','test_unlock_saves','test_flyby','test_cup_entries',
                 'test_race','simulate','test_limits','test_release','profile_migration','test_profile_play','test_finish_line') {
            Invoke-WorldRaceCheck $script
        }
        Invoke-WorldRaceCheck 'test_event_goals' @('--intro')
        Invoke-WorldRaceCheck 'test_task_panel' @('--intro')
        Invoke-WorldRaceCheck 'test_cup_results' @('--intro')
        if ($FullVerification) {
            Invoke-WorldRaceCheck 'test_camera' @('--metered','--tour') '_tour'
            Invoke-WorldRaceCheck 'test_quality' @('--tour') '_tour'
        } else {
            Invoke-WorldRaceCheck 'test_camera' @('--metered')
            Invoke-WorldRaceCheck 'test_quality' @('--all')
        }
        Invoke-WorldRaceCheck 'test_traversal' @('--all')
        Invoke-WorldRaceCheck 'test_mix' @('--mix')
        Invoke-WorldRaceCheck 'test_audio' @('--mix')
        Invoke-WorldRaceCheck 'test_cup_music' @('--mix','--native')
        Invoke-WorldRaceCheck 'test_podium' @('--finish')
        $rates = if ($FullVerification) {48,50,59,60,75,90,120,144,165,180,240,360} else {60,165}
        foreach ($rate in $rates) {
            $name = "test_presentation_$rate"
            Invoke-WorldRaceGodot $name @('--fixed-fps',"$rate",'--quit-after','2500',
                '--script','res://tests/test_presentation.gd','--','--test','--silent')
            if (!(Select-String -LiteralPath (Join-Path $build "$name.out") -Pattern '^Presentation \d+ samples, 0 failures' -Quiet)) {
                throw "Camera test at $rate Hz did not finish."
            }
        }
        if ($FullVerification) {
            Invoke-WorldRaceCheck 'test_abyss_run'
            Invoke-WorldRaceCheck 'test_bindings'
            Invoke-WorldRaceCheck 'test_airfleet'
            Invoke-WorldRaceCheck 'test_airfleet' @('--tour') '_tour'
            Invoke-WorldRaceCheck 'test_assistance' @('--tour-ramps') '_tour'
            Invoke-WorldRaceCheck 'test_pickups' @('--tour') '_tour'
            Invoke-WorldRaceCheck 'test_clearance' @('--tour') '_tour'
            Invoke-WorldRaceCheck 'test_padlaps'
            Invoke-WorldRaceCheck 'test_padlaps' @('--coast') '_coast'
            Invoke-WorldRaceCheck 'test_keys' @('--all') '_all'
            Invoke-WorldRaceCheck 'test_keys' @('--all','--period','18','--car','3') '_18mega'
            Invoke-WorldRaceCheck 'test_keys' @('--all','--period','18','--car','1') '_18sling'
            Invoke-WorldRaceCheck 'test_sessions' @('--all')
            Invoke-WorldRaceCheck 'test_suspension' @('--dense')
            Invoke-WorldRaceCheck 'test_design_drives'
            Invoke-WorldRaceCheck 'test_paint_drive' @('--checkpoint')
            Invoke-WorldRaceCheck 'test_licence_drive' @('--all','--after-paints')
            if (!(Select-String -LiteralPath (Join-Path $build 'test_licence_drive.out') -SimpleMatch '32 licences, 9 cups, 0 failures' -Quiet)) {
                throw 'The unlock drive did not finish with all vehicles and cups.'
            }
            Invoke-WorldRaceCheck 'test_cups' @('--tour') '_tour'
            Invoke-WorldRaceCheck 'test_tour_worlds' @('--final','--low','--split') '_split'
            foreach ($targetSpeed in 43,50) {
                Invoke-WorldRaceCheck 'test_ice_line' @('--probe',(Join-Path $build 'ice-paths.json'),'--pace',"$targetSpeed") "_$targetSpeed"
            }
            Invoke-WorldRaceCheck 'test_ice_line' @('--probe',(Join-Path $build 'ice-paths.json'),'--pace','50','--entry','68') '_braking'
            Invoke-WorldRaceCheck 'test_tour_lines'
            Invoke-WorldRaceCheck 'test_stick_load' @('--all')
            python -B (Join-Path $root 'Art/Tour/test_steering.py') --log (Join-Path $build 'test_stick_load.log')
            if ($LASTEXITCODE -ne 0) { throw 'Steering load or feature comparison failed.' }
            python -B (Join-Path $root 'Art/Tour/test_progression.py') --log (Join-Path $build 'test_stick_load.log')
            if ($LASTEXITCODE -ne 0) { throw 'Cup steering effort check failed.' }
            Invoke-WorldRaceCheck 'test_side_lanes'
            Invoke-WorldRaceCheck 'test_motion' @('--strips') '_strips'
            Invoke-WorldRaceCheck 'test_shortcut_time'
            Invoke-WorldRaceCheck 'test_shortcut_time' @('--classic') '_classic'
            Invoke-WorldRaceCheck 'test_shortcut_time' @('--successive','--fleet') '_double'
            # Margins between the standard entry speeds on the two most sensitive exits.
            Invoke-WorldRaceCheck 'test_shortcut_time' @('--classic','--track','vj2','--lip','16','--model','19','--speed','85,92,94,96') '_emerald'
            Invoke-WorldRaceCheck 'test_shortcut_time' @('--classic','--track','sc1','--lip','22','--model','18','--speed','85,89,92,93,94,96,100','--mode','1') '_city'
            Invoke-WorldRaceCheck 'test_route_pairs'
            Invoke-WorldRaceCheck 'test_tour_sight'
            Invoke-WorldRaceCheck 'test_tour_drive'
            Invoke-WorldRaceCheck 'test_landings'
            Invoke-WorldRaceCheck 'test_tour_drive' @('--approaches') '_runins'
            Invoke-WorldRaceCheck 'test_tour_drive' @('--approaches','--early-line') '_runins_early'
            Invoke-WorldRaceCheck 'test_combo' @('--all') '_all'
            Invoke-WorldRaceCheck 'test_banks' @('--all') '_all'
            Invoke-WorldRaceCheck 'test_districts' @('--all') '_all'
            Invoke-WorldRaceCheck 'test_rival_pace' @('--grid') '_grid'
            Invoke-WorldRaceCheck 'test_rival_pace' @('--tour','--compare-levels') '_same_car'
            Invoke-WorldRaceCheck 'test_collection'
            Invoke-WorldRaceCheck 'test_routes'
            Invoke-WorldRaceCheck 'test_cars' @('--all')
        } else {
            Invoke-WorldRaceCheck 'test_sessions'
            Invoke-WorldRaceCheck 'test_cars'
        }
        Invoke-WorldRaceGodot 'profile_write' @('--script','res://tests/profile_roundtrip.gd','--','--write')
        Invoke-WorldRaceGodot 'profile_read' @('--script','res://tests/profile_roundtrip.gd')
    }
    if ($BakeShaders -and $FullVerification) {
        Invoke-WorldRaceRenderCheck 'test_distance'
        Invoke-WorldRaceRenderCheck 'test_surfaces'
        Invoke-WorldRaceRenderCheck 'test_specimens'
        Invoke-WorldRaceRenderCheck 'test_island_lod'
        Invoke-WorldRaceRenderCheck 'test_snow_lod'
        Invoke-WorldRaceRenderCheck 'test_wetland'
    }
    if ($BakeShaders) {
        Write-Output 'Preparing D3D12 shaders and exporting World Race ...'
        # The shader baker needs a real rendering device. Isolate the editor
        # on a temporary Win32 desktop just like the GPU benchmarks.
        $runner = Join-Path $PSScriptRoot 'render_windows.py'
        $out = Join-Path $build 'export.out'
        $report = Join-Path $build 'export-isolation.out'
        $destination = Join-Path $target 'WorldRace.exe'
        $null = New-Item -ItemType Directory -Force -Path $target
        python $runner --path $game --rendering-driver d3d12 --resolution 1152x648 --verbose --log-file $out --export-release "Windows Desktop" $destination -- --test --silent *> $report
        if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $out) -or
                (Select-String -LiteralPath $out -Pattern '^(SCRIPT |SHADER )?ERROR:' -Quiet) -or
                !(Select-String -LiteralPath $out -Pattern '\[\s*DONE\s*\] baking_shaders' -Quiet) -or
                !(Select-String -LiteralPath $report -Pattern 'Verified removal of test desktop' -Quiet)) {
            Get-Content -LiteralPath $report -Tail 10
            throw "Could not finish the isolated shader export. See $out and $report"
        }
        # A successful export alone can contain just the built-in shaders.
        # Each Forward+ spatial program has colour and prepass permutations.
        $spatial = @(Get-ChildItem -LiteralPath $game -Filter '*.gdshader' -File -Recurse |
            Where-Object { Select-String -LiteralPath $_.FullName -Pattern '^shader_type spatial;' -Quiet })
        $variants = @(Select-String -LiteralPath $out -Pattern '/shader_cache/[^ ]+\.d3d12\.cache$')
        $sceneCount = @($variants | Where-Object { $_.Line -match '/SceneForwardClusteredShaderRD/' }).Count
        if (!$spatial.Count -or $sceneCount -lt (2 * $spatial.Count)) {
            throw "Only $sceneCount scene shader entries for $($spatial.Count) spatial programs. See $out"
        }
        Write-Output "export OK, $($variants.Count) baked D3D12 shaders including $sceneCount scene variants"
    } else {
        Write-Output 'Exporting World Race without shader baking ...'
        Invoke-WorldRaceGodot 'export' @('--export-release', 'Windows Desktop', (Join-Path $target 'WorldRace.exe'))
    }
    $runtime = Join-Path $target 'WorldRace.exe'
    $pack = Join-Path $target 'WorldRace.pck'
    $template = Join-Path $private 'windows_release_x86_64.exe'
    python -B (Join-Path $PSScriptRoot 'verify_windows_export.py') $template $runtime (Join-Path $game 'assets/WorldRace.ico')
    if ($LASTEXITCODE -ne 0) { throw 'Windows runtime or icon verification failed.' }
    if ((Get-Item -LiteralPath $pack).Length -eq 0) { throw 'Empty game pack.' }
    Invoke-WorldRaceGodot 'pack_startup' @('--main-pack', $pack, '--quit-after', '10', '--', '--silent') $target
    if (!$SkipTests) {
        # Source scripts are excluded from the pack. Run a separate test driver
        # against the shipped scenes and bytecode from the release directory.
        $languageCheck = Join-Path $game 'tests/test_language.gd'
        Invoke-WorldRaceGodot 'pack_language' @('--main-pack', $pack, '--quit-after', '2400', '--script', $languageCheck, '--', '--test', '--silent') $target
        if (!(Select-String -LiteralPath (Join-Path $build 'pack_language.out') -Pattern '^Language: \d+ captions, \d+ checks, 0 failures' -Quiet)) {
            throw 'The packaged language menu, translations or saved settings did not pass.'
        }
        $audioCheck = Join-Path $game 'tests/test_audio.gd'
        Invoke-WorldRaceGodot 'pack_audio' @('--main-pack', $pack, '--audio-driver', 'Dummy', '--quit-after', '2400', '--script', $audioCheck, '--', '--test', '--mix') $target
        if (!(Select-String -LiteralPath (Join-Path $build 'pack_audio.out') -Pattern '\b0 failures\b' -Quiet)) {
            throw 'The packaged audio menu and sound banks did not pass.'
        }
        $music = Join-Path $game 'tests/test_cup_music.gd'
        Invoke-WorldRaceGodot 'pack_music' @('--main-pack', $pack, '--audio-driver', 'Dummy', '--quit-after', '20000', '--script', $music, '--', '--test', '--mix', '--native') $target
        if (!(Select-String -LiteralPath (Join-Path $build 'pack_music.out') -Pattern '\b0 failures\b' -Quiet)) {
            throw 'The packaged music could not be played and looped on every track.'
        }
        $check = Join-Path $game 'tests/test_release.gd'
        Invoke-WorldRaceGodot 'pack_session' @('--main-pack', $pack, '--quit-after', '2400', '--script', $check, '--', '--silent') $target
        if (!(Select-String -LiteralPath (Join-Path $build 'pack_session.out') -Pattern '\b0 failures\b' -Quiet)) {
            throw 'The packaged session did not pass.'
        }
        $wetlandCheck = Join-Path $game 'tests/test_wetland.gd'
        Invoke-WorldRaceGodot 'pack_wetland' @('--main-pack', $pack, '--quit-after', '2400', '--script', $wetlandCheck, '--', '--test', '--silent') $target
        if (!(Select-String -LiteralPath (Join-Path $build 'pack_wetland.out') -Pattern '^WETLAND [1-9]\d* plants, .* checks, 0 failures$' -Quiet)) {
            throw 'The packaged oasis vegetation did not pass.'
        }
        # The export filter deliberately omits reserve layouts. Verify that
        # every scheduled world has its road, detail kit, light field and cards.
        $worlds = Join-Path $game 'tests/test_tour_worlds.gd'
        Invoke-WorldRaceGodot 'pack_worlds' @('--main-pack', $pack, '--quit-after', '2400', '--script', $worlds, '--', '--test', '--silent', '--final') $target
        if (!(Select-String -LiteralPath (Join-Path $build 'pack_worlds.out') -Pattern '^TOUR WORLDS [1-9]\d* tracks, [1-9]\d* checks, 0 failures' -Quiet)) {
            throw 'A scheduled world or a preview resource is missing in the Windows export.'
        }
        if ($BakeShaders -and $FullVerification) {
            # Check the final pack. Model substitutes, instancing and alpha
            # cutouts can change sight lines after the Blender clearance pass.
            $countLine = Select-String -LiteralPath (Join-Path $build 'pack_worlds.out') -Pattern '^TOUR WORLDS (\d+) tracks,'
            $worldCount = [int]$countLine.Matches[0].Groups[1].Value
            $sensor = Join-Path $game 'tests/test_flyby_clear.gd'
            $depthLog = Join-Path $build 'pack_preview_depth.log'
            $report = Join-Path $build 'pack_preview_depth.out'
            python -B $runner --path $target --main-pack $pack --rendering-driver d3d12 --resolution 1152x648 --log-file $depthLog --script $sensor -- --test --silent --fine *> $report
            $status = $LASTEXITCODE
            # --fine samples 49 positions along each of five travelling shots
            # and 10 positions on the grid, per track.
            $expected = "^INTRO DEPTH $worldCount tracks, $($worldCount*255) frames, [0-9]+ edges, 0 failures"
            if ($status -ne 0 -or $worldCount -lt 1 -or !(Test-Path -LiteralPath $depthLog) -or
                    (Select-String -LiteralPath $depthLog -Pattern 'ERROR:' -Quiet) -or
                    !(Select-String -LiteralPath $depthLog -Pattern $expected -Quiet) -or
                    !(Select-String -LiteralPath $report -Pattern 'Verified removal of test desktop' -Quiet)) {
                throw "Packaged camera clearance failed. See $depthLog and $report"
            }
            Write-Output "Intro depth on $worldCount tracks OK"
        }
    }
    if ($BakeShaders -and !$SkipTests) {
        $startup = Join-Path $build 'shader_cache.out'
        python (Join-Path $PSScriptRoot 'verify_shader_cache.py') --package $target --logs $build *> $startup
        if ($LASTEXITCODE -ne 0 -or !(Select-String -LiteralPath $startup -Pattern 'Both warm starts verified, 0 failures' -Quiet)) {
            Get-Content -LiteralPath $startup -Tail 18
            throw "Shader cache check failed. See $startup"
        }
        Write-Output 'Cold and warm starts of Windows EXE and packaged race OK'
    }
    $noticeArgs = @('--script','res://tests/notices.gd')
    if ($StageTour) { $noticeArgs += @('--','--stage-tour') }
    Invoke-WorldRaceGodot 'notices' $noticeArgs
    & (Join-Path $PSScriptRoot 'build_launcher.ps1') -Target $target
    $files = 'WorldRaceLauncher.exe','WorldRace.exe','WorldRace.pck','Licenses.txt' | ForEach-Object {Join-Path $target $_}
    foreach ($file in $files) {
        if (!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-Item -LiteralPath $file).Length -eq 0) { throw "Missing or empty file $file" }
    }
    if ($NoArchive) {
        Write-Output "Windows folder ready in $target"
        return
    }
    $archive = Join-Path $build 'WorldRace-Windows-x64.zip'
    # Stream each file, including the game pack which is larger than 2 GiB.
    # Publish the ZIP only after validating the contents of every entry.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $scratch = Join-Path $build ('WorldRace-' + [Guid]::NewGuid().ToString('N') + '.partial.zip')
    $writer = [System.IO.Compression.ZipFile]::Open($scratch,[System.IO.Compression.ZipArchiveMode]::Create)
    # A name collision must never give cleanup ownership of another file.
    $pending = $scratch
    try {
        foreach ($file in $files) {
            $name = [System.IO.Path]::GetFileName($file)
            $null = [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $writer, $file, $name, [System.IO.Compression.CompressionLevel]::Optimal)
        }
    } finally { $writer.Dispose() }
    $zip = [System.IO.Compression.ZipFile]::OpenRead($pending)
    try {
        if ($zip.Entries.Count -ne $files.Count) { throw 'Unexpected ZIP contents.' }
        foreach ($file in $files) {
            $entry = $zip.GetEntry([System.IO.Path]::GetFileName($file))
            if (!$entry) { throw "Missing in ZIP: $file" }
            $stream = $entry.Open()
            try { $hash = (Get-FileHash -InputStream $stream).Hash } finally { $stream.Dispose() }
            if ($hash -ne (Get-FileHash -LiteralPath $file).Hash) { throw "ZIP mismatch: $file" }
        }
    } finally { $zip.Dispose() }
    Move-Item -LiteralPath $pending -Destination $archive -Force
    $pending = $null
    Write-Output 'ZIP contents OK'
    Get-FileHash -LiteralPath $archive -Algorithm SHA256
} finally {
    $env:APPDATA = $oldData
    if ($pending -and (Test-Path -LiteralPath $pending -PathType Leaf)) {
        $partial = Get-Item -LiteralPath $pending -Force
        if ($partial.DirectoryName -eq $build -and $partial.Name -match '^WorldRace-[0-9a-f]{32}\.partial\.zip$' -and
            !($partial.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Remove-Item -LiteralPath $partial.FullName -ErrorAction Stop
        }
    }
}
