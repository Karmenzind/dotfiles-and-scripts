#!/usr/bin/env pwsh
# Github: https://github.com/Karmenzind/dotfiles-and-scripts

function Test-AgentOrNonInteractiveShell {
    if ($env:CI -or $env:CODEX_AGENT -or $env:CURSOR_AGENT) {
        return $true
    }

    $isSupportedInteractiveHost = $Host.Name -in @("ConsoleHost", "Visual Studio Code Host")
    if (-not $isSupportedInteractiveHost) {
        return $true
    }

    return [Console]::IsInputRedirected -or [Console]::IsOutputRedirected
}

if (Test-AgentOrNonInteractiveShell) {
    return
}

function Update-RmuxWorkingDirectory {
    if (-not ($IsWindows -and $env:TERM_PROGRAM -eq "rmux")) {
        return
    }

    try {
        $workingDirectoryUri = [System.Uri]::new($PWD.Path).AbsoluteUri
        [Console]::Write("$([char]27)]7;$workingDirectoryUri$([char]7)")
    } catch {
        Write-Debug "RMUX working-directory update skipped: $($_.Exception.Message)"
    }
}

function Merge-RmuxRegisteredPath($CurrentPath, $PreviousPath, $RegisteredPath) {
    # Match whole entries so a similarly named directory is never replaced.
    $current = ";$CurrentPath;"
    $updated = $current.Replace(";$PreviousPath;", ";$RegisteredPath;", [StringComparison]::OrdinalIgnoreCase)
    if ($updated -cne $current) {
        return $updated.Substring(1, $updated.Length - 2)
    }

    # A project environment can also remove individual entries from the base.
    $previousEntries = $PreviousPath -split ';'
    $localEntries = @($CurrentPath -split ';' | Where-Object { $_ -and $_ -notin $previousEntries })
    return ($localEntries + $RegisteredPath) -join ';'
}

function Update-RmuxPath {
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $registeredPath = (@($machinePath, $userPath) | Where-Object { $_ }) -join ';'
    $previousPath = $env:DOTFILES_RMUX_REGISTERED_PATH
    if (!$registeredPath -or $registeredPath -ceq $previousPath) {
        return
    }

    $virtualEnvPath = Get-Variable -Name _OLD_VIRTUAL_PATH -Scope Global -ErrorAction Ignore
    if ($previousPath) {
        $env:PATH = Merge-RmuxRegisteredPath $env:PATH $previousPath $registeredPath
        if ($virtualEnvPath -and $virtualEnvPath.Value) {
            $virtualEnvPath.Value = Merge-RmuxRegisteredPath $virtualEnvPath.Value $previousPath $registeredPath
        }
    } elseif (-not ";$env:PATH;".Contains(";$registeredPath;", [StringComparison]::OrdinalIgnoreCase)) {
        # The daemon may predate this profile or the latest registry edit.
        $freshPath = "$PSHOME;$registeredPath"
        if ($virtualEnvPath -and $virtualEnvPath.Value) {
            $env:PATH = Merge-RmuxRegisteredPath $env:PATH $virtualEnvPath.Value $freshPath
            $virtualEnvPath.Value = $freshPath
        } else {
            $env:PATH = $freshPath
        }
    }
    $env:DOTFILES_RMUX_REGISTERED_PATH = $registeredPath
}

if ($IsWindows -and $env:TERM_PROGRAM -eq "rmux") {
    Update-RmuxPath
}

# The cstyle client feature for Windows cursor shapes is configured in
# home_k/.rmux.conf (RMUX 0.11.0+ matches `*:cstyle` against the empty TERM).
if ($IsWindows -and (Get-Command rmux.exe -CommandType Application -ErrorAction SilentlyContinue)) {
    $script:RmuxNeedsPowerShellPathWorkaround = $null

    function global:rmux {
        $rmuxExecutable = (Get-Command rmux.exe -CommandType Application -ErrorAction Stop).Source
        if ($null -eq $script:RmuxNeedsPowerShellPathWorkaround) {
            $rmuxVersion = (& $rmuxExecutable -V 2>$null | Select-Object -First 1)
            $script:RmuxNeedsPowerShellPathWorkaround = $rmuxVersion -match '^rmux (?:0\.10\.0|0\.11\.0)(?:\s|$)'
        }

        # RMUX 0.10.0 and 0.11.0 reject the per-user Microsoft\WindowsApps pwsh.exe
        # execution alias as a ConPTY shell. Make the real executable from the
        # current PowerShell installation discoverable only to RMUX and its
        # daemon; the versioned MSIX package path must not be persisted.
        $pwshExecutable = Join-Path $PSHOME 'pwsh.exe'
        $shouldExposePowerShellHome = $script:RmuxNeedsPowerShellPathWorkaround `
            -and (Test-Path -LiteralPath $pwshExecutable -PathType Leaf) `
            -and -not (($env:PATH -split [IO.Path]::PathSeparator) -contains $PSHOME)
        $originalPath = $env:PATH
        try {
            if ($shouldExposePowerShellHome) {
                $env:PATH = $PSHOME + [IO.Path]::PathSeparator + $originalPath
            }
            & $rmuxExecutable @args
        } finally {
            if ($shouldExposePowerShellHome) {
                $env:PATH = $originalPath
            }
        }
    }
}

