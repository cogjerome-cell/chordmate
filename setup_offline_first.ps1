$ErrorActionPreference = "Stop"

# Chordmate offline-first repair
# Run from the project root: .\setup_offline_first.ps1

$projectRoot = (Get-Location).Path
$mainPath = Join-Path $projectRoot "lib\main.dart"
$pubspecPath = Join-Path $projectRoot "pubspec.yaml"
$dataDir = Join-Path $projectRoot "assets\songs"
$dataPath = Join-Path $dataDir "built_in_songs.json"

if (!(Test-Path $mainPath)) { throw "Hindi makita ang lib\main.dart. Patakbuhin ang script mula sa Chordmate project root." }
if (!(Test-Path $pubspecPath)) { throw "Hindi makita ang pubspec.yaml." }

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
Copy-Item $mainPath "$mainPath.before_offline_$stamp.bak" -Force
Copy-Item $pubspecPath "$pubspecPath.before_offline_$stamp.bak" -Force
Write-Host "Backup created." -ForegroundColor Green

$main = Get-Content $mainPath -Raw
$pubspec = Get-Content $pubspecPath -Raw

# Add the asset bundle entry.
if ($pubspec -notmatch '(?m)^\s*assets/songs/') {
    if ($pubspec -notmatch '(?m)^flutter:\s*$') { throw "Hindi makita ang flutter: section sa pubspec.yaml." }
    if ($pubspec -match '(?m)^(\s*uses-material-design:\s*true\s*)$') {
        $pubspec = [regex]::Replace(
            $pubspec,
            '(?m)^(\s*uses-material-design:\s*true\s*)$',
            ('$1' + "`r`n  assets:`r`n    - assets/songs/"),
            1
        )
    } else {
        $pubspec = [regex]::Replace(
            $pubspec,
            '(?m)^flutter:\s*$',
            ("flutter:`r`n  uses-material-design: true`r`n  assets:`r`n    - assets/songs/"),
            1
        )
    }
}

# Add a loader helper after imports/constants, before main().
$loaderMarker = "void main() {"
if ($main -notmatch [regex]::Escape($loaderMarker)) { throw "Hindi makita ang main() insertion point." }
if ($main -notmatch 'loadBuiltInSongs') {
    $helper = @'
// Built-in songs are bundled with the app and are available offline.
Future<List<Song>> loadBuiltInSongs() async {
  final raw = await rootBundle.loadString('assets/songs/built_in_songs.json');
  final decoded = jsonDecode(raw.replaceFirst('\uFEFF', ''));
  if (decoded is! List) {
    throw const FormatException('Built-in song data must be a JSON list.');
  }
  return decoded
      .whereType<Map>()
      .map((item) => Song.fromJson(Map<String, dynamic>.from(item)))
      .map((song) => Song(
            title: song.title,
            artist: song.artist,
            key: song.key,
            lyrics: song.lyrics,
            referenceUrl: song.referenceUrl,
            favorite: song.favorite,
            isUserAdded: false,
          ))
      .toList();
}

'@
    $main = $main.Replace($loaderMarker, $helper + $loaderMarker)
}

# Replace the legacy empty-library placeholder on web with no placeholder.
$webPlaceholder = @'
      if (webSongs.isEmpty) {
        webSongs.add(
          Song(
            title: 'The Blessing',
            artist: 'Kari Jobe feat. Cody Carnes',
            key: 'G',
            lyrics: '',
            referenceUrl:
                'https://tabs.ultimate-guitar.com/tab/elevation-worship/the-blessing-chords-3014201',
          ),
        );
      }

'@
if ($main.Contains($webPlaceholder)) {
    $main = $main.Replace($webPlaceholder, '')
} else {
    Write-Host "Web placeholder block not found exactly; checking if already changed." -ForegroundColor Yellow
}

# Replace native migration placeholder with no placeholder.
$nativePlaceholder = @'
        if (migratedSongs.isEmpty) {
          migratedSongs.add(
            Song(
              title: 'The Blessing',
              artist: 'Kari Jobe feat. Cody Carnes',
              key: 'G',
              lyrics: '',
              referenceUrl:
                  'https://tabs.ultimate-guitar.com/tab/elevation-worship/the-blessing-chords-3014201',
            ),
          );
        }

'@
if ($main.Contains($nativePlaceholder)) {
    $main = $main.Replace($nativePlaceholder, '')
} else {
    Write-Host "Native placeholder block not found exactly; checking if already changed." -ForegroundColor Yellow
}

