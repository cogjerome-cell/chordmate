# Chordmate - Consolidated COG Worship offline songs update
# Adds/updates all six songs in one run. Existing catalog entries are preserved.
$ErrorActionPreference = 'Stop'

$projectRoot = Get-Location
$jsonPath = Join-Path $projectRoot 'assets\songs\built_in_songs.json'
if (-not (Test-Path $jsonPath)) {
    throw "Hindi makita ang $jsonPath. Patakbuhin ito mula sa Chordmate project folder."
}

$backupPath = "$jsonPath.backup_cog_worship_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
Copy-Item $jsonPath $backupPath -Force

try {
    $parsed = Get-Content $jsonPath -Raw -Encoding UTF8 | ConvertFrom-Json; $existing = @($parsed)
} catch {
    throw "Hindi mabasa ang existing JSON catalog. Hindi ito na-overwrite. Error: $($_.Exception.Message)"
}

$updates = @(
    @{
        Title = @'
Double Portion
'@
        Artist = @'
COG Worship
'@
        Key = @'
Bm
'@
        Lyrics = @'
[Intro]
[Bm] [G] [D] [A]
[Bm] [G] [D] [A]
[Bm] [G] [D] [A]
[Bm] [G] [D]

[Verse]
[A]We have been an[G]ointed
[A]Chosen
[D]And Favored
[G]We can do amazing
[A]Wonders
[D]And great things
[F#]Through Christ our God

[Pre-Chorus]
[G]You lavishly gave us your love
[Em]By sending your one and only [F#]son

[Chorus]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]

[Interlude]
[Bm] [G] [D] [A] Yeah
[Bm] [G] [D]

[Verse]
[A]We have been an[G]ointed
[A]Chosen
[D]And Favored
[G]We can do amazing
[A]Wonders
[D]And great things
[F#]Through Christ our God

[Pre-Chorus]
[G]You lavishly gave us your love
[Em]By sending your one and only [F#]son
[G]You lavishly gave us your love
[Em]By sending your one and only [F#]son

[Chorus]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]

[Bridge Instrumental]
[Bm] [Bm] [Bm] [Bm]

[Bridge]
[Bm]When we have Jesus
[Bm]We have everything
[Bm]When we have Jesus
[Bm]We have victory
[Bm]When we have Jesus
[Bm]We have everything
[Bm]When we have Jesus
[Bm]We have victory

[Bm]When we have [G]Je[D]sus [A]
[Bm]We have [G]everyt[D]hi[A]ng
[Bm]When we have [G]Jesus [A]
[Bm]We have v[G]ictor[F#]y
[Bm]When we have [G]Je[D]sus [A]
[Bm]We have [G]everyt[D]hi[A]ng
[Bm]When we have [G]Jesus [A]
[Bm]We have v[G]ictor[F#]y

[Pre-Chorus]
[G]You lavishly gave us your love
[Em]By sending your one and only [F#]son
[G]You lavishly gave us your love
[Em]By sending your one and only [F#]son

[Chorus]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]
[Bm]Jesus you're my treasure, [A]yeah [D] [A]
[Bm]You're my Double Portion [A] [D] [F#]

[Outro]
[Bm] [G] [D] [A] Yeah
[Bm] [G] [D] [A] Yeah
[Bm]Jesus you're my tr[G]easure, y[D]ea[A]h
[Bm]Jesus you're my treasure!
[Bm]
'@
    },
    @{
        Title = @'
Shekinah Glory
'@
        Artist = @'
COG Worship
'@
        Key = @'
D
'@
        Lyrics = @'
[Intro]
[D] [C] [D] [Gm]
[D] [C] [D] [Gm]

[Verse]
[D]I see the Lord exalted high
[C]Angels bow down before you now
[D]Trumpets prepare the way for the Lord
[Em] [D] [A#] [A]
[G] [F#] [D]
[Em]Heavens break open for the world
[Bb] [C] [Gm] [A]

[Chorus]
[D]Glory [C]
[Bm]Shekinah glory [C]
[D]Holy of holies [C]
[A]We exalt thee [B]
[E]Glory [D]
[C#m]Shekinah glory [D]
[E]Holy of holies [D]
[Bsus]We exalt thee

[N.C.]Glory
[N.C.]Shekinah glory
[N.C.]Holy of holies
[B]We exalt thee

[E]Glory [F#m]
[E]Shekinah glory [Am]
[B]Holy of holies [F#m]
[A] [E] [Bsus]We exalt thee
[Bsus]We exalt thee
[Bsus]We exalt thee
[F#m] [G#m]We exalt thee
[F#m] [G#m]We exalt thee
[F#m] [B]We exalt thee
[Asus2] [B]We exalt thee

[Bridge]
[E]Jesus [D] [C#m] [B]we ex-alt
[E]Jesus [D] [C#m] [B]we ex-alt
[E]Jesus [D] [C#m] [B]we ex-alt thee

[Bridge]
[C#m]Jesus [B]we exalt
[E]Jesus [A]we exalt
[E]Jesus [B] [F#m] [B]we exalt thee
[B]We exalt thee
[B]We exalt thee

[End]
[C] [D]Glory Glory
[A] [Bsus]Glory Glory
[Cadd9] [D]Glory Glory
[E]Glory
'@
    },
    @{
        Title = @'
God's People
'@
        Artist = @'
COG Worship
'@
        Key = @'
B
'@
        Lyrics = @'
[Intro]
[B] [E] [C#m] [Asus2]
[B] [E] [C#m] [Asus2]

[Verse 1]
[B]We are your people
[E]We are the reason why you came
[G#m7]Amazing Grace that saves
[Asus2]That lifted us from the miry clay

[B]We are your people
[E]We are the reason why you came
[G#m7]Amazing Grace that saves
[Asus2]That lifted us from the miry clay

[Pre-Chorus]
[F#]Heaven is open, the clouds are watching
[E]Over all the earth that says you're always there
[F#]Never surrender your love that's so relentless
[E]You never fail to give
[Emaj7#11]Your love that sets us free

[Chorus]
[B]We are, we are
[E]The people of the Lord
[C#m7]We are the light of the world
[A]And salt that brings hope to all
[B]We are, we are
[E]The bearer of the word
[C#m7]Let's share his love to all the nations
[A]Spread his Glory, all the people of the Lord

[Verse 2]
[B]We are your people
[E]We are the reason why you came
[G#m7]Amazing Grace that saves
[Asus2]That lifted us from the miry clay

[B]We are your people
[E]We are the reason why you came
[G#m7]Amazing Grace that saves
[Asus2]That lifted us from the miry clay

[Pre-Chorus]
[F#]Heaven is open, the clouds are watching
[E]Over all the earth that says you're always there
[F#]Never surrender your love that's so relentless
[E]You never fail to give
[Emaj7#11]Your love that sets us free

[Chorus]
[B]We are, we are
[E]The people of the Lord
[C#m7]We are the light of the world
[A]And salt that brings hope to all
[B]We are, we are
[E]The bearer of the word
[C#m7]Let's share his love to all the nations
[A]Spread his Glory, all the people of the Lord

[B] [A] [G#] [E] [D#] [A] [B]
[B] [A] [G#] [E] [D#] [A] [B]
[B] [A] [G#] [E] [D#] [A] [B]
[B] [A] [G#] [E] [D#] [A] [B]

[Bridge]
[B]We are, we are
[C#m7]We are God's People
[B]We have, we have
[C#m]We have God's favor
[B]We are, we are
[C#m7]We are God's People
[B]We have, we have
[C#m]We have God's favor

[C#]We are, we are
[D#m7]We are God's people
[Fm]We are, we are
[F#]We are victorious
[C#]We are, we are
[D#m7]We are God's people
[Fm7]We are, we are
[B]We are victorious

[Chorus - Key Change]
[C#]We are, we are
[F#]The people of the Lord
[D#m]We are the light of the world
[Bsus2]And salt that brings hope to all
[C#]We are, we are
[F#]The bearer of the word
[D#m]Let's share his love to all the nations
[Bsus2]Spread his Glory, all the people of the Lord

[C#] [F#]
[D#m] [Bsus2]All the people of the Lord
[C#]All the people of the Lord
[F#] [D#m]All the people of the Lord
[Bsus2]Spread God's Glory
[C#]All the people of the Lord

[Outro]
[C#] [Bsus2] [C#/A#] [C#/A]
[C#] [D#m] [Fm7] [F#]
'@
    },
    @{
        Title = @'
Fulfill
'@
        Artist = @'
COG Worship
'@
        Key = @'
D
'@
        Lyrics = @'
[Intro]
[D] [A] [Gsus2]
[G] [D/F#]
[D] [A] [Gsus2]
[A] [D/F#]

[Verse]
[Bm]Walking past these walls You broke for me
[G]Never have I doubted all the plans You have
[D] [A]for me
[Bm]I have seen You open up new doors
[F#m]Couldn't comprehend such a love like Yours
[Bm] [G] [D]

[Bm]Faithful God whose promises fulfilled
[G]From here I see the reasons all the doors
[A]You've closed for me
[Bm]Secured me from my failing ways I know
[F#m]Now I won't be moved I will trust in You
[Bm] [G] [D]

[Chorus]
[D]My God has never failed me yet
[Em]He will deliver me I know
[Bm]He holds the power that can break my limits
[A] [G]now
[Em]He won't fail me [D]He'll never fail me [G]

[Interlude]
[D] [A] [Gsus2]
[G] [D/F#]
[D] [A] [Gsus2]
[A] [D/F#]

[Verse]
[Bm]Faithful God whose promises fulfilled
[G]From here I see the reasons all the doors
[A]You've closed for me
[Bm]Secured me from my failing ways I know
[F#m]Now I won't be moved I will trust in You
[Bm] [G] [D]

[Chorus]
[D]My God has never failed me yet
[Em]He will deliver me I know
[Bm7]He holds the power that can break my limits
[A] [G]now
[Em]He won't fail me [D]He'll never fail me [G]
[D]My God has never failed me yet
[Em]He will deliver me I know
[Bm7]He holds the power that can break my limits
[A] [G]now
[Em]He won't fail me [D]He'll never fail me [G]

[Instrumental]
[G] [Bm] [A] [F#m]
[Bm7] [A]

[Bridge]
[G]I know right here right now
[Bm7]I'll see those walls go down
[F#m]Just like You did before fulfill Your
[G]Covenant
[G]There is no power that limits Your
[Bm]greatness God
[F#m]The doors of promises I see wide
[G]open now

[G]I know right here right now
[Bm7]I'll see those walls go down
[F#m]Just like You did before fulfill Your
[G]Covenant
[G]There is no power that limits Your
[Bm]greatness God
[F#m]The doors of promises I see wide
[G]open now

[Em7]I know right here right now
[Bm7]I'll see those walls go down
[F#m]Just like You did before fulfill Your
[G]Covenant
[G]There is no power that limits Your
[Bm7]greatness God
[F#m]The doors of promises I see wide
[G] [A]open now

[A]I see wide open now
[Bm7] [F#m]
[F#m]I see wide open now
[G] [A]
[A]I see wide open now
[Bm7] [F#m]
[F#m]I see wide open now

[Chorus]
[D]My God has never failed me yet
[Em]He will deliver me I know
[Bm7]He holds the power that can break my limits
[A] [G]now
[Em]He won't fail me [D]He'll never fail me [G]
[D]My God has never failed me yet
[Em]He will deliver me I know
[Bm7]He holds the power that can break my limits
[A] [G]now
[Em]He won't fail me [D]He'll never fail me [G]
[D]My God has never failed me yet
[Em]He will deliver me I know
[Bm]He holds the power that can break my limits
[A] [G]now
[Em]He won't fail me [D]He'll never fail me [G]
[Em]He won't fail me [D]He'll never fail me [G]
[Em]He won't fail me [D]He'll never fail me [Gsus2]
'@
    },
    @{
        Title = @'
Apaw
'@
        Artist = @'
COG Worship
'@
        Key = @'
C
'@
        Lyrics = @'
[Verse]
[C]Ako ay lalapit sa presensya Mo
[G/B]Maghihintay Sayo aking Panginoon
[F]Sa Iyong kapangyarihan
[G]At sa kaya Mong gawin
[Em7]Magtitiwala akong muli
[Dm] [G]

[Pre-Chorus]
[Dm]Sa milagro Mong hatid
[C/E]Sa pag-ibig Mong batid
[F] [G]

[Chorus]
[F]Luluwalhatiin Ka
[Em]Papasalamatan Ka [Am]
[Dm]Wala Kang katulad
[Am]Dakila Ka't tapat [C]
[F]Sa aking paghihintay
[Em]Aapaw nang walang humpay [Am]
[Dm]Ang papuri't pagsamba Sayo [G]

[Tag]
[F]Oh Panginoon [G]
[F]Oh Panginoon [G]
[F]Oh Panginoon [G]
[Am]Oh Panginoon [G]

[Coda]
[F]Umaagos, umaapaw
[G]Ang pag-ibig Mong tapat
[F]Bumubuhos na presensiya
[G]At biyaya Mong sapat

[Chorus]
[F]Luluwalhatiin Ka
[Em]Papasalamatan Ka [Am]
[Dm]Wala Kang katulad
[Am]Dakila Ka't tapat [C]
[F]Sa aking paghihintay
[Em]Aapaw nang walang humpay [Am]
[Dm]Ang papuri't pagsamba Sayo [G]
'@
    },
    @{
        Title = @'
Forward
'@
        Artist = @'
COG Worship
'@
        Key = @'
Am
'@
        Lyrics = @'
[Intro]
[Am] [F] [C] [Em]
[Am] [F] [C] [Em]

[Verse]
[Am]God I am stepping out with You
[F]God I am moving on with You
[C]Your fire has burned down every chain [Em]

[Am]God I am stepping out with You
[F]God I am moving on with You
[C]Your voice has called me by name [Em]

[Pre-Chorus]
[F]Turn my faith into action
[F]There is no turning back
I'm moving forward

[Chorus]
[Am]Oh oh oh oh
[F]I'm stepping out into the unknown
[C]It's You who I am chasing after
[G]With You I am going further
[G]I'm moving forward

[Interlude]
[Am] [F] [C] [Em]

[Verse 2]
[Am]God I am stepping out with You
[F]God I am moving on with You
[C]Your fire has burned down every chain [Em]

[Am]God I am stepping out with You
[F]God I am moving on with You
[C]Your voice has called me by name [Em]

[Pre-Chorus]
[F]Turn my faith into action
[F]There is no turning back
I'm moving forward

[Chorus]
[Am]Oh oh oh oh
[F]I'm stepping out into the unknown
[C]It's You who I am chasing after
[G]With You I am going further
[G]I'm moving forward

[Bridge]
[Am]So I'll dance and shout
[Am]'Cause Your love has called me
[F] [G]Now I'm moving forward

[Am]So I'll sing my praise
[Am]'Cause Your love has called me
[F] [G]Now I'm moving forward
[F] [G]Now I'm moving forward
[Em]I'm moving forward
'@
    }
)

foreach ($entry in $updates) {
    $targetTitle = ([string]$entry.Title).Trim()
    $foundSongs = @()
    foreach ($catalogSong in $existing) {
        $catalogTitle = ([string]$catalogSong.title).Trim()
        if ($catalogTitle -ieq $targetTitle) {
            $foundSongs += $catalogSong
        }
    }

    if ($foundSongs.Count -gt 1) {
        throw "May duplicate entry para sa '$targetTitle'. Walang isinulat na update."
    }

    if ($foundSongs.Count -eq 1) {
        $song = $foundSongs[0]
        $song.artist = ([string]$entry.Artist).Trim()
        $song.key = ([string]$entry.Key).Trim()
        $song.lyrics = ([string]$entry.Lyrics).Trim()
        $song.referenceUrl = 'User-provided lyrics and chord arrangement'
        $song.isUserAdded = $false
        if ($null -eq $song.favorite) { $song.favorite = $false }
        Write-Host "Updated: $targetTitle" -ForegroundColor Cyan
    } else {
        $existing += [PSCustomObject]@{
            title = $targetTitle
            artist = ([string]$entry.Artist).Trim()
            key = ([string]$entry.Key).Trim()
            lyrics = ([string]$entry.Lyrics).Trim()
            referenceUrl = 'User-provided lyrics and chord arrangement'
            favorite = $false
            isUserAdded = $false
        }
        Write-Host "Added: $targetTitle" -ForegroundColor Green
    }
}

$json = ConvertTo-Json -InputObject @($existing) -Depth 100
$tempPath = "$jsonPath.tmp"
[System.IO.File]::WriteAllText($tempPath, $json + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))

# Validate temporary JSON before replacing the real catalog.
$parsedTemp = Get-Content $tempPath -Raw -Encoding UTF8 | ConvertFrom-Json; $verified = @($parsedTemp)
foreach ($entry in $updates) {
    $targetTitle = ([string]$entry.Title).Trim()
    $verifiedMatches = @()
    foreach ($catalogSong in $verified) {
        if (([string]$catalogSong.title).Trim() -ieq $targetTitle) {
            $verifiedMatches += $catalogSong
        }
    }
    if ($verifiedMatches.Count -ne 1 -or [string]::IsNullOrWhiteSpace([string]$verifiedMatches[0].lyrics)) {
        Remove-Item $tempPath -Force -ErrorAction SilentlyContinue
        throw "Verification failed for '$targetTitle'. Original catalog is untouched."
    }
}

Move-Item $tempPath $jsonPath -Force

Write-Host ''
Write-Host 'SUCCESS! Naidagdag/na-update ang lahat ng 6 COG Worship songs.' -ForegroundColor Green
Write-Host "Total songs in catalog: $($verified.Count)"
Write-Host "Backup: $backupPath"
Write-Host ''
Write-Host 'Next: flutter pub get'
Write-Host 'Then: flutter run'