$script:ProfileStartupTimer = if ($env:PROFILE_TRACE -eq "1") {
    [System.Diagnostics.Stopwatch]::StartNew()
} else {
    $null
}

$psVersion = $PSVersionTable.PSVersion.Major

if ($psVersion -lt 7) {
    Write-Warning "You are using powershell $psVersion"
}

$env:EDITOR = "nvim.exe"

# fnm env only affects the process that evaluates it. install.ps1 initializes
# its own process, so every interactive pwsh session must initialize fnm too.
if (Get-Command fnm -ErrorAction SilentlyContinue) {
    try {
        $fnmEnv = & fnm env --shell powershell
        if ($LASTEXITCODE -ne 0) {
            throw "fnm env exited with code $LASTEXITCODE."
        }
        $fnmEnv | Out-String | Invoke-Expression
    } catch {
        Write-Warning "fnm environment setup skipped: $($_.Exception.Message)"
    }
}

$script:ActiveNodeVersion = $null
$script:ActiveRubyVersion = $null
$script:ActiveGoVersion = $null

# -----------------------------------------------------------------------------
function Get-NodeVersionConfig {
    if (Test-Path -LiteralPath ".node-version") {
        return (Get-Content -LiteralPath ".node-version" -Raw).Trim()
    }

    if (Test-Path -LiteralPath ".nvmrc") {
        return (Get-Content -LiteralPath ".nvmrc" -Raw).Trim()
    }

    return $null
}

function Get-GoVersionFromFile {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Path
    )

    $fileName = Split-Path -Leaf $Path
    $content = Get-Content -LiteralPath $Path -Raw -ErrorAction SilentlyContinue
    if ([string]::IsNullOrWhiteSpace($content)) {
        return $null
    }

    $version = switch ($fileName) {
        ".gvmrc" {
            if ($content -match "(?m)^\s*gvm\s+(?:use\s+)?(?:go)?(?<version>tip|\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)?)(?:\s|$)") {
                $Matches.version
            } elseif ($content.Trim() -match "^(?:go)?(?<version>tip|\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)?)$") {
                $Matches.version
            }
        }
        ".tool-versions" {
            if ($content -match "(?m)^\s*(?:golang|go)\s+(?:go)?(?<version>tip|\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)?)(?:\s|$)") {
                $Matches.version
            }
        }
        { $_ -in @("go.mod", "go.work") } {
            if ($content -match "(?m)^\s*toolchain\s+go(?<version>\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)?)\s*$") {
                $Matches.version
            } elseif ($content -match "(?m)^\s*go\s+(?<version>\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)?)\s*$") {
                $Matches.version
            }
        }
        default {
            if ($content.Trim() -match "^(?:go)?(?<version>tip|\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)?)$") {
                $Matches.version
            }
        }
    }

    if ($version) {
        return [PSCustomObject]@{
            Version = [string] $version
            Path = $Path
        }
    }
    return $null
}

function Get-GoVersionConfig {
    $directory = Get-Item -LiteralPath $PWD.Path -ErrorAction SilentlyContinue
    while ($null -ne $directory) {
        foreach ($fileName in @(".gvmrc", ".go-version", "go.version", ".tool-versions", "go.work", "go.mod")) {
            $configPath = Join-Path $directory.FullName $fileName
            if (Test-Path -LiteralPath $configPath -PathType Leaf) {
                $config = Get-GoVersionFromFile -Path $configPath
                if ($null -ne $config) {
                    return $config
                }
            }
        }
        $directory = $directory.Parent
    }
    return $null
}

