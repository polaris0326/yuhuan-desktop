using System;
using System.IO;
using System.IO.Compression;
using System.Diagnostics;
using System.Collections.Generic;
using System.Threading;
using Microsoft.Win32;

namespace Yuhuan.Update {
// 安装身份只能由当前进程的实际目录和同一用户的卸载登记共同确定。
internal class Registration {
    const string Key=@"Software\Microsoft\Windows\CurrentVersion\Uninstall\YuhuanDesktop";
    internal virtual bool Installed(string home) {
        using(var k=Registry.CurrentUser.OpenSubKey(Key)) {
            string path=k==null ? "" : k.GetValue("InstallLocation","") as string;
            bool registered=!String.IsNullOrEmpty(path) && String.Equals(Path.GetFullPath(path).TrimEnd('\\'),home.TrimEnd('\\'),StringComparison.OrdinalIgnoreCase);
            bool uninstaller=File.Exists(Path.Combine(home,Patch.Uninstall));
            if(registered!=uninstaller)throw new Notice("安装目录与登记不一致，请手动修复");
            return registered;
        }
    }
    internal virtual void Store(string home,string version) {
        if(!Installed(home))throw new Notice("安装登记已改变");
        using(var k=Registry.CurrentUser.OpenSubKey(Key,true)) {
            if(k==null)throw new Notice("安装登记不可写");
            k.SetValue("DisplayVersion",version,RegistryValueKind.String);
            long bytes=0;
            foreach(string f in Patch.Files(true))bytes+=new FileInfo(Path.Combine(home,f)).Length;
            k.SetValue("EstimatedSize",(int)((bytes+1023)/1024),RegistryValueKind.DWord);
        }
    }
}
internal class Patch {
    public const string Pet="桌面玉环.exe", Worker="YuhuanUpdate.exe", Uninstall="卸载玉环.exe";
    internal static string[] Files(bool installed) {
        var list=new List<string>{"YuhuanPulse.dll","GODOT-LICENSES.txt","使用指南.txt",Worker};
        if(installed)list.Add(Uninstall);
        list.Add(Pet); // 最后提交主程序，避免新程序搭配旧组件。
        return list.ToArray();
    }
    internal readonly string home,transaction,stage,backup;
    readonly string[] files;
    readonly bool installed;
    readonly Registration registration;
    internal bool preserve;
    bool reserved;
    internal Patch(string root,string id,Registration reg,bool setup) {
        home=root; installed=setup;registration=reg;
        transaction=Path.Combine(home,".yuhuan-"+id);
        stage=Path.Combine(transaction,"pending");
        backup=Path.Combine(transaction,"previous");
        files=Files(installed);
    }
    internal static void Plain(string path) {
        if((File.GetAttributes(path)&FileAttributes.ReparsePoint)!=0)throw new Notice("不能通过链接覆盖程序文件");
    }
    internal void Reserve(long total) {
        Plain(home);
        if(Directory.Exists(transaction) || transaction.Length>205)throw new Notice("目录过长或存在未完成的更新");
        var disk=new DriveInfo(Path.GetPathRoot(home));
        if(disk.AvailableFreeSpace<total+600L*1024*1024)throw new Notice("磁盘剩余空间不足");
        Directory.CreateDirectory(stage);reserved=true;
        Directory.CreateDirectory(backup);
        Plain(transaction);Plain(stage);Plain(backup);
        foreach(string f in files) {
            var path=Path.Combine(home,f);
            if(File.Exists(path))Plain(path);
        }
    }
    internal void Unpack(string zip,string version) {
        string first="桌面玉环-"+version+"-便携版/";
        var pending=new HashSet<string>(Files(false),StringComparer.Ordinal);
        using(var archive=ZipFile.OpenRead(zip)) {
            if(archive.Entries.Count>pending.Count+1)throw new Notice("便携包的文件数量不符");
            long total=0;
            foreach(var e in archive.Entries) {
                string name=e.FullName.Replace('\\','/');
                if(name==first && e.Length==0)continue;
                if(!name.StartsWith(first,StringComparison.Ordinal) || !pending.Remove(name.Substring(first.Length)))
                    throw new Notice("便携包包含非预期文件");
                total+=e.Length;
                if(total>600L*1024*1024)throw new Notice("解压数据超出限制");
                using(var stream=e.Open())Releases.Copy(stream,Path.Combine(stage,name.Substring(first.Length)),e.Length,delegate{});
            }
        }
        if(pending.Count!=0)throw new Notice("便携包缺少必要的文件");
    }
    internal static bool Run(string exe,string args,string dir,int timeout) {
        var options=new ProcessStartInfo(exe,args){WorkingDirectory=dir,UseShellExecute=false,CreateNoWindow=true,WindowStyle=ProcessWindowStyle.Hidden};
        using(var child=Process.Start(options)) {
            if(child==null || !child.WaitForExit(timeout))return false;
            return child.ExitCode==0;
        }
    }
    static void VersionMatches(string file,string v) {
        var info=FileVersionInfo.GetVersionInfo(file);
        string observed=info.FileMajorPart+"."+info.FileMinorPart+"."+info.FileBuildPart;
        if(observed!=v || info.FilePrivatePart!=0)throw new Notice("程序文件版本不匹配");
    }
    internal void Prepare(string source,Offer offer) {
        if(offer.installed!=installed)throw new Notice("软件类型已改变");
        Plain(source);
        using(var locked=new FileStream(source,FileMode.Open,FileAccess.Read,FileShare.Read)) {
            if(locked.Length!=offer.size || Releases.Hash(source)!=offer.sha)throw new Notice("校验失败，已拒绝更新");
            if(installed) {
                VersionMatches(source,offer.version);
                // NSIS 仅释放本次升级的六个文件；不出现安装向导，不读写快捷方式。
                if(!Run(source,"/S /YUHUANSTAGE /D="+stage,transaction,180000))throw new Notice("安装包未能准备新版");
            } else Unpack(source,offer.version);
        }
        Plain(stage);
        if(Directory.GetFileSystemEntries(stage).Length!=files.Length)throw new Notice("新版目录内容不符");
        foreach(string name in files) {
            var path=Path.Combine(stage,name);
            if(!File.Exists(path) || new FileInfo(path).Length==0)throw new Notice("新版文件不完整");
            Plain(path);
        }
        VersionMatches(Path.Combine(stage,Pet),offer.version);
        VersionMatches(Path.Combine(stage,Worker),offer.version);
    }
    internal static void Probe(string stage,string log) {
        if(!Run(Path.Combine(stage,Pet),"--headless --audio-driver Dummy --log-file \""+log+"\" --quit-after 150 -- --check-preview",stage,135000))
            throw new Notice("新版自检没有通过");
        string text=File.ReadAllText(log);
        if(!text.Contains("YUHUAN_PREVIEW_OK") || text.Contains("ERROR:"))throw new Notice("新版自检没有通过");
    }
    static void Move(string from,string to) {
        for(int n=0;;n++) {
            try {File.Move(from,to);return;}
            catch(IOException){if(n>=19)throw;}
            catch(UnauthorizedAccessException){if(n>=19)throw;}
            Thread.Sleep(130);
        }
    }
    internal virtual void ReplaceOne(string f) {
        Move(Path.Combine(stage,f),Path.Combine(home,f));
    }
    internal static void Launch(string home) {
        var info=new ProcessStartInfo(Path.Combine(home,Pet)){UseShellExecute=false,WorkingDirectory=home};
        using(var proc=Process.Start(info)) {
            if(proc==null || proc.WaitForExit(2200))throw new Notice("新版没有正常启动");
        }
    }
    internal void Commit(string oldVersion,string next,Action<string> launch) {
        if(registration.Installed(home)!=installed)throw new Notice("安装位置已变化");
        var published=new List<string>();
        var saved=new List<string>();
        bool touched=false;
        try {
            foreach(string f in files) {
                string path=Path.Combine(home,f);
                if(File.Exists(path)) {
                    Plain(path);
                    Move(path,Path.Combine(backup,f));saved.Add(f);
                }
                ReplaceOne(f);published.Add(f);
            }
            if(installed) {touched=true;registration.Store(home,next);}
            launch(home);
        } catch(Exception) {
            published.Reverse();saved.Reverse();
            foreach(var f in published) {
                try{Move(Path.Combine(home,f),Path.Combine(stage,f));}
                catch{preserve=true;}
            }
            foreach(var f in saved) {
                try{Move(Path.Combine(backup,f),Path.Combine(home,f));}
                catch{preserve=true;}
            }
            if(touched)try{registration.Store(home,oldVersion);}catch{preserve=true;}
            if(preserve)throw new Notice("回退未完成，已保留原文件备份");
            throw new Notice("更新未完成，已恢复原版");
        }
    }
    // 仅清理当前事务生成的已知文件，绝不递归清理安装目录或用户文件。
    internal void Clean(string package) {
        if(!reserved || preserve)return;
        try {
            if(!Directory.Exists(transaction))return;
            Plain(transaction);
            foreach(var folder in new[]{stage,backup}) {
                if(!Directory.Exists(folder))continue;
                Plain(folder);
                foreach(string name in files)File.Delete(Path.Combine(folder,name));
                Directory.Delete(folder,false);
            }
            File.Delete(package);
            File.Delete(Path.Combine(transaction,"verify.log"));
            Directory.Delete(transaction,false);
        } catch(IOException){} catch(UnauthorizedAccessException){} catch(Notice){}
    }
}
}
