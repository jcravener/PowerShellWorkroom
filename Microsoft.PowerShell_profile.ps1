function stockChart
{ 
    param (
        [Parameter(ValueFromPipeline = $true)]
        [string]$Ticker,
        [string]$JsonFile
    )

    begin {
        $Portfolio = $null

        if ($JsonFile) {
            
            if (-not (Test-Path $JsonFile)) {
                throw "JSON file not found: $JsonFile"
            }

            $Portfolio = Get-Content $JsonFile -Raw | ConvertFrom-Json
        }

        $baseProps = @(
            'UtcDateTime',
            'symbol',
            'longName',
            'fullExchangeName',
            'timezone',
            'regularMarketDayHigh',
            'regularMarketDayLow',
            'chartPreviousClose',
            'regularMarketPrice',
            @{n='Movement'; e={ 
                $m = ($_.Movement - 1) * 100
                "{0:N3}%" -f $m
            }}
        )

        $extendedProps = $baseProps + @{n='TotalValue'; e={ $p = $Portfolio."$($_.symbol)"; [double]($p * $_.regularMarketPrice) }}
    }
    
    process { 

        if($Portfolio) {
            get-stockPrice -Ticker $Ticker | Select-Object -Property $extendedProps | Select-Object -Property *, @{n='ValueMovement'; e={ $p = $Portfolio."$($_.symbol)"; $yv = [double]($p * $_.chartPreviousClose); [double]($_.TotalValue - $yv) }}
        }
        else {
            get-stockPrice -Ticker $Ticker | Select-Object -Property $baseProps
        }
    }
}

function Get-StockPrice {
    param(
        [Parameter(Mandatory, Position = 0)]
        [System.String[]]
        $Ticker)

    Invoke-RestMethod -Uri "https://query1.finance.yahoo.com/v8/finance/chart/$($Ticker)" | 
    ForEach-Object {$_.chart.result.meta | Select-Object -Property @{n='UtcDateTime'; e={ [DateTimeOffset]::FromUnixTimeSeconds($_.regularMarketTime).ToLocalTime().LocalDateTime }}, symbol, longName, fullExchangeName, timezone, regularMarketPrice, regularMarketDayHigh, regularMarketDayLow, chartPreviousClose, @{n='Movement';e={$_.regularMarketPrice/$_.chartPreviousClose}}, fiftyTwoWeekHigh, fiftyTwoWeekLow }
}

function Invoke-GitPullAllRepo {
    Push-Location;
    Get-ChildItem -Path C:\Source\work\ | ForEach-Object { Set-Location -Path $_.FullName; Write-Progress -Status "repo: $($_.FullName)" -Activity "Pulling..."; git pull; Set-Location ..; };
    Pop-Location
}

function Get-ResourceLocal {
    Get-ChildItem -Path C:\Source\work\ | Select-Object -Property LastWriteTime, name, @{n = 'Path'; e = { $_.FullName } } | Sort-Object -Property LastWriteTime
}

function Import-JhcUtilYaml {
    [CmdletBinding(DefaultParameterSetName = "Path")]
    param(
        [Parameter(Mandatory, ParameterSetName = "Path", Position = 0)]
        [System.String[]]
        $Path,
    
        [Parameter(Mandatory, ParameterSetName = "LiteralPath", ValueFromPipelineByPropertyName = $true)]
        [Alias("PSPath")]
        [System.String[]]
        $LiteralPath
    )

    begin { }

    process {
        $pathsToProcess = @()
        if ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
            $pathsToProcess += Resolve-Path -LiteralPath $LiteralPath | Foreach-Object ProviderPath
        }
        if ($PSCmdlet.ParameterSetName -eq "Path") {
            $pathsToProcess += Resolve-Path $Path | Foreach-Object ProviderPath
        }
       
        foreach ($filePath in $pathsToProcess) {
            if (Test-Path -LiteralPath $filePath -PathType Container) {
                continue
            }
       
            try {                    
                Invoke-Expression -Command "C:\scratch\YamlDotNetExe\YamlDotNet.exe $filePath" | ConvertFrom-Json -Depth 40
            }
            catch [Exception] {
                $errorMessage = [Microsoft.PowerShell.Commands.UtilityResources]::FileReadError -f $FilePath, $_
                Write-Error -Message $errorMessage -Category ReadError -ErrorId "FileReadError" -TargetObject $FilePath
                return
            }
        }        
    }

    end { }
}

function Show-JhcYamlUiList {
    [CmdletBinding(DefaultParameterSetName = "Path")]
    param(
        [Parameter(Mandatory, ParameterSetName = "Path", Position = 0)]
        [System.String[]]
        $Path,
    
        [Parameter(Mandatory, ParameterSetName = "LiteralPath", ValueFromPipelineByPropertyName = $true)]
        [Alias("PSPath")]
        [System.String[]]
        $LiteralPath
    )

    begin { }

    process {
        $pathsToProcess = @()
        if ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
            $pathsToProcess += Resolve-Path -LiteralPath $LiteralPath | Foreach-Object ProviderPath
        }
        if ($PSCmdlet.ParameterSetName -eq "Path") {
            $pathsToProcess += Resolve-Path $Path | Foreach-Object ProviderPath
        }
       
        foreach ($filePath in $pathsToProcess) {
            if (Test-Path -LiteralPath $filePath -PathType Container) {
                continue
            }
       
            try {                    
                Import-JhcUtilYaml -Path $filePath |
                ForEach-Object { $ui = $_.uriStem; $_.pipelines | Select-Object -Property *, @{n = 'uri'; expression = { $ui + $_.definitionId } } }
            }
            catch [Exception] {
                $errorMessage = [Microsoft.PowerShell.Commands.UtilityResources]::FileReadError -f $FilePath, $_
                Write-Error -Message $errorMessage -Category ReadError -ErrorId "FileReadError" -TargetObject $FilePath
                return
            }
        }            
    }

    end{}
}