function Use-GvmGoVersion {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Version,
        [Parameter(Mandatory = $true)]
        [string] $SourcePath
    )

    if ($script:ActiveGoVersion -eq $Version) {
        return
    }
    if (-not (Get-Command gvm -ErrorAction SilentlyContinue)) {
        Write-Warning "Go version $Version requested by $SourcePath, but gvm is not installed."
        return
    }

    $gvmCommands = @(& gvm --format=powershell --no-install $Version 2>&1)
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Unable to activate Go $Version requested by $SourcePath. Install it with 'gvm install $Version'. $($gvmCommands -join ' ')"
        return
    }

    try {
        $oldGvmBin = if ($env:GOROOT -and $env:GOROOT -match "(?i)[\\/]\.gvm[\\/]versions[\\/]") {
            Join-Path $env:GOROOT "bin"
        } else {
            $null
        }
        if ($oldGvmBin) {
            $env:PATH = (($env:PATH -split [System.IO.Path]::PathSeparator) |
                Where-Object { $_ -and $_ -ne $oldGvmBin }) -join [System.IO.Path]::PathSeparator
        }

        ($gvmCommands -join "`n") | Invoke-Expression
        $script:ActiveGoVersion = $Version
        Write-Host "🐹 Activated Go $Version ($SourcePath)" -ForegroundColor Cyan
    } catch {
        Write-Warning "Unable to apply the gvm environment for Go $Version`: $($_.Exception.Message)"
    }
}

function Invoke-ActiveEnvs {
    # 1. Python (.venv) - 检查目录是否存在
    $venvActivate = ".venv\Scripts\Activate.ps1"
    if (Test-Path -LiteralPath $venvActivate) {
        $venvPath = Join-Path $PWD ".venv"
        if ($env:VIRTUAL_ENV -ne $venvPath) {
            Write-Host "🐍 Activating Python .venv ..." -ForegroundColor Cyan
            & ".\$venvActivate"
        }
    }

    # # 2. SDKMAN (针对 Windows 的提示)
    # if (Test-Path ".sdkmanrc") {
    #     Write-Host "☕ .sdkmanrc detected but sdkman is not supported." -ForegroundColor Yellow
    # }

    # 3. fnm (Node.js)
    $nodeVersion = Get-NodeVersionConfig
    if ($null -ne $nodeVersion) {
        if (Get-Command "fnm" -ErrorAction SilentlyContinue) {
            if ($nodeVersion) {
                if ($script:ActiveNodeVersion -ne $nodeVersion) {
                    Write-Host "🟢 Node version detected ($nodeVersion)..." -ForegroundColor Green
                    fnm use $nodeVersion
                    if ($LASTEXITCODE -eq 0) {
                        $script:ActiveNodeVersion = $nodeVersion
                    }
                }
            } else {
                Write-Warning "Node version file is empty. Skipping fnm use."
            }
        } else {
            Write-Warning "fnm is not installed. Run install.ps1 to set up Node.js."
        }
    }

    # 4. Ruby (rbenv)
    if (Test-Path -LiteralPath ".ruby-version") {
        $rubyVersion = (Get-Content -LiteralPath ".ruby-version" -Raw).Trim()
        if ($rubyVersion -and $script:ActiveRubyVersion -ne $rubyVersion) {
            Write-Host "💎 .ruby-version detected ($rubyVersion) ..." -ForegroundColor Magenta
            if (Get-Command "rbenv" -ErrorAction SilentlyContinue) {
                rbenv shell $rubyVersion
                if ($LASTEXITCODE -eq 0) {
                    $script:ActiveRubyVersion = $rubyVersion
                }
            }
        }
    }

    # 5. Go (gvm): explicit version files win over go.work/go.mod.
    $goConfig = Get-GoVersionConfig
    if ($null -ne $goConfig) {
        Use-GvmGoVersion -Version $goConfig.Version -SourcePath $goConfig.Path
    }
}

function Set-Location-With-Env {
    [CmdletBinding(DefaultParameterSetName = "Path")]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments = $true, ParameterSetName = "Path")]
        [string[]] $PathArgs,
        [Parameter(Mandatory = $true, ParameterSetName = "LiteralPath")]
        [string] $LiteralPath
    )

    # 将参数数组合并为一个字符串（处理空格路径）
    $ActualPath = if ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
        $LiteralPath
    } elseif ($PathArgs) {
        $PathArgs -join " "
    } else {
        $Home
    }

    # 执行跳转
    # 使用 Try/Catch 捕获路径不存在的情况，防止死循环或报错
    try {
        if ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
            Microsoft.PowerShell.Management\Set-Location -LiteralPath $ActualPath
        } else {
            Microsoft.PowerShell.Management\Set-Location -Path $ActualPath
        }
    } catch {
        Write-Error $_
        return
    }

    # 触发环境检测
    Invoke-ActiveEnvs
}

