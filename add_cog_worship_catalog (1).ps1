# Chordmate - Add 10 COG Worship songs to the existing offline catalog.
# This script preserves all existing songs and creates a timestamped backup.

$ErrorActionPreference = "Stop"

$catalogPath = Join-Path (Get-Location) "assets\songs\built_in_songs.json"

if (-not (Test-Path $catalogPath)) {
    throw "Hindi makita ang catalog: $catalogPath. Patakbuhin ito mula sa Chordmate project folder."
}

$raw = Get-Content -LiteralPath $catalogPath -Raw -Encoding UTF8
try {
    $catalog = ConvertFrom-Json -InputObject $raw
} catch {
    throw "Hindi valid ang JSON ng built_in_songs.json. Walang binago sa file."
}

if ($catalog -isnot [System.Array]) {
    throw "Inaasahan ang JSON list/array. Walang binago sa file."
}

# Verified chord references are chord-only guides, not full song arrangements.
# Full copyrighted lyrics are intentionally not included.
$newSongs = @(
    @{
        title = "Apaw"
        artist = "COG Worship"
        key = "C"
        lyrics = "CHORDS (REFERENCE ONLY)`nC, G/B, Am, F, G, Em7, Dm, C/E, Em`n`nFull lyrics and exact chord placements are not included. Add an authorized copy to use the complete offline song."
        referenceUrl = "https://www.guitartabsexplorer.com/cog-worship/apaw-chords"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "Oh Yahweh"
        artist = "COG Worship"
        key = "E"
        lyrics = "CHORDS (REFERENCE ONLY)`nE, A, C#m, B, E/G#, F#m, G#m`n`nChord reference is based on a community chart. Verify the arrangement against the recording. Full lyrics are not included."
        referenceUrl = "https://guitarsongs.club/song/111853"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "Double Portion"
        artist = "COG Worship"
        key = "Bm"
        lyrics = "CHORDS (REFERENCE ONLY)`nBm, G, D, A, F#`n`nChord reference is based on a community chart. Verify the arrangement against the recording. Full lyrics are not included."
        referenceUrl = "https://www.musikord.com/chords/cog-worship/double-portion.html"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "Forward"
        artist = "COG Worship"
        key = "Am"
        lyrics = "CHORDS (REFERENCE ONLY)`nAm, F, C, Em, G, F/E`n`nChord reference is based on a community chart. Verify the arrangement against the recording. Full lyrics are not included."
        referenceUrl = "https://www.guitartabsexplorer.com/cog-worship/forward-chords"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "Power"
        artist = "COG Worship"
        key = "G"
        lyrics = "CHORDS (REFERENCE ONLY)`nG, D, Gsus2, A, Bm, D/F#, D2/F#, Em, Asus4`n`nChord reference is based on a community chart. Verify the arrangement against the recording. Full lyrics are not included."
        referenceUrl = "https://www.guitartabsexplorer.com/cog-worship/power-chords"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "Shekinah Glory"
        artist = "COG Worship"
        key = "B"
        lyrics = "CHORDS (REFERENCE ONLY)`nB, F, Bm, Fm, Cm, F#, Gm, G, F#m, C#m, Gsus4, Fsus2, Fadd9`n`nThis community chart has a distinctive arrangement. Verify the key and chords against your preferred recording. Full lyrics are not included."
        referenceUrl = "https://www.wikisongbook.com/cog-worship/shekinah-glory"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "God's People"
        artist = "COG Worship"
        key = "B"
        lyrics = "CHORDS (REFERENCE ONLY)`nB, E, C#m7, Asus2, F#, G#m7, Emaj7#11`n`nChord reference is based on a community chart in B. Alternate charts may use different keys. Full lyrics are not included."
        referenceUrl = "https://www.chords-and-tabs.net/song/name/cog-worship-gods-people"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "I Give My Praise"
        artist = "COG Worship"
        key = "Not verified"
        lyrics = "CHORDS NOT VERIFIED`nA reliable chord chart and original key have not yet been confirmed. Full lyrics are not included. Add an authorized lyric copy and verified chords when available."
        referenceUrl = "https://www.youtube.com/watch?v=n76KHSk3i-c"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "Yahweh Oh"
        artist = "COG Worship"
        key = "D"
        lyrics = "CHORDS (REFERENCE ONLY)`nD, A, Bm, G, Em, A/C#, E/G#, E, Asus2, C#m`n`nThe chart includes a modulation from D to E. Verify the arrangement against the recording. Full lyrics are not included."
        referenceUrl = "https://www.psalmnote.com/song/yahweh-oh-chords-cog-worship"
        favorite = $false
        isUserAdded = $false
    },
    @{
        title = "My Hallelujah"
        artist = "COG Worship"
        key = "D"
        lyrics = "CHORDS (REFERENCE ONLY)`nD, A, G, Bm, Em, F#m`n`nChord reference is based on a COG Worship recording chart. Verify the arrangement against the recording. Full lyrics are not included."
        referenceUrl = "https://chordu.com/chords-tabs-my-hallelujah-tbrncl-vol-1-visual-album-cog-worship-id_HpLqIuS-8Sg"
        favorite = $false
        isUserAdded = $false
    }
)

$added = 0
$alreadyThere = 0

foreach ($candidate in $newSongs) {
    $exists = $false
    foreach ($existing in $catalog) {
        $existingTitle = [string]$existing.title
        $existingArtist = [string]$existing.artist
        if ($existingTitle.Trim().ToLowerInvariant() -eq $candidate.title.Trim().ToLowerInvariant() -and
            $existingArtist.Trim().ToLowerInvariant() -eq $candidate.artist.Trim().ToLowerInvariant()) {
            $exists = $true
            break
        }
    }

    if ($exists) {
        $alreadyThere++
    } else {
        $catalog += [pscustomobject]$candidate
        $added++
    }
}

$backupPath = "$catalogPath.backup_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
Copy-Item -LiteralPath $catalogPath -Destination $backupPath

$json = ConvertTo-Json -InputObject @($catalog) -Depth 20
Set-Content -LiteralPath $catalogPath -Value $json -Encoding UTF8

# Validate the saved JSON before reporting success.
$check = Get-Content -LiteralPath $catalogPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($check -isnot [System.Array]) {
    Copy-Item -LiteralPath $backupPath -Destination $catalogPath -Force
    throw "Hindi pumasa sa JSON validation. Ibinalik ang backup."
}

Write-Host ""
Write-Host "SUCCESS: Na-update ang Chordmate offline catalog." -ForegroundColor Green
Write-Host "Idinagdag: $added song(s)"
Write-Host "Existing na kaya hindi dinoble: $alreadyThere song(s)"
Write-Host "Kabuuang songs sa catalog: $($check.Count)"
Write-Host "Backup: $backupPath"
Write-Host ""
Write-Host "PAALALA: Chord references lamang ang laman ng bagong entries; hindi kasama ang copyrighted full lyrics o exact lyric chord placement."
Write-Host "Next: flutter pub get"
Write-Host "Then: flutter run"