# After storage load, merge in bundled songs by title+artist without replacing user data.
$loadEnd = @'
      songs
        ..clear()
        ..addAll(await database.getAllSongs());
    }
  } catch (e) {
'@
$loadEndReplacement = @'
      songs
        ..clear()
        ..addAll(await database.getAllSongs());
    }

    // Merge bundled songs without deleting or overwriting existing songs.
    final builtIns = await loadBuiltInSongs();
    for (final builtIn in builtIns) {
      final exists = songs.any((song) =>
          song.title.trim().toLowerCase() == builtIn.title.trim().toLowerCase() &&
          song.artist.trim().toLowerCase() == builtIn.artist.trim().toLowerCase());
      if (!exists) songs.add(builtIn);
    }

    // Persist the merged list so built-in favorites are stored with user songs.
    await saveSongs();
  } catch (e) {
'@
if ($main.Contains($loadEnd)) {
    $main = $main.Replace($loadEnd, $loadEndReplacement)
} else {
    throw "Hindi mahanap ang eksaktong dulo ng loadSongs(). Walang binagong main.dart na ise-save."
}

# Built-in Songs is tab 0; My Songs is tab 1.
$filterOld = @'
    if (selectedTab == 1) {
      result = result.where((song) => song.isUserAdded).toList();
    }

'@
$filterNew = @'
    if (selectedTab == 0) {
      result = result.where((song) => !song.isUserAdded).toList();
    }

    if (selectedTab == 1) {
      result = result.where((song) => song.isUserAdded).toList();
    }

'@
if ($main.Contains($filterOld)) {
    $main = $main.Replace($filterOld, $filterNew)
} else {
    throw "Hindi mahanap ang song filtering block."
}

# Protect built-in songs from edit/delete; favorites remain available.
$menuOld = @'
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Edit'),
                ),
                PopupMenuItem(
                  value: 'favorite',
                  child: Text(
                    song.favorite
                        ? 'Remove Favorite'
                        : 'Add Favorite',
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete'),
                ),
              ],
'@
$menuNew = @'
              itemBuilder: (_) => [
                if (song.isUserAdded)
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit'),
                  ),
                PopupMenuItem(
                  value: 'favorite',
                  child: Text(
                    song.favorite
                        ? 'Remove Favorite'
                        : 'Add Favorite',
                  ),
                ),
                if (song.isUserAdded)
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete'),
                  ),
              ],
'@
if ($main.Contains($menuOld)) {
    $main = $main.Replace($menuOld, $menuNew)
} else {
    throw "Hindi mahanap ang song popup menu block."
}

# Rename first tab and hide add button on Built-in and Online tabs.
$main = $main.Replace("tabButton('All Songs', 0)", "tabButton('Built-in Songs', 0)")
$main = $main.Replace("floatingActionButton: selectedTab == 3", "floatingActionButton: (selectedTab == 0 || selectedTab == 3)")

# Ensure new manually-created songs remain marked as user-added.
# (Existing code already does this; no change needed.)

Set-Content -Path $mainPath -Value $main -Encoding UTF8
Set-Content -Path $pubspecPath -Value $pubspec -Encoding UTF8

New-Item -ItemType Directory -Force -Path $dataDir | Out-Null

$builtIns = @(
    @{
        title = "Amazing Grace"
        artist = "John Newton (Traditional)"
        key = "G"
        lyrics = @'
[G]Amazing [G7]grace, how [C]sweet the [G]sound
That [G]saved a [D]wretch like [G]me
I [G]once was [G7]lost, but [C]now am [G]found
Was [G]blind, but [D]now I [G]see

'Twas [G]grace that [G7]taught my [C]heart to [G]fear
And [G]grace my [D]fears re[G]lieved
How [G]precious [G7]did that [C]grace ap[G]pear
The [G]hour I [D]first be[G]lieved
'@
        referenceUrl = "Public-domain hymn text; traditional chord arrangement."
        favorite = $false
        isUserAdded = $false
    }
)

$builtIns | ConvertTo-Json -Depth 5 | Set-Content -Path $dataPath -Encoding UTF8

Write-Host "`nOffline-first files updated." -ForegroundColor Green
Write-Host "Built-in catalog created: assets\songs\built_in_songs.json"
Write-Host "`nNext run these commands:" -ForegroundColor Cyan
Write-Host "flutter pub get"
Write-Host "flutter analyze"
Write-Host "`nIf analyze reports errors, do not build yet; send the full error output."