# 重新绑定别名
if (Get-Alias -Name cd -ErrorAction SilentlyContinue) {
    Remove-Item Alias:cd -Force
}
Set-Alias cd Set-Location-With-Env -Option AllScope

# 启动执行一次
Invoke-ActiveEnvs
# -----------------------------------------------------------------------------

if ($IsWindows) {
    $env:PROJECT_PATHS = "~/Workspace;~/Localworks"
} else {
    $env:PROJECT_PATHS = "$HOME\Workspace"
}
# $DebugPreference = "Continue"

function Check-PJRootNotSet {
    ($env:PROJECT_PATHS -eq "") -or ($null -eq $env:PROJECT_PATHS)
}

$script:ProjectCacheKey = $null
$script:ProjectCache = $null

function Clear-ProjectCache {
    $script:ProjectCacheKey = $null
    $script:ProjectCache = $null
}

function Get-ProjectEntries {
    if (Check-PJRootNotSet) {
        Write-Warning "env:PROJECT_PATHS is not set"
        return @()
    }

    $cacheKey = $env:PROJECT_PATHS
    if ($script:ProjectCache -and $script:ProjectCacheKey -eq $cacheKey) {
        return $script:ProjectCache
    }

    $counter = @{}
    $roots = $env:PROJECT_PATHS -split ';'
    $projects = ForEach ($parent in $roots) {
        if (Test-Path -LiteralPath $parent) {
            foreach ($item in Get-ChildItem -LiteralPath $parent -Directory) {
                $leaf = Split-Path $item -Leaf
                $counter[$leaf] += 1
                [PsCustomObject]@{
                    Leaf = $leaf
                    Parent = $parent
                    Path = $item.FullName
                }
            }
        }
    }

    $projects = @($projects | Sort-Object { $_.Leaf }, { $_.Parent })
    $assigned = @{}
    $entries = foreach ($project in $projects) {
        $displayName = if ($counter[$project.Leaf] -eq 1) {
            $project.Leaf
        } else {
            $assigned[$project.Leaf] += 1
            "$($project.Leaf) -- $($assigned[$project.Leaf]) $($project.Parent)"
        }

        [PsCustomObject]@{
            Name = $displayName
            Leaf = $project.Leaf
            Parent = $project.Parent
            Path = $project.Path
        }
    }

    $script:ProjectCacheKey = $cacheKey
    $script:ProjectCache = @($entries)
    return $script:ProjectCache
}

Class ProjectNames : System.Management.Automation.IValidateSetValuesGenerator {
    [string[]] GetValidValues() {
        $entries = @(Get-ProjectEntries)
        if ($entries.Length -eq 0) {
            Write-Warning "No projects under $env:PROJECT_PATHS"
            return @()
        }

        return [string[]] @($entries.Name)
    }
}

function Project-Jump {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [ValidateSet([ProjectNames])]
        [string] $Project
    )
    if (Check-PJRootNotSet) {
        Write-Warning "env:PROJECT_PATHS is not set"
        return
    }

    $entry = @(Get-ProjectEntries) | Where-Object { $_.Name -eq $Project } | Select-Object -First 1
    if (-not $entry) {
        Write-Warning "Not found: $Project"
        return
    }

    if (Test-Path -LiteralPath $entry.Path) {
        Set-Location-With-Env -LiteralPath $entry.Path
    } else {
        Write-Warning "Invalid path: $($entry.Path)"
    }
}

function Project-JumpOpen() {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [ValidateSet([ProjectNames])]
        [string] $Project,
        [string] $Editor = $env:EDITOR
    )
    Project-Jump $Project
    & $Editor
}

Set-Alias pj Project-Jump
Set-Alias pjo Project-JumpOpen


function __loadModule {
    param ([string] $Name)
    try {
        Import-Module -Name $Name -ErrorAction Stop
        return $true
    } catch {
        Write-Verbose "$Name setup skipped: $($_.Exception.Message)"
        return $false
    }
}

Set-Alias ll ls
Set-Alias grep findstr
Set-Alias which where.exe
if ($IsLinux) {
    Set-Alias ls dir
}

if (Get-Command rg -ErrorAction SilentlyContinue) {
    $env:RIPGREP_CONFIG_PATH = "$HOME\.config\ripgreprc"
}

