param([switch]$FixturesOnly,[switch]$DemoOnly)
$ErrorActionPreference='Stop'
$run=$PSScriptRoot
$cases=Join-Path $run 'Cases'
if((Split-Path $run -Leaf) -notmatch '^run-[0-9a-f]{10}$' -or (Test-Path $cases)){throw 'Fresh build required'}
$git="$env:ProgramFiles\Git\cmd\git.exe"
$savedGit=@(Get-ChildItem Env: |Where-Object Name -like 'GIT_*')
$encoding=[Console]::OutputEncoding
try{
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
foreach($item in $savedGit){[Environment]::SetEnvironmentVariable($item.Name,$null,'Process')}
$env:GIT_CONFIG_NOSYSTEM='1'
$env:GIT_CONFIG_GLOBAL='NUL'
$env:GIT_ALLOW_PROTOCOL=''
function Invoke-FixtureGit($at){
 & $git -C "$cases\$at" -c user.email=lab@example.invalid -c user.name=Lab -c core.hooksPath=NUL @args |Out-Null
 if($LASTEXITCODE){throw "Fixture Git failed in $at"}
}
function New-Fixture($leaf){
 $path="$cases\$leaf"
 [void][IO.Directory]::CreateDirectory($path)
 Invoke-FixtureGit $leaf init -q -b main
 [IO.File]::WriteAllText("$path\file.txt",'initial')
 Invoke-FixtureGit $leaf add file.txt
 Invoke-FixtureGit $leaf commit -qm base
 # Synthetic tracking ref. No transport, credentials or remote writes.
 Invoke-FixtureGit $leaf update-ref refs/remotes/origin/main HEAD
}
if($DemoOnly){
 New-Fixture 'Example'
 Invoke-FixtureGit Example worktree add -q -b second "$cases\Example-linked"
 Invoke-FixtureGit Example commit --allow-empty -qm unpublished
 [IO.File]::WriteAllText("$cases\Example\file.txt",'changed')
 [IO.File]::WriteAllText("$cases\Example\notes.txt",'new local file')
 New-Fixture 'Clean'
 [void][IO.Directory]::CreateDirectory("$cases\Target")
 return
}
foreach($dir in 'Dirty','Fresh','Shared','Private','Clean','Parent\вложенный проект','Staged','Ahead','Filtered','OtherRemote','Sub','Behind'){New-Fixture $dir}
foreach($dir in 'Plain','Target','Broken\.git','Sub\child'){[void][IO.Directory]::CreateDirectory("$cases\$dir")}
[IO.File]::WriteAllText("$cases\Dirty\file.txt",'different content')
[IO.File]::WriteAllText("$cases\Fresh\новый файл.txt",'new')
[IO.File]::WriteAllText("$cases\Sub\child\new.txt",'new')
[IO.File]::WriteAllText("$cases\Parent\вложенный проект\new.txt",'new')
Invoke-FixtureGit Staged rm -q file.txt
Invoke-FixtureGit Shared worktree add -q -b companion "$cases\Linked"
Invoke-FixtureGit Private switch -qc private-branch
Invoke-FixtureGit Private commit --allow-empty -qm local
Invoke-FixtureGit Private switch -q main
Invoke-FixtureGit Ahead config branch.main.remote origin
Invoke-FixtureGit Ahead config branch.main.merge refs/heads/main
Invoke-FixtureGit Ahead commit --allow-empty -qm ahead
Invoke-FixtureGit Filtered config filter.example.clean invalid
Invoke-FixtureGit OtherRemote branch unpublished-name
Invoke-FixtureGit OtherRemote commit --allow-empty -qm extra
Invoke-FixtureGit OtherRemote update-ref refs/remotes/backup/other HEAD
Invoke-FixtureGit Behind commit --allow-empty -qm upstream
Invoke-FixtureGit Behind update-ref refs/remotes/origin/main HEAD
Invoke-FixtureGit Behind switch --detach -q
Invoke-FixtureGit Behind branch -f main HEAD~
function Assert-Scan($leaf,$expected,$pattern,$lang='en'){
 $text=(& "$run\Inspect.exe" $cases "$cases\$leaf" $lang) -join ' '
 if($LASTEXITCODE -ne $expected -or ($pattern -and $text -notmatch $pattern)){throw "$leaf exit $LASTEXITCODE $text"}
 "PASS $leaf $lang"
}
[void][IO.Directory]::CreateDirectory("$cases\Unborn")
Invoke-FixtureGit Unborn init -q -b main
[IO.File]::WriteAllText("$cases\Unborn\draft.txt",'work')
[IO.File]::WriteAllText("$cases\Clean\.git\info\exclude","ignored.tmp")
[IO.File]::WriteAllText("$cases\Clean\ignored.tmp",'ignored')
Assert-Scan Unborn 1 'draft.txt'
Assert-Scan '..' 11 ''
Assert-Scan Plain 0 ''
Assert-Scan Clean 0 ''
Assert-Scan OtherRemote 0 ''
Assert-Scan Behind 0 ''
Assert-Scan Dirty 1 'Uncommitted changes: 1'
Assert-Scan Staged 1 'Uncommitted changes: 1'
Assert-Scan Fresh 1 'Untracked files: 1'
Assert-Scan Fresh 1 'Неотслеживаемые' ru
Assert-Scan Shared 1 'Linked worktrees: 1 .*Linked\)'
Assert-Scan Linked 1 'Linked worktree\.'
Assert-Scan Private 1 'private-branch'
Assert-Scan Ahead 1 'known remote branches: 1'
Assert-Scan Parent 1 'new.txt'
Assert-Scan 'Sub\child' 1 'new.txt'
Assert-Scan Broken 2 'Incomplete'
Assert-Scan Filtered 2 'external Git filter'
# Verify the shared-memory contract, not just console text.
$token=[guid]::NewGuid().ToString('B')
$map=[IO.MemoryMappedFiles.MemoryMappedFile]::CreateNew($token,4096)
try{
 & "$run\Inspect.exe" $cases "$cases\Dirty" en $token
 if($LASTEXITCODE -ne 1){throw 'Expected findings'}
 $reader=$map.CreateViewAccessor()
 try{
  if($reader.ReadInt32(3000) -ne 0x57443131 -or $reader.ReadInt32(3004) -ne 1 -or $reader.ReadInt32(3008) -ne 0){throw 'Unexpected summary'}
  'PASS warning summary'
 }finally{$reader.Dispose()}
}finally{$map.Dispose()}
if(!$FixturesOnly){& "$run\Session.ps1" -Mode Test}
}finally{
 [Console]::OutputEncoding=$encoding
 foreach($item in Get-ChildItem Env: |Where-Object Name -like 'GIT_*'){[Environment]::SetEnvironmentVariable($item.Name,$null,'Process')}
 foreach($item in $savedGit){[Environment]::SetEnvironmentVariable($item.Name,$item.Value,'Process')}
}
