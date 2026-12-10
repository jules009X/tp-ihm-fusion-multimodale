$List = $env:IHM_TTS_LIST -eq '1'
$Voice = $env:IHM_TTS_VOICE
$ErrorActionPreference = 'Stop'
[Console]::InputEncoding = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
try {
    $speaker = New-Object -ComObject SAPI.SpVoice
    $french = @($speaker.GetVoices() | Where-Object {
        $languages = $_.GetAttribute('Language') -split ';'
        @($languages | Where-Object { ([Convert]::ToInt32($_,16) -band 0x3ff) -eq 0x0c }).Count -gt 0
    })
    if ($french.Count -eq 0) { throw 'Aucune voix francaise SAPI disponible. Installer une voix francaise Windows.' }
    if ($List) { $french | ForEach-Object { [Console]::WriteLine($_.Id) }; exit 0 }
    $selected = @($french | Where-Object { $_.Id -eq $Voice })
    if ($selected.Count -ne 1) { throw 'Voix francaise SAPI introuvable.' }
    $speaker.Voice = $selected[0]
    $text = [Console]::In.ReadToEnd()
    # Texte traite comme donnee ; aucune evaluation de code PowerShell.
    $null = $speaker.Speak($text, 0)
    exit 0
} catch { [Console]::Error.WriteLine($_.Exception.Message); exit 3 }