function __setupOhmyposh {
    if (-Not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
        Write-Verbose "Oh-My-Posh not installed."
        return
    }
    $themeRoots = if ($env:POSH_THEMES_PATH) {
        @($env:POSH_THEMES_PATH)
    } elseif ($IsWindows) {
        @("$HOME\AppData\Local\Programs\oh-my-posh\themes")
    } elseif ($IsLinux) {
        @("/usr/share/oh-my-posh/themes", "$HOME/.cache/oh-my-posh/themes")
    } else {
        @(
            "/opt/homebrew/opt/oh-my-posh/themes",
            "/usr/local/opt/oh-my-posh/themes",
            "$HOME/.cache/oh-my-posh/themes"
        )
    }
    $themeRoot = $themeRoots | Where-Object { Test-Path -LiteralPath $_ -PathType Container } | Select-Object -First 1
    if ($themeRoot) {
        $env:POSH_THEMES_PATH = $themeRoot
    }

    $themePath = if ($env:POSH_THEME -and [System.IO.Path]::IsPathRooted($env:POSH_THEME)) {
        $env:POSH_THEME
    } elseif ($env:POSH_THEME -and $themeRoot) {
        Join-Path $themeRoot $env:POSH_THEME
    } elseif ($themeRoot) {
        Get-ChildItem -LiteralPath $themeRoot -Filter "*.omp.json" -File -ErrorAction SilentlyContinue |
            Get-Random -ErrorAction SilentlyContinue |
            Select-Object -ExpandProperty FullName
    } else {
        $null
    }

    if ($themeRoot -and (-not $themePath -or -not (Test-Path -LiteralPath $themePath))) {
        $themePath = Get-ChildItem -LiteralPath $themeRoot -Filter "*.omp.json" -File -ErrorAction SilentlyContinue |
            Sort-Object Name |
            Select-Object -First 1 -ExpandProperty FullName
    }

    if ($null -eq $themePath) {
        Write-Verbose "Failed to get posh theme."
        try {
            oh-my-posh init pwsh | Invoke-Expression
        } catch {
            Write-Verbose "Oh-My-Posh setup skipped: $($_.Exception.Message)"
        }
    } else {
        Write-Debug ">> Posh theme: $(Split-Path $themePath -Leaf)"
        try {
            oh-my-posh init pwsh --config "$themePath" | Invoke-Expression
        } catch {
            Write-Verbose "Oh-My-Posh setup skipped: $($_.Exception.Message)"
        }
    }
    Write-Debug ">> Loaded ohmyposh"
}

function __editHistory {
    nvim.exe (Get-PSReadLineOption).HistorySavePath
}


function __setupFzf {
    if (Get-Command 'fzf' -ErrorAction SilentlyContinue) {
        $psVersion = $PSVersionTable.PSVersion.Major
        if ($psVersion -ge 7) {
            if (Get-Command Set-PsFzfOption -ErrorAction SilentlyContinue) {
                Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
                # Set-PSReadLineKeyHandler -Key Tab -ScriptBlock { Invoke-FzfTabCompletion }
            } else {
                Write-Verbose "PsFZF is not available. Run install.ps1 to set up PowerShell modules."
            }
        } else {
            Write-Host "(PsFZF is Ignored.)"
        }
        if (Get-Command fd -ErrorAction SilentlyContinue) {
            $env:FZF_DEFAULT_COMMAND = 'fd --type f --strip-cwd-prefix --hidden --follow --exclude .git'
        }

        $bat = ($IsWindows)? 'bat.exe': 'bat'
        $env:FZF_DEFAULT_OPTS="--preview '$bat -r:10 {}' --inline-info --height 50% --reverse --border --preview-window=right:40%:hidden --bind 'ctrl-/:toggle-preview'"
        # $env:FZF_CTRL_T_OPTS="--preview '(highlight -O ansi -l {} 2> /dev/null || cat {} || tree -C {}) 2> /dev/null | head -200'"
        # $env:FZF_CTRL_R_OPTS = "--preview 'bat.exe -r:10 {}' --preview-window down:3:hidden:wrap --bind '?:toggle-preview'"
        $env:FZF_CTRL_R_OPTS = "--preview 'echo {}' --preview-window down:3:hidden:wrap --bind 'ctrl-/:toggle-preview'"
        $env:FZF_COMPLETION_OPTS = '--border --info=inline'
        Write-Debug ">> Configured PsFZF"
    }
}

