// Out-of-process, read-only inspection for trusted local working trees.
using System;
using System.IO;
using System.IO.MemoryMappedFiles;
using System.Text;
using System.Diagnostics;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using System.Linq;

class Inspect {
    static bool ru;
    static string T(string r,string e){return ru?r:e;}
    static readonly Stopwatch clock=Stopwatch.StartNew();
    static readonly List<string> findings=new List<string>();
    static int scanned, nodes;
    // Counts describe findings across the scan, including entries omitted from the excerpt.
    static int dirtyCount, freshCount, branchCount, linkedCount, metadataCount;
    static bool partial;
    static string ceiling;
    static readonly string git=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),"Git","cmd","git.exe");
    static void CheckTime(){
        if(clock.ElapsedMilliseconds>3100)throw new TimeoutException();
    }
    static string Git(string dir,string args){
        CheckTime();
        var psi=new ProcessStartInfo(git,"--no-pager --no-optional-locks --no-lazy-fetch -c core.fsmonitor=false -c core.hooksPath=NUL -c core.untrackedCache=false -c core.quotePath=false "+args);
        psi.WorkingDirectory=dir;
        psi.UseShellExecute=false;
        psi.CreateNoWindow=true;
        psi.RedirectStandardInput=psi.RedirectStandardOutput=psi.RedirectStandardError=true;
        psi.StandardOutputEncoding=new UTF8Encoding(false);
        var env=psi.EnvironmentVariables;
        foreach(string key in env.Keys.Cast<string>().ToArray())
            if(key.StartsWith("GIT_",StringComparison.OrdinalIgnoreCase))env.Remove(key);
        env["GIT_CONFIG_NOSYSTEM"]="1";
        env["GIT_CONFIG_GLOBAL"]="NUL";
        env["GIT_CEILING_DIRECTORIES"]=ceiling;
        env["GIT_ALLOW_PROTOCOL"]="";
        env["GIT_TERMINAL_PROMPT"]="0";
        env["GIT_NO_REPLACE_OBJECTS"]="1";
        env["PATH"]=Path.GetDirectoryName(git)+";"+Environment.SystemDirectory;
        using(var p=Process.Start(psi)){
            try{
                p.StandardInput.Close();
                p.BeginErrorReadLine();
                var sb=new StringBuilder();
                char[] buf=new char[8192];
                while(true){
                    var read=p.StandardOutput.ReadAsync(buf,0,buf.Length);
                    if(!read.Wait(Math.Max(1,3200-(int)clock.ElapsedMilliseconds)))throw new TimeoutException();
                    if(read.Result==0)break;
                    if(sb.Length+read.Result>2097152)throw new IOException();
                    sb.Append(buf,0,read.Result);
                }
                if(!p.WaitForExit(Math.Max(1,3200-(int)clock.ElapsedMilliseconds)))throw new TimeoutException();
                if(p.ExitCode!=0)throw new IOException();
                return sb.ToString();
            }finally{if(!p.HasExited)p.Kill();}
        }
    }
    static string Safe(string name){
        name=Regex.Replace(name,@"[\p{C}\p{Zl}\p{Zp}]","?");
        return name.Length>70?"..."+name.Substring(name.Length-67):name;
    }
    static string Sample(List<string> list){
        return list.Count+" ("+String.Join(", ",list.Take(3).Select(Safe))+(list.Count>3?", …":"")+")";
    }
    static void Status(string dir,List<string> lines){
        // Never start a repository-defined clean/process filter from Explorer.
        string config=Git(dir,"config --includes --name-only --list -z");
        if(Regex.IsMatch(config,@"(?:^|\x00)filter\.[^\x00]+\.(clean|process)\x00",RegexOptions.IgnoreCase)){
            partial=true;
            lines.Add(T("Статус пропущен из-за внешнего фильтра Git.","Status skipped due to an external Git filter."));
            return;
        }
        var rows=Git(dir,"status --porcelain=v1 -z --no-renames --untracked-files=all --ignore-submodules=dirty -- .").Split('\0');
        var dirty=new List<string>();var fresh=new List<string>();
        foreach(var row in rows){
            if(row.Length==0)continue;
            if(row.Length<4)throw new IOException();
            (row.StartsWith("?? ")?fresh:dirty).Add(row.Substring(3));
        }
        dirtyCount+=dirty.Count; freshCount+=fresh.Count;
        if(dirty.Count>0)lines.Add(T("Незакоммиченные изменения: ","Uncommitted changes: ")+Sample(dirty));
        if(fresh.Count>0)lines.Add(T("Неотслеживаемые файлы: ","Untracked files: ")+Sample(fresh));
    }
    static void Branches(string dir,List<string> lines){
        // --no-merged excludes every tip reachable from any local remote-tracking ref.
        var refs=Git(dir,"for-each-ref --format=%(objectname) refs/remotes")
            .Split(new[]{'\n','\r'},StringSplitOptions.RemoveEmptyEntries).Distinct().ToArray();
        if(refs.Any(x=>!Regex.IsMatch(x,@"^(?:[0-9a-f]{40}|[0-9a-f]{64})$")))throw new IOException();
        if(refs.Length>300)throw new IOException();
        var exclude=String.Join("",refs.Select(x=>" --no-merged="+x));
        var missing=Git(dir,"for-each-ref --format=%(refname:strip=2)"+exclude+" refs/heads")
            .Split(new[]{'\n','\r'},StringSplitOptions.RemoveEmptyEntries).ToList();
        branchCount+=missing.Count;
        if(missing.Count>0)lines.Add(T("Ветки с коммитами вне известных удалённых веток: ","Branches with commits absent from known remote branches: ")+Sample(missing)+
            T("\n  Сведения локальные, без fetch.","\n  Local information only, no fetch."));
    }
    static void Worktrees(string dir,List<string> lines,bool bare){
        var trees=Git(dir,"worktree list --porcelain -z").Split('\0').Where(x=>x.StartsWith("worktree ")).Select(x=>x.Substring(9)).ToList();
        if(trees.Count==0)throw new IOException();
        var main=Path.GetFullPath(trees[0]).TrimEnd('\\');
        bool linked=!String.Equals(main,dir,StringComparison.OrdinalIgnoreCase);
        linkedCount+=linked?1:trees.Count-1;
        if(bare || (File.Exists(Path.Combine(dir,".git")) && trees.Count==1))metadataCount++;
        if(linked)
            lines.Add(T("Связанное рабочее дерево. Основной путь: ","Linked worktree. Main path: ")+Safe(main));
        else if(trees.Count>1)
            lines.Add(T("Здесь общая история Git. Связанные рабочие деревья: ","Shared Git history here. Linked worktrees: ")+Sample(trees.Skip(1).ToList()));
        if(bare)lines.Add(T("Хранилище Git без рабочего дерева.","Bare Git repository."));
        if(File.Exists(Path.Combine(dir,".git")) && trees.Count==1)
            lines.Add(T("Метаданные Git хранятся отдельно.","Git metadata stored separately."));
    }
    static void Analyze(string dir,bool bare,bool subtree){
        var lines=new List<string>();
        try{
            var boundary=new DirectoryInfo(dir);
            if(subtree){
                while(boundary!=null&&!Directory.Exists(Path.Combine(boundary.FullName,".git"))&&!File.Exists(Path.Combine(boundary.FullName,".git")))boundary=boundary.Parent;
            }
            ceiling=boundary.Parent.FullName;
            if(++scanned>12)throw new IOException();
            if(!subtree)try{Worktrees(dir,lines,bare);}catch{partial=true;}
            if(!bare)try{Status(dir,lines);}catch{partial=true;}
            if(!subtree)try{Branches(dir,lines);}catch{partial=true;}
        }finally{
            if(lines.Count>0)findings.Add(Safe(Path.GetFileName(dir))+"\n• "+String.Join("\n• ",lines));
        }
    }
    static bool Link(string p){return (File.GetAttributes(p)&FileAttributes.ReparsePoint)!=0;}
    static void Scan(string start,string scope){
        var todo=new Queue<string>();todo.Enqueue(start);
        bool inParent=false;
        for(var d=Directory.GetParent(start);d!=null;d=d.Parent){
            if(!d.FullName.StartsWith(scope+"\\",StringComparison.OrdinalIgnoreCase) && !d.FullName.Equals(scope,StringComparison.OrdinalIgnoreCase))break;
            if(d.Name.Equals(".git",StringComparison.OrdinalIgnoreCase))throw new IOException();
            if(Directory.Exists(Path.Combine(d.FullName,".git"))||File.Exists(Path.Combine(d.FullName,".git")))inParent=true;
        }
        while(todo.Count>0){
            CheckTime();
            string dir=todo.Dequeue();
            if(Link(dir))continue;
            if(Path.GetFileName(dir).Equals(".git",StringComparison.OrdinalIgnoreCase)){
                metadataCount++;findings.Add(T("Служебная папка Git. Можно потерять историю.","Git metadata directory. History may be lost."));continue;
            }
            string marker=Path.Combine(dir,".git");
            bool tree=Directory.Exists(marker)||File.Exists(marker);
            bool bare=!tree && File.Exists(Path.Combine(dir,"HEAD"))&&Directory.Exists(Path.Combine(dir,"objects"))&&Directory.Exists(Path.Combine(dir,"refs"));
            if(tree||bare){
                if(tree&&Link(marker)){partial=true;continue;}
                Analyze(dir,bare,false);
                if(bare)continue;
            }else if(dir==start&&inParent)Analyze(dir,false,true);
            foreach(string sub in Directory.EnumerateDirectories(dir)){
                if(++nodes>1500)throw new IOException();
                if(!Path.GetFileName(sub).Equals(".git",StringComparison.OrdinalIgnoreCase))todo.Enqueue(sub);
            }
        }
    }
    static int Main(string[] args){
        if(args.Length<3||args.Length>4)return 10;
        ru=args[2]=="ru";
        string root=Path.GetFullPath(args[0]).TrimEnd('\\');
        string dir=Path.GetFullPath(args[1]).TrimEnd('\\');
        if(!dir.Equals(root,StringComparison.OrdinalIgnoreCase)&&!dir.StartsWith(root+"\\",StringComparison.OrdinalIgnoreCase))return 11;
        try{
            for(var d=new DirectoryInfo(dir);d!=null;d=d.Parent)if(Link(d.FullName))return 0;
            Scan(dir,root);
        }catch{partial=true;}
        if(findings.Count==0&&!partial)return 0;
        string text=String.Join("\n\n",findings.Take(4));
        if(findings.Count>4)text+=T("\nЕсть другие результаты.","\nMore results omitted.");
        if(text.Length>1280)text=text.Substring(0,1277)+"...";
        if(partial)text=T("Проверка Git неполная. Часть данных недоступна.\n","Incomplete Git check. Some data unavailable.\n")+text;
        if(args.Length==4){
            using(var map=MemoryMappedFile.OpenExisting(args[3],MemoryMappedFileRights.Write))
            using(var stream=map.CreateViewStream(0,4096,MemoryMappedFileAccess.Write)){
                var data=Encoding.Unicode.GetBytes(text+"\0");
                stream.Write(data,0,data.Length);
                // Keep the original NUL-terminated message for already loaded hooks.
                stream.Position=3000;
                using(var writer=new BinaryWriter(stream,Encoding.Unicode,true)){
                    writer.Write(0x57443131);
                    foreach(int n in new[]{dirtyCount,freshCount,branchCount,linkedCount,metadataCount})writer.Write(n);
                }
            }
        }else{Console.OutputEncoding=new UTF8Encoding(false);Console.WriteLine(text);}
        return partial?2:1;
    }
}
