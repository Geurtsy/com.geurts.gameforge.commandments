param([string]$RepositoryRoot = (Split-Path $PSScriptRoot -Parent), [switch]$RequireUnityEvidence)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$RepositoryRoot = [IO.Path]::GetFullPath($RepositoryRoot)
function Read-Json([string]$Relative) { return [IO.File]::ReadAllText((Join-Path $RepositoryRoot $Relative)) | ConvertFrom-Json }
function Require([bool]$Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
function Get-StableUnityVersion([string]$Value) {
    Require ($Value -match '^(?<build>\d+\.\d+\.\d+)f(?<release>\d+)$') "Invalid final Unity Editor version: $Value"
    return [version]("$($Matches.build).$($Matches.release)")
}
function Resolve-Owned([string]$Relative) {
    Require (-not [IO.Path]::IsPathRooted($Relative) -and $Relative -notmatch '(^|[\\/])\.\.([\\/]|$)') "Unsafe release path: $Relative"
    $path = [IO.Path]::GetFullPath((Join-Path $RepositoryRoot $Relative))
    Require ($path.StartsWith($RepositoryRoot.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) "Path escapes owner: $Relative"
    return $path
}
Require (Test-Path -LiteralPath (Resolve-Owned 'AGENTS.md.meta') -PathType Leaf) 'AGENTS.md lacks its Unity metadata; immutable Git packages cannot generate it.'
Require ([IO.File]::ReadAllText((Resolve-Owned 'AGENTS.md.meta')) -match '(?m)^guid: [0-9a-f]{32}\r?$') 'AGENTS.md has invalid Unity asset metadata.'
$package = Read-Json 'package.json'
$capability = Read-Json 'ForgeCapabilities.json'
$documents = Read-Json 'ReleaseDocumentation.json'
Require ($capability.schemaVersion -eq '1.0.0' -and $documents.schemaVersion -eq '1.0.0') 'Unsupported release metadata schema.'
Require ($capability.packageId -eq $package.name -and $documents.packageId -eq $package.name) 'Release package identity mismatch.'
Require ($capability.packageVersion -eq $package.version -and $documents.packageVersion -eq $package.version) 'Stale release capability/documentation version.'
Require ([version]$package.version -gt [version]$documents.previousVersion) 'The release must exceed its previous published version.'
$ids = @{}
foreach ($operation in $capability.operations) {
    Require ($operation.id -cmatch '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$' -and -not $ids.ContainsKey($operation.id)) "Invalid/duplicate operation: $($operation.id)"
    $ids[$operation.id] = $true
    $source = Resolve-Owned $operation.source
    Require (Test-Path -LiteralPath $source -PathType Leaf) "Missing operation source: $($operation.source)"
    $code = [IO.File]::ReadAllText($source)
    Require ($code.Contains($operation.symbol)) "Unsupported operation symbol: $($operation.symbol)"
    if ($operation.id -ne 'inspect_sources') { Require ($code.Contains('"' + $operation.id + '"')) "Operation ID absent from its owner source: $($operation.id)" }
}
$features = @{}
foreach ($feature in $capability.features) {
    Require ($feature.id -cmatch '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$' -and -not $features.ContainsKey($feature.id)) "Invalid/duplicate feature: $($feature.id)"
    $features[$feature.id] = $true
    Require ($feature.provider -in @('editor','runtime','none') -and -not [string]::IsNullOrWhiteSpace($feature.maturity)) "Invalid feature provider/maturity: $($feature.id)"
    Require ($feature.implemented -or @($feature.operations).Count -eq 0) "Planned feature advertises operations: $($feature.id)"
    foreach ($id in $feature.operations) { Require ($ids.ContainsKey($id)) "Unknown supported operation: $id" }
    Require (@($feature.validation).Count -gt 0) "Feature validation scope missing: $($feature.id)"
}
$expectedDependencies = @{}
foreach ($property in $package.dependencies.PSObject.Properties) { $expectedDependencies[$property.Name] = [string]$property.Value }
foreach ($dependency in $capability.prerequisites | Where-Object { $_.kind -eq 'package' -and $_.required }) {
    Require ($expectedDependencies.ContainsKey($dependency.id) -and $expectedDependencies[$dependency.id] -eq $dependency.minimumVersion) "Dependency declaration mismatch: $($dependency.id)"
}
foreach ($id in $expectedDependencies.Keys) {
    Require (@($capability.prerequisites | Where-Object { $_.id -eq $id -and $_.kind -eq 'package' -and $_.required -and $_.minimumVersion -eq $expectedDependencies[$id] }).Count -eq 1) "Dependency omitted from capabilities: $id"
}
if ($package.name -notin @('com.geurts.gameforge.god','com.geurts.gameforge.bigbang','com.geurts.gameforge.documentation')) {
    Require ($expectedDependencies.ContainsKey('com.geurts.gameforge.god')) 'God dependency missing.'
    Require (@($expectedDependencies.Keys | Where-Object { $_ -like 'com.geurts.*' -and $_ -ne 'com.geurts.gameforge.god' }).Count -eq 0) 'A peer integration became mandatory.'
}
if ($package.name -in @('com.geurts.gameforge.bigbang','com.geurts.gameforge.documentation')) { Require (-not $expectedDependencies.ContainsKey('com.geurts.gameforge.god')) 'Independent adapter/installer acquired a God dependency.' }
$current = @($documents.currentDocuments)
$history = @($documents.historicalDocuments)
Require (@($current | Where-Object { $_ -in $history }).Count -eq 0) 'Current and historical documentation overlap.'
foreach ($relative in $current) {
    $path = Resolve-Owned $relative
    Require (Test-Path -LiteralPath $path -PathType Leaf) "Missing current guide: $relative"
    $text = [IO.File]::ReadAllText($path)
    $blocks = [regex]::Matches($text, '(?s)<!-- GEURTS-RELEASE-CONTEXT:BEGIN -->\s*```json\s*(?<json>.*?)\s*```\s*<!-- GEURTS-RELEASE-CONTEXT:END -->')
    Require ($blocks.Count -eq 1) "Current guide lacks one release context: $relative"
    $context = $blocks[0].Groups['json'].Value | ConvertFrom-Json
    Require ($context.packageId -eq $package.name -and $context.packageVersion -eq $package.version) "Stale current guide: $relative"
    $claims = @{}; foreach ($property in $context.dependencies.PSObject.Properties) { $claims[$property.Name] = [string]$property.Value }
    Require ($claims.Count -eq $expectedDependencies.Count) "Current guide dependency count mismatch: $relative"
    foreach ($id in $expectedDependencies.Keys) { Require ($claims.ContainsKey($id) -and $claims[$id] -eq $expectedDependencies[$id]) "Current guide dependency mismatch: $relative / $id" }
    # Current prose may state dependency minimums, but old introductions and explicitly historical sections retain their original identities.
    $prose = [regex]::Split($text, '(?im)^#{1,6}\s+(?:change\s*log|release history|version history)\b')[0]
    foreach ($line in $prose -split "`r?`n") {
        if ($line -match '(?i)\b(?:historical|introduced|original|provenance|migration|minimum compatibility profile)\b' -or $line -notmatch '(?i)\b(?:requires?|depend(?:s|ency)?|install|use|manifest|minimum|mandatory)\b') { continue }
        foreach ($id in $expectedDependencies.Keys) {
            $alias = if ($id -eq 'com.geurts.gameforge.god') { '(?:God|com\.geurts\.gameforge\.god)' } else { [regex]::Escape($id) }
            foreach ($claim in [regex]::Matches($line, '(?i)' + $alias + '\*{0,2}\s+\*{0,2}(?<version>\d+\.\d+\.\d+)')) {
                Require ($claim.Groups['version'].Value -eq $expectedDependencies[$id]) "Stale prose dependency: $relative / $id / $($claim.Groups['version'].Value)"
            }
        }
    }
    foreach ($claim in [regex]::Matches($text, '(?m)^Release\s+(?<version>\d+\.\d+\.\d+)(?:\s|[.,:]|$)')) { Require ($claim.Groups['version'].Value -eq $package.version) "Stale current release prose: $relative" }
    foreach ($match in [regex]::Matches($text, '(?m)^# [^\r\n]*?(?<version>\d+\.\d+\.\d+)\s*$')) { Require ($match.Groups['version'].Value -eq $package.version) "Stale current guide heading: $relative" }
    foreach ($match in [regex]::Matches($text, '\]\((?<path>[^)]+)\)')) {
        $link = [Uri]::UnescapeDataString($match.Groups['path'].Value.Trim('<','>').Split('#')[0])
        if ($link -eq '' -or $link -match '^[a-zA-Z][a-zA-Z0-9+.-]*:' -or $link.StartsWith('/')) { continue }
        $resolved = [IO.Path]::GetFullPath((Join-Path (Split-Path $path -Parent) $link))
        if ($resolved.StartsWith($RepositoryRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { Require (Test-Path -LiteralPath $resolved) "Broken current guide link: $relative -> $link" }
    }
}
Require ([IO.File]::ReadAllText((Resolve-Owned 'README.md')).Contains('(Documentation~/AIUsability.md)')) 'The package entry point must link supported AI usage.'
foreach ($relative in $history) { Require (Test-Path -LiteralPath (Resolve-Owned $relative) -PathType Leaf) "Missing explicitly classified historical document: $relative" }
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $RepositoryRoot 'Documentation~') -File -Filter '*.md') {
    $relative = 'Documentation~/' + $file.Name
    Require ($relative -in $current -or $relative -in $history) "Unclassified documentation: $relative"
}
foreach ($example in $documents.examples) {
    $path = Resolve-Owned $example.source
    Require ((Test-Path -LiteralPath $path -PathType Leaf) -and [IO.File]::ReadAllText($path).Contains($example.symbol)) "Missing supported example: $($example.source)"
    $sourceText = [IO.File]::ReadAllText($path).Replace("`r`n", "`n").TrimEnd()
    $found = $false
    foreach ($relative in $current) {
        $text = [IO.File]::ReadAllText((Resolve-Owned $relative)).Replace("`r`n", "`n")
        $sample = [regex]::Match($text, '(?s)<!-- GEURTS-EXAMPLE: ' + [regex]::Escape($example.source) + ' -->\s*```csharp\n(?<code>.*?)\n```')
        if ($sample.Success) { Require ($sample.Groups['code'].Value.TrimEnd() -ceq $sourceText) "Guide example differs from compile-checked source: $relative"; $found = $true }
    }
    Require $found "Supported example is absent from current guides: $($example.source)"
}
# Check ordinary Git identity and recorded semantic results for the tested Editor configurations.
if ($RequireUnityEvidence) {
    $evidence = Read-Json 'Documentation~/AIUsabilityValidation.json'
    $minimumUnity = Get-StableUnityVersion "$($package.unity).$($package.unityRelease)"
    $testedUnity = Get-StableUnityVersion $evidence.unityVersion
    Require ($evidence.packageId -ceq $package.name -and $evidence.packageVersion -ceq $package.version -and
        $testedUnity -ge $minimumUnity -and $capability.validation.unityVersion -ceq $evidence.unityVersion) 'Unity evidence does not match the current adapter release or supported Editor baseline.'
    $commit = $evidence.testedSourceCommit
    Require ($commit -cmatch '^[0-9a-f]{40}$') 'Unity evidence must identify an exact Git candidate.'
    & git -C $RepositoryRoot merge-base --is-ancestor $commit HEAD
    Require ($LASTEXITCODE -eq 0) 'The tested source commit must be present in the candidate Git history.'
    & git -C $RepositoryRoot diff --quiet $commit -- package.json Editor Tests Tools~/Examples
    Require ($LASTEXITCODE -eq 0) 'The adapter source or executable example differs from the Unity-tested Git candidate.'
    foreach ($scenario in @('standalone_adapter', 'with_god_owner')) {
        $records = @($evidence.scenarios | Where-Object { $_.id -ceq $scenario })
        Require ($records.Count -eq 1) "Missing isolated adapter validation: $scenario"
        $result = $records[0]
        $source = $result.adapter
        Require ($source.packageId -ceq $package.name -and $source.version -ceq $package.version -and
            $source.source -ceq 'git' -and $source.commit -ceq $commit -and
            $source.gitUrl -ceq "https://github.com/Geurtsy/com.geurts.gameforge.commandments.git#$commit") "The adapter did not resolve from its exact Git candidate: $scenario"
        $withGod = $scenario -ceq 'with_god_owner'
        Require ($result.godPresent -eq $withGod -and ($null -ne $result.god) -eq $withGod -and
            $result.failed -eq 0 -and $result.skipped -eq 0 -and $result.exampleCompiled) "Unity adapter tests and example did not pass: $scenario"
        if ($withGod) {
            $god = $result.god
            Require ($god.packageId -ceq 'com.geurts.gameforge.god' -and $god.source -ceq 'git' -and
                $god.commit -cmatch '^[0-9a-f]{40}$' -and $god.gitUrl -ceq "https://github.com/Geurtsy/com.geurts.gameforge.god.git#$($god.commit)") 'The God handoff must use an exact God Git source.'
        }
        $passedTests = @($result.passedTests)
        Require ($passedTests.Count -eq $result.passed) "Adapter test results are incomplete: $scenario"
        foreach ($test in @('AdapterHasNoMenuRegistrationsOrAutomaticInitializersOrUpdater',
                'BothPublicNamespacesShareTheGodOwnerOrTheSameMissingOwnerExplanation', 'LegacyConsentNeverInvokesItsCallback',
                'RestoredHandoffReconstructionRetainsOneStatusAndReachableOwnerAction')) {
            Require ("Geurts.GameForge.Documentation.Tests.CompatibilityTests.$test" -cin $passedTests) "Adapter test did not run: $scenario / $test"
        }
        $compiler = $result.compiler
        Require ($compiler.diagnosticPolicyVersion -ceq 'native-default-diagnostics-v1' -and
            $compiler.testedSourceCommit -ceq $commit -and $compiler.unityVersion -ceq $evidence.unityVersion -and
            $compiler.diagnostics -eq 0 -and $compiler.inputsUnchanged) "Default compiler diagnostics are missing or do not match source: $scenario"
        Require (@($compiler.assemblies | Where-Object { $_.diagnostics -ne 0 -or $_.sourceCount -lt 1 }).Count -eq 0) "Compiler assembly result is invalid: $scenario"
        foreach ($assembly in @('Geurts.GameForge.Documentation.Editor', 'Geurts.GameForge.Documentation.Editor.Tests')) {
            Require (@($compiler.assemblies | Where-Object { $_.assembly -ceq $assembly }).Count -eq 1) "Missing compiler assembly result: $scenario / $assembly"
        }
    }
}
[pscustomobject]@{ Package=$package.name; Version=$package.version; CurrentGuides=$current.Count; Operations=@($capability.operations).Count; UnityEvidenceRequired=[bool]$RequireUnityEvidence } | ConvertTo-Json -Compress