function y {
    if (-not (Get-Command yazi -ErrorAction SilentlyContinue)) {
        Write-Warning "yazi is not installed."
        return
    }

    $tmp = New-TemporaryFile
    try {
        yazi $args --cwd-file="$($tmp.FullName)"
        $cwd = Get-Content -Path $tmp.FullName -Encoding UTF8 -ErrorAction SilentlyContinue
        if (-not [String]::IsNullOrEmpty($cwd) -and $cwd -ne $PWD.Path) {
            Set-Location-With-Env -LiteralPath (Resolve-Path -LiteralPath $cwd).Path
        }
    } finally {
        Remove-Item -LiteralPath $tmp.FullName -ErrorAction SilentlyContinue
    }
}

function __setupProxy {
    $env:HTTP_PROXY="http://0.0.0.0:12345"
    Write-Host "Set proxy: $env:HTTP_PROXY"

    # [system.net.webrequest]::DefaultWebProxy = new-object system.net.webproxy('http://0.0.0.0:12345')
    # # If you need to import proxy settings from Internet Explorer, you can replace the previous line with the: "netsh winhttp import proxy source=ie"
    # [system.net.webrequest]::DefaultWebProxy.credentials = [System.Net.CredentialCache]::DefaultNetworkCredentials
    # # You can request user credentials:
    # # System.Net.WebRequest]::DefaultWebProxy.Credentials = Get-Credential
    # # Also, you can get the user password from a saved XML file (see the article “Using saved credentials in PowerShell scripts”):
    # # System.Net.WebRequest]::DefaultWebProxy= Import-Clixml -Path C:\PS\user_creds.xml
    # [system.net.webrequest]::DefaultWebProxy.BypassProxyOnLocal = $true

    # Invoke-Expression (&starship init powershell)
    # pwsh -ExecutionPolicy Bypass -NoLogo -NoProfile -NoExit -Command "Invoke-Expression 'Import-Module ''%ConEmuDir%\..\profile.ps1''; Import-Module ''C:\Users\<you>\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1'''"
}


# Invoke-Expression (&starship init powershell)
# -----------------------------------------------------------------------------
function __setupPSReadLine {
    if (-not (__loadModule PSReadLine)) {
        return
    }

    try {
        Set-PSReadLineOption -PredictionSource History
        Set-PSReadLineOption -PredictionViewStyle InlineView
        Set-PSReadLineOption -Colors @{ InlinePrediction = "`e[90m" }
        Set-PSReadlineOption -BellStyle None

        Set-PSReadLineOption -EditMode Vi
        # Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete -ViMode Insert

        # Keep Ctrl+[ and ESC reliable for entering Vi command mode.
        Set-PSReadLineKeyHandler -Key "Ctrl+[" -ScriptBlock { [Microsoft.PowerShell.PSConsoleReadLine]::ViCommandMode() } -ViMode Insert
        Set-PSReadLineKeyHandler -Key "`e"      -ScriptBlock { [Microsoft.PowerShell.PSConsoleReadLine]::ViCommandMode() } -ViMode Insert

        if ($IsWindows -and $env:TERM_PROGRAM -eq "rmux") {
            # RMUX keeps the shell cursor as a block; Neovim owns its
            # insert-mode bar while it is active.
            Set-PSReadLineOption -ViModeIndicator Script -ViModeChangeHandler {
                param($Mode)
                switch ($Mode) {
                    'Command' {
                        $Host.UI.RawUI.CursorSize = 100
                        Write-Host -NoNewline "`e[2 q"
                    }
                    'Insert' {
                        $Host.UI.RawUI.CursorSize = 100
                        Write-Host -NoNewline "`e[2 q"
                    }
                }
            }
        } else {
            # Preserve the pre-existing cursor behavior in every non-RMUX host.
            Set-PSReadLineOption -ViModeIndicator Script -ViModeChangeHandler {
                param($Mode)
                switch ($Mode) {
                    'Command' {
                        $Host.UI.RawUI.CursorSize = 100
                        Write-Host -NoNewline "`e[2 q"
                    }
                    'Insert' {
                        $Host.UI.RawUI.CursorSize = 25
                        Write-Host -NoNewline "`e[6 q"
                    }
                }
            }
        }

        # Keep common Emacs keys available while in Vi insert mode.
        Set-PSReadLineKeyHandler -Key "Ctrl+a" -Function BeginningOfLine -ViMode Insert
        Set-PSReadLineKeyHandler -Key "Ctrl+e" -Function AcceptSuggestion -ViMode Insert
        Set-PSReadLineKeyHandler -Key "Ctrl+b" -Function BackwardChar -ViMode Insert
        Set-PSReadLineKeyHandler -Key "Ctrl+f" -Function ForwardChar -ViMode Insert
        Set-PSReadLineKeyHandler -Key "Ctrl+k" -Function ForwardDeleteLine -ViMode Insert
        Set-PSReadLineKeyHandler -Key "Ctrl+u" -Function BackwardDeleteLine -ViMode Insert
        Set-PSReadLineKeyHandler -Key "Ctrl+w" -Function BackwardKillWord -ViMode Insert

        Set-PSReadLineKeyHandler -Key Escape -ScriptBlock {
            [Microsoft.PowerShell.PSConsoleReadLine]::ViCommandMode()
        } -ViMode Insert
    } catch {
        Write-Debug "PSReadLine setup skipped: $($_.Exception.Message)"
    }
}

