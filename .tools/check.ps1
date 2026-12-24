#Requires -Version 7.2
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Set-Location (Split-Path $PSScriptRoot)
$name = 'MelotechEUIQuickdraw'
$runtime = Get-Content .tools/runtime.txt
function Test-ManifestText([string]$Text, [string]$Expected) {
    $versions = [regex]::Matches($Text, '(?m)^## Version:\s*([^\r\n]+)')
    if ($versions.Count -ne 1) { throw 'Expected one version' }
    $version = $versions[0].Groups[1].Value
    if ($version -cnotmatch '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$' -or ($Expected -and $version -cne $Expected)) { throw 'Version mismatch' }
    $lines = $Text -split '\r?\n'
    foreach ($line in @('## Interface: 16001','## OptionalDeps: EllesmereUIQuickdraw',
        "## SavedVariables: $($name)DB","## IconTexture: Interface\AddOns\$name\MelotechSmall.tga")) {
        if ($line -cnotin $lines) { throw "Missing $line" }
    }
    $entries = @($lines | Where-Object { $_ -match '^\s*[^#\s]' })
    if ($entries.Count -ne 1 -or $entries[0] -cne 'Probe.lua') { throw 'Unexpected TOC load order or case' }
    return $version
}

$toc = Get-Content "$name.toc" -Raw
$version = Test-ManifestText $toc ''
foreach ($bad in @($toc.Replace('Probe.lua','probe.lua'),$toc.Replace('16001','999'),
    $toc.Replace('MelotechSmall.tga','missing.tga'),$toc.Replace($version,'0.0.0-invalid'),
    $toc.Replace('EllesmereUIQuickdraw','WrongDependency'),($toc + "`nExtra.lua"))) {
    $rejected = $false
    try { $null = Test-ManifestText $bad $version } catch { $rejected = $true }
    if (!$rejected) { throw 'Invalid TOC fixture accepted' }
}
$files = @(git ls-files --cached --others --exclude-standard)
if ($LASTEXITCODE) { throw 'Cannot list repository files' }
if (($runtime -join ',') -cne "$name.toc,Probe.lua,MelotechSmall.tga,LICENSE,BRANDING.md") { throw 'Review runtime inventory' }
foreach ($file in $runtime) {
    if ($file -cnotin $files -or !(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing $file" }
}
foreach ($file in $files -like '*.toc') {
    $null = Test-ManifestText (Get-Content -LiteralPath $file -Raw) $version
}
if ("## $version" -cnotin (Get-Content CHANGELOG.md)) { throw 'Missing changelog section' }
$meta = Get-Content .pkgmeta
# Check the tag packager's source inputs separately from the GitHub ZIP.
$notes = Get-Content RELEASE.md
if ($notes[0] -cne "## $version" -or !($notes -match '^\S.+$' | Select-Object -Skip 1)) { throw 'Review release notes' }
if ((Get-Content CHANGELOG.md | Where-Object { $_ -match '^## ' } | Select-Object -First 1) -cne "## $version") { throw 'Latest changelog version mismatch' }
$rules = ($meta | Where-Object { $_ -and $_ -notmatch '^#' }) -join "`n"
$prefix = "package-as: $name`nrequired-dependencies:`n  - 1477613-ellesmereui`nmanual-changelog: RELEASE.md`nignore:`n"
if (!$rules.StartsWith($prefix)) { throw 'Review CurseForge dependency, notes and ignore section' }
$meta = $rules.Substring($prefix.Length) -split "`n"
if ($meta -cmatch '^(?!  - [A-Za-z0-9._-]+$)') { throw 'Unexpected packaging directive' }
foreach ($file in $files) {
    if ($file -match '(^|/)(\.env($|\.)|.*\.(pem|key|pfx|bak|zip|log)$)') { throw "Private or generated file $file" }
    $root = $file.Split('/')[0]
    $excluded = "  - $root" -cin $meta
    if ($file -cin $runtime) {
        if ($excluded) { throw "Excluded runtime file $file" }
    } elseif ($file -ne '.pkgmeta' -and !$excluded) { throw "Review packaging for $file" }
    if ($file -notlike '*.tga' -and (Select-String -LiteralPath $file -Quiet -Pattern 'gh[pousr]_[a-zA-Z0-9]{30,}|github_pat_[\w]{40,}|-----BEGIN [A-Z ]*PRIVATE KEY-----')) { throw "Possible credential in $file" }
}
if ((Get-FileHash LICENSE).Hash -ne 'CFC7749B96F63BD31C3C42B5C471BF756814053E847C10F3EB003417BC523D30') {
    throw 'Review changes to the standard Apache 2.0 license'
}
if (!(Select-String -LiteralPath BRANDING.md -SimpleMatch 'MelotechSmall.tga' -Quiet)) { throw 'Review icon licensing' }
$lua = Get-Content Probe.lua -Raw
# Allow only the two non-priority routes on our private owner.
$dry = 'SetOverrideBindingClick(owner, false, "PAD1", "MelotechEUIQuickdrawSelect", selectClick)'
if ([regex]::Matches($lua, [regex]::Escape($dry)).Count -ne 1) { throw 'Review native A handoff' }
$lua = $lua.Replace($dry, '')
if ($lua -match 'ResolveAction|macrotext|eqd[TKV]"|RunMacro|:Click\(') {
    throw 'Quickdraw alone must resolve and execute actions'
}
$secureClick = 'self:SetAttribute("type", "click")'
if ([regex]::Matches($lua, [regex]::Escape($secureClick)).Count -ne 1 -or
    !$lua.Contains('menu:SetAttribute("eqdDefault", nil)') -or
    !$lua.Contains('proxy:SetAttribute("clickbutton", button)')) { throw 'Review secure Quickdraw delegation' }
$lua = $lua.Replace($secureClick, '')
if (!$lua.Contains('confirm:SetAttribute("type", "click")') -or
    !$lua.Contains('item.button:SetAttribute("eqdDefault", nil)') -or
    $lua.Replace('confirm:SetAttribute("type", "click")','').Contains('SetAttribute("type", "')) {
    throw 'Review click delegation and temporary default cleanup'
}
$reviewed = 'SetOverrideBindingClick(owner, false, "PAD2", name, cancelClick)'
if ([regex]::Matches($lua, [regex]::Escape($reviewed)).Count -ne 1 -or
    !$lua.Contains('ClearOverrideBindings(owner)') -or !$lua.Contains('self:ClearBindings()')) {
    throw 'Review temporary cancel ownership and cleanup'
}
$lua = $lua.Replace($reviewed, '')
if ($lua -match '\b\d+\.\d+\.\d+\b' -or $lua -notmatch 'C_AddOns\.GetAddOnMetadata' -or $lua -match '\b(SetBinding|SetOverrideBinding\w*|SetCVar|SetTempCVar|RemoveTempCVar|RunMacroText)\s*\(') {
    throw 'Review version, input or action change in diagnostic'
}
if ((Get-FileHash MelotechSmall.tga).Hash -ne '43010EFB88DD24426F07002344C9E39CD4E48267AEF463FE109BBB42E6E65317') { throw 'Unexpected icon' }

if (Get-Command lua5.1 -ErrorAction SilentlyContinue) {
    & lua5.1 .tools/tests.lua
    if ($LASTEXITCODE) { throw 'Lua checks failed' }
} elseif ($IsWindows -and (Test-Path 'C:\Program Files\obs-studio\bin\64bit\lua51.dll')) {
    # Local Lua 5.1-compatible library. No OBS process is launched.
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class QuickdrawLua {
    const string Lib = @"C:\Program Files\obs-studio\bin\64bit\lua51.dll";
    [DllImport(Lib)] public static extern IntPtr luaL_newstate();
    [DllImport(Lib)] public static extern void luaL_openlibs(IntPtr l);
    [DllImport(Lib)] public static extern int luaL_loadstring(IntPtr l,string s);
    [DllImport(Lib)] public static extern int lua_pcall(IntPtr l,int a,int b,int c);
    [DllImport(Lib)] public static extern IntPtr lua_tolstring(IntPtr l,int i,IntPtr len);
    [DllImport(Lib)] public static extern void lua_close(IntPtr l);
}
"@
    [Environment]::CurrentDirectory = $PWD.Path
    $state = [QuickdrawLua]::luaL_newstate()
    try {
        [QuickdrawLua]::luaL_openlibs($state)
        if ([QuickdrawLua]::luaL_loadstring($state, "dofile('.tools/tests.lua')") -or [QuickdrawLua]::lua_pcall($state,0,0,0)) {
            throw [Runtime.InteropServices.Marshal]::PtrToStringAnsi([QuickdrawLua]::lua_tolstring($state,-1,[IntPtr]::Zero))
        }
    } finally { [QuickdrawLua]::lua_close($state) }
} else { throw 'Install Lua 5.1 with lua5.1 on PATH' }
Write-Host "Validated $name $version"
