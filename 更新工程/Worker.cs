using System;
using System.Diagnostics;
using System.Reflection;
using System.IO;
using System.Net;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;

namespace Yuhuan.Update {
internal sealed class Job {
    internal readonly string folder,id;
    readonly Version current;
    readonly string home;
    readonly Process parent;
    bool restarting;
    internal Job(string path,string key,Version version,string dir,Process owner) {
        folder=path;id=key;current=version;home=dir;parent=owner;
    }
    internal void Status(string phase,string details="",Offer offer=null,long bytes=0) {
        string path=Path.Combine(folder,"state.json"),tmp=path+".new";
        string json=new JavaScriptSerializer().Serialize(new{phase=phase,detail=details,offer=offer,bytes=bytes});
        for(int i=0;;i++) {
            try {
                File.WriteAllText(tmp,json,new UTF8Encoding(false));
                if(File.Exists(path))File.Replace(tmp,path,null);else File.Move(tmp,path);
                return;
            }catch(IOException){if(i>8)throw;Thread.Sleep(25);}
        }
    }
    void CheckCancel() {
        if(parent.HasExited || File.Exists(Path.Combine(folder,"cancel")))throw new Notice("已取消更新");
    }
    void Handoff() {
        Status("ready");
        string consent=Path.Combine(folder,"commit");
        for(int i=0;i<900;i++) {
            if(File.Exists(consent)) {
                if(!parent.WaitForExit(30000))throw new Notice("玉环仍在运行，未替换文件");
                restarting=true;
                return;
            }
            if(File.Exists(Path.Combine(folder,"cancel")))throw new Notice("已取消更新");
            Thread.Sleep(100);
        }
        throw new Notice("确认超时，未替换文件");
    }
    internal void Run(Releases releases,Registration reg,string requested,string expected,Action<string> launch) {
        bool setup=reg.Installed(home);
        Status("checking");
        var offer=releases.Latest(current,setup);
        CheckCancel();
        if(requested==null) {
            Status(offer.sha==null?"current":"available","",offer);
            return;
        }
        if(offer.sha==null || requested!=offer.version || expected!=offer.sha)
            throw new Notice("发行信息有变，请重新检查");
        var patch=new Patch(home,id,reg,setup);
        string package=Path.Combine(patch.transaction,offer.Name);
        try {
            patch.Reserve(offer.size);
            Status("download","",offer);
            releases.Download(offer,package,delegate(long n) {
                CheckCancel();Status("download","",offer,n);
            });
            Status("verify","",offer);
            patch.Prepare(package,offer);
            CheckCancel();
            Status("probe","",offer);
            Patch.Probe(patch.stage,Path.Combine(patch.transaction,"verify.log"));
            CheckCancel();
            Handoff();
            patch.Commit(current.ToString(3),requested,launch);
            restarting=false;
            Status("success","已更新到 "+requested,offer);
        } catch(Exception e) {
            if(restarting) {
                string note=e is Notice ? e.Message : "未完成升级，请检查安装目录";
                try {Status("error",note);} finally {if(!patch.preserve)launch(home);}
                return;
            }
            throw;
        } finally {patch.Clean(package);}
    }
}
internal static class Program {
    static int Main(string[] args) {
        Job job=null;
        try {
            if((args.Length!=3 || args[0]!="check") && (args.Length!=5 || args[0]!="apply"))return 2;
            if(!Regex.IsMatch(args[2],@"\A[a-f0-9]{32}\z"))return 2;
            var here=Assembly.GetExecutingAssembly();
            var v=here.GetName().Version;
            var current=new Version(v.Major,v.Minor,v.Build);
            string token=args[2];
            var dir=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"YuhuanDesktop","updates",token);
            Patch.Plain(dir);
            bool apply=args.Length==5;
            using(var owner=Process.GetProcessById(Int32.Parse(args[1]))) {
                string exe=owner.MainModule.FileName;
                if(Path.GetFileName(exe)!=Patch.Pet)return 3;
                var home=Path.GetDirectoryName(exe);
                job=new Job(dir,token,current,home,owner);
                string worker=Path.Combine(home,Patch.Worker);
                if(!String.Equals(here.Location,Path.Combine(apply?dir:home,Patch.Worker),StringComparison.OrdinalIgnoreCase) ||
                    (apply && Releases.Hash(here.Location)!=Releases.Hash(worker)))
                    throw new Notice("更新组件不匹配，请修复安装");
                ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
                job.Run(new Releases(),new Registration(),apply?args[3]:null,apply?args[4]:null,Patch.Launch);
            }
            return 0;
        }catch(Exception e) {
            if(job!=null)try {
                string note="检查失败，请稍后重试";
                if(e is WebException)note="暂时连不上 GitHub，请稍后重试";
                else if(e is Notice)note=e.Message;
                else if(e is UnauthorizedAccessException)note="当前目录不可写，未替换程序";
                else if(e is IOException)note="文件读写失败，请检查空间和占用";
                else if(e is InvalidDataException)note="下载文件格式不正确";
                job.Status("error",note);
            }catch{}
            return 1;
        }
    }
}
}