# -----------------------------------------------------------------------------

$script:PowerShellLocalProfile = Join-Path $HOME ".pwsh-profile.local.ps1"
$script:ActiveCompletionMode = $null
$script:ConfiguredCompletionMode = $null

function Switch-Completion {
    [CmdletBinding()]
    param (
        [Parameter(Position = 0)]
        [ValidateSet("native", "psc", "carapace")]
        [string] $Mode
    )

    if (-not $IsWindows) {
        throw "Switch-Completion persistence is currently supported only on Windows."
    }

    if (-not $PSBoundParameters.ContainsKey("Mode")) {
        $configuredMode = if ($script:ConfiguredCompletionMode) {
            $script:ConfiguredCompletionMode
        } elseif ($env:POWERSHELL_COMPLETION_MODE) {
            $env:POWERSHELL_COMPLETION_MODE
        } else {
            "psc"
        }
        Write-Host "Active completion mode: $($script:ActiveCompletionMode ?? 'not initialized')"
        Write-Host "Configured for new shells: $configuredMode"
        return
    }

    $markerStart = "# >>> dotfiles completion mode >>>"
    $markerEnd = "# <<< dotfiles completion mode <<<"
    $block = @(
        $markerStart
        "`$env:POWERSHELL_COMPLETION_MODE = `"$Mode`""
        $markerEnd
    ) -join [Environment]::NewLine

    $content = if (Test-Path -LiteralPath $script:PowerShellLocalProfile) {
        Get-Content -LiteralPath $script:PowerShellLocalProfile -Raw
    } else {
        ""
    }
    $pattern = "(?ms)^$([regex]::Escape($markerStart))\r?\n.*?^$([regex]::Escape($markerEnd))(?:\r?\n)?"

    if ($content -match $pattern) {
        $content = [regex]::Replace($content, $pattern, "$block$([Environment]::NewLine)", 1)
    } else {
        if ($content.Length -gt 0 -and -not $content.EndsWith("`n")) {
            $content += [Environment]::NewLine
        }
        $content += "$block$([Environment]::NewLine)"
    }

    Set-Content -LiteralPath $script:PowerShellLocalProfile -Value $content -NoNewline -Encoding utf8NoBOM
    $script:ConfiguredCompletionMode = $Mode
    Write-Host "Completion mode set to '$Mode'. It will take effect in new PowerShell sessions."
}

function __enableNativeCompletion {
    Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete -ViMode Insert
}

function __getCarapaceInitScript {
    $carapaceCommand = Get-Command carapace -CommandType Application -ErrorAction Stop
    $carapaceInit = & $carapaceCommand.Source _carapace
    if ($LASTEXITCODE -ne 0) {
        throw "carapace initialization exited with code $LASTEXITCODE."
    }
    $carapaceInit = $carapaceInit | Out-String

    # Carapace's file completion ignores Windows-style paths (`D:\x`, `.\x`,
    # `dir\x`, `~\x`) and returns no candidates; the generated completer then
    # returns "" to block PowerShell's own file completion, so Tab does nothing.
    # Fall back to PowerShell filename completion when carapace has no answer.
    # See docs/windows-powershell-completion.md.
    $blockDefault = 'return "" # prevent default file completion'
    if ($carapaceInit.Contains($blockDefault)) {
        $carapaceInit = $carapaceInit.Replace(
            $blockDefault,
            'return [CompletionCompleters]::CompleteFilename($wordToComplete)'
        )
    } else {
        Write-Warning "carapace integration changed; Windows path fallback not applied."
    }
    return $carapaceInit
}

