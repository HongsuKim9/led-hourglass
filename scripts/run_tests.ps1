param(
    [string[]]$Test=@(),
    [string]$IverilogPath='iverilog',
    [string]$VvpPath='vvp'
)
$ErrorActionPreference='Stop'
$repoRoot=Split-Path -Parent $PSScriptRoot
$sourceDir=Join-Path $repoRoot 'vivado/led_hourglass/led_hourglass.srcs/sources_1/new'
$testDir=Join-Path $repoRoot 'vivado/led_hourglass/led_hourglass.srcs/sim_1/new'
$resultDir=Join-Path $repoRoot '.local/test-results'
New-Item -ItemType Directory -Path $resultDir -Force | Out-Null
function Resolve-TestTool([string]$requested,[string]$fallback) {
    if(Test-Path -LiteralPath $requested){return (Resolve-Path -LiteralPath $requested).Path}
    $command=Get-Command $requested -ErrorAction SilentlyContinue
    if($command){return $command.Source}
    if(Test-Path -LiteralPath $fallback){return $fallback}
    throw "Tool not found: $requested. Install Icarus Verilog or pass the executable path."
}
$compiler=Resolve-TestTool $IverilogPath 'C:/iverilog/bin/iverilog.exe'
$runtime=Resolve-TestTool $VvpPath 'C:/iverilog/bin/vvp.exe'
$sourceFiles=@(Get-ChildItem -LiteralPath $sourceDir -Filter '*.v' -File | Sort-Object Name | ForEach-Object {$_.FullName})
$testFiles=@(Get-ChildItem -LiteralPath $testDir -Filter 'tb_*.v' -File | Sort-Object Name)
# Also accept -Test 'tb_one,tb_two' from shells that pass a comma list as one value.
$selected=@($Test | ForEach-Object {$_ -split ','} | Where-Object {$_})
if($selected.Count){
    foreach($name in $selected){if($name -notin $testFiles.BaseName){throw "Unknown test: $name"}}
    $testFiles=@($testFiles | Where-Object {$_.BaseName -in $selected})
}
$results=@()
$failed=$false
foreach($testFile in $testFiles){
    $name=$testFile.BaseName
    $binary=Join-Path $resultDir "$name.vvp"
    $logPath=Join-Path $resultDir "$name.log"
    $clock=[System.Diagnostics.Stopwatch]::StartNew()
    $compileOutput=@(& $compiler -g2012 -s $name -o $binary @sourceFiles $testFile.FullName 2>&1)
    $compileExit=$LASTEXITCODE
    $runOutput=@();$runExit=$null
    if($compileExit -eq 0){
        # -N turns an unexpected $stop into failure instead of an interactive hang.
        $runOutput=@(& $runtime -N $binary 2>&1)
        $runExit=$LASTEXITCODE
    }
    $clock.Stop()
    @($compileOutput)+@($runOutput) | Set-Content -LiteralPath $logPath -Encoding utf8
    $outputText=$runOutput -join "`n"
    $pass=($compileExit -eq 0 -and $runExit -eq 0 -and ($outputText -match '(?i)PASS') -and
        ($outputText -notmatch '(?im)^\s*(FATAL|ERROR|FAIL(?:ED)?)\b'))
    $results+= [pscustomobject]@{test=$name;passed=$pass;compile_exit=$compileExit;run_exit=$runExit;seconds=[math]::Round($clock.Elapsed.TotalSeconds,3)}
    if($pass){Write-Output "PASS $name"}
    else{$failed=$true;Write-Output "FAIL $name";Get-Content -LiteralPath $logPath -Tail 12}
}
$report=[pscustomobject]@{date=(Get-Date -Format 'yyyy-MM-dd');test_count=$results.Count;passed_count=@($results | Where-Object passed).Count;results=$results}
$report | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $resultDir 'summary.json') -Encoding utf8
Write-Output "$($report.passed_count)/$($report.test_count) tests passed."
if($failed){exit 1}