function __getConfiguredCompletionMode {
    $mode = if ($env:POWERSHELL_COMPLETION_MODE -in @("native", "psc", "carapace")) {
        $env:POWERSHELL_COMPLETION_MODE
    } else {
        if ($env:POWERSHELL_COMPLETION_MODE) {
            Write-Warning "Unknown completion mode '$env:POWERSHELL_COMPLETION_MODE'; using psc."
        }
        "psc"
    }
    $script:ConfiguredCompletionMode = $mode
    return $mode
}

# -----------------------------------------------------------------------------

__setupPSReadLine
__setupOhmyposh

# Unlike tmux on Unix, RMUX cannot continuously inspect a Windows ConPTY
# process's cwd. Publish it through OSC 7 whenever the prompt is redrawn so
# #{pane_current_path} remains accurate for new-window/split-window -c.
if ($IsWindows -and $env:TERM_PROGRAM -eq "rmux") {
    $script:RmuxBasePrompt = $function:prompt
    function global:prompt {
        Update-RmuxPath
        Update-RmuxWorkingDirectory
        & $script:RmuxBasePrompt
    }
}

if ($IsWindows) {
    if (Test-Path -LiteralPath $script:PowerShellLocalProfile) {
        try {
            . $script:PowerShellLocalProfile
        } catch {
            Write-Warning "Local profile setup skipped: $($_.Exception.Message)"
        }
    }

    $coreutilsProfile = Join-Path $env:LOCALAPPDATA "dotfiles-and-scripts\powershell\coreutils-profile.ps1"
    if (Test-Path -LiteralPath $coreutilsProfile) {
        try {
            . $coreutilsProfile
        } catch {
            Write-Warning "Coreutils profile setup skipped: $($_.Exception.Message)"
        }
    }
}

$completionMode = __getConfiguredCompletionMode
try {
    switch ($completionMode) {
        "native" { __enableNativeCompletion }
        "psc" {
            # PSCompletions' core.ps1 creates its runtime object in the caller's
            # scope, so import it here at profile scope rather than in a helper.
            Import-Module PSCompletions -Global -ErrorAction Stop
            $PSCompletions.handle_completion()
        }
        "carapace" {
            # Evaluate the generated integration at profile scope so its
            # helper functions and completer registrations survive startup.
            __getCarapaceInitScript | Invoke-Expression
            Set-PSReadLineOption -Colors @{ Selection = "`e[7m" }
            Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete -ViMode Insert
        }
    }
    $script:ActiveCompletionMode = $completionMode
} catch {
    Write-Warning "$completionMode completion setup failed: $($_.Exception.Message)"
    try {
        __enableNativeCompletion
        $script:ActiveCompletionMode = "native"
        Write-Warning "Fell back to native PSReadLine completion."
    } catch {
        Write-Warning "Native completion fallback failed: $($_.Exception.Message)"
    }
}

Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -MaxTriggerCount 1 -Action {
    $deferredTimer = if ($env:PROFILE_TRACE -eq "1") {
        [System.Diagnostics.Stopwatch]::StartNew()
    } else {
        $null
    }

    foreach ($moduleName in @("Terminal-Icons", "PsFZF")) {
        try {
            Import-Module -Name $moduleName -Global -ErrorAction Stop
        } catch {
            Write-Verbose "$moduleName deferred setup skipped: $($_.Exception.Message)"
        }
    }

    try {
        __setupFzf
    } catch {
        Write-Warning "PsFZF configuration skipped: $($_.Exception.Message)"
    }

    # kd (command-line dictionary) prints its own completion script for flags
    # and query words. Loaded here, after the first prompt, so that starting
    # kd once does not add to the synchronous startup; skipped without kd.
    $kdCommand = Get-Command kd -CommandType Application -ErrorAction SilentlyContinue
    if ($kdCommand) {
        try {
            $kdCompletion = & $kdCommand.Source --completion pwsh 2>$null | Out-String
            if ($LASTEXITCODE -eq 0 -and $kdCompletion.Trim()) {
                Invoke-Expression $kdCompletion
            }
        } catch {
            Write-Verbose "kd completion setup skipped: $($_.Exception.Message)"
        }
    }

    if ($null -ne $deferredTimer) {
        $deferredTimer.Stop()
        Write-Host "[profile] deferred modules: $($deferredTimer.ElapsedMilliseconds) ms"
    }
} | Out-Null

Remove-Variable -Name "psVersion", "fnmEnv", "coreutilsProfile", "completionMode" -ErrorAction SilentlyContinue

if ($null -ne $script:ProfileStartupTimer) {
    $script:ProfileStartupTimer.Stop()
    Write-Host "[profile] synchronous startup: $($script:ProfileStartupTimer.ElapsedMilliseconds) ms"
}
