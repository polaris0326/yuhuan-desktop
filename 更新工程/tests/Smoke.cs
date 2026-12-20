// 测试单独编译。只对新建的临时目录操作，不调用正式启动入口，不写真实安装登记。
using System;
using System.IO;
using System.IO.Compression;
using System.Diagnostics;
using System.Net;
using System.Web.Script.Serialization;
using System.Reflection;
using System.Threading;
using Yuhuan.Update;

internal sealed class MockRegistration:Registration {
    internal readonly bool setup;
    internal int writes;
    internal string stored="0.9.9";
    public MockRegistration(bool flag) {setup=flag;}
    internal override bool Installed(string home) {return setup;}
    internal override void Store(string home,string version) {
        if(!setup)throw new Exception("portable registration");
        writes++;stored=version;
    }
}
internal sealed class MockReleases:Releases {
    internal string name,path,version,sha,caseName="";
    internal long size;
    internal int downloads;
    internal string halt;
    internal MockReleases(string job,string v,bool setup) {
        version=v;name=Offer.Filename(v,setup);path=Path.Combine(job,name);
        size=new FileInfo(path).Length;
        sha=Hash(path);
    }
    internal override string Text(string url) {
        if(url.EndsWith("SHA256SUMS.txt"))return sha+"  "+name+"\n";
        if(url.EndsWith("UPDATE-NOTES.txt"))return "检查更新测试";
        if(caseName=="fallback")throw new WebException("模拟限流");
        string address=Web+"download/v"+version+"/"+name;
        string digest=caseName=="badHash"?"sha256:"+new string('1',64):"sha256:"+sha;
        var asset=new{name=name,state="uploaded",browser_download_url=caseName=="url"?"https://example.org/":address,size=size,
            digest=caseName=="missing"?null:digest};
        return new JavaScriptSerializer().Serialize(new{tag_name="v"+version,draft=caseName=="draft",prerelease=caseName=="pre",
            body="我的[更新说明](https://example.org/)",assets=caseName=="duplicate"?new[]{asset,asset}:new[]{asset}});
    }
    internal override string Tag(){return version;}
    internal override long Head(Offer o){return size;}
    internal override void Download(Offer o,string to,Action<long> progress) {
        downloads++;
        if(halt!=null) {
            using(var f=File.OpenRead(path))
            using(var temp=File.Create(to)) {
                byte[] chunk=new byte[16384];
                int n=f.Read(chunk,0,chunk.Length);
                temp.Write(chunk,0,n);
                File.WriteAllText(halt,"stop");
                progress(n);
                throw new Exception("cancellation ignored");
            }
        }
        using(var f=File.OpenRead(path))Copy(f,to,o.size,progress);
    }
}
internal sealed class BadMove:Patch {
    internal BadMove(string home,string key,Registration reg):base(home,key,reg,true){}
    internal override void ReplaceOne(string file) {
        if(file==Patch.Worker)throw new IOException("模拟文件占用");
        base.ReplaceOne(file);
    }
}
internal class Suite {
    static string dir,bundle,version;
    static int count;
    static readonly Version Old=new Version("0.9.9");
    static string Id(){return Guid.NewGuid().ToString("N");}
    static string NewDir(string name) {
        string d=Path.Combine(dir,name+" "+Id().Substring(0,6));
        if(Directory.Exists(d))throw new Exception("collision");
        Directory.CreateDirectory(d);return d;
    }
    static void Test(bool ok,string label) {
        if(!ok)throw new Exception("FAIL "+label);
        Console.WriteLine("OK "+label);count++;
    }
    static void Expect(Action a,string label) {
        try{a();}catch(Notice){Test(true,label);return;}
        throw new Exception("accepted "+label);
    }
    static void Fixture(string home,bool installed) {
        foreach(string f in Patch.Files(installed))File.WriteAllText(Path.Combine(home,f),"old-"+f);
        File.WriteAllText(Path.Combine(home,"用户文件.txt"),"keep-personal-file");
    }
    static void Rollback(bool interrupted) {
        string home=NewDir("失败回退");Fixture(home,true);
        var r=new MockRegistration(true);
        Patch p=interrupted?new BadMove(home,Id(),r):new Patch(home,Id(),r,true);
        p.Reserve(40);
        foreach(string f in Patch.Files(true))File.WriteAllText(Path.Combine(p.stage,f),"new");
        Expect(delegate{p.Commit("0.9.9",version,delegate{throw new Exception("模拟重启失败");});},interrupted?"locked file":"launch failed");
        foreach(string f in Patch.Files(true)) {
            if(File.ReadAllText(Path.Combine(home,f))!="old-"+f)throw new Exception("old file changed");
        }
        Test(!p.preserve && r.stored=="0.9.9" && r.writes==(interrupted?0:2),"old files and registration restored");
        p.Clean(Path.Combine(p.transaction,"tmp"));
        Test(!Directory.Exists(p.transaction),"rollback cleanup");
    }
    static void Reject(MockReleases mock) {
        var reg=new MockRegistration(false);
        var home=NewDir("损坏测试");
        var p=new Patch(home,Id(),reg,false);
        p.Reserve(80);
        string file=Path.Combine(p.transaction,"tamper.zip");
        File.WriteAllBytes(file,new byte[]{1,2,3});
        var offer=new Offer{size=3,sha=new string('3',64),installed=false,version=version};
        Expect(delegate{p.Prepare(file,offer);},"corrupt data");
        offer.size=4;Expect(delegate{p.Prepare(file,offer);},"size mismatch");
        File.Delete(file);
        using(var zip=ZipFile.Open(file,ZipArchiveMode.Create))zip.CreateEntry("桌面玉环-"+version+"-便携版/../evil");
        Expect(delegate{p.Unpack(file,version);},"zip traversal");
        File.Delete(file);
        using(var zip=ZipFile.Open(file,ZipArchiveMode.Create))zip.CreateEntry("桌面玉环-"+version+"-便携版/使用指南.txt");
        Expect(delegate{p.Unpack(file,version);},"incomplete zip");
        File.Delete(file);
        Expect(delegate{Releases.Copy(new MemoryStream(new byte[]{0}),file,100,delegate{});},"truncated stream");
        p.Clean(file);
        Test(!File.Exists(Path.Combine(home,"evil")) && !Directory.Exists(p.transaction),"bad archive cleanup");
        foreach(string kind in new[]{"pre","draft","url","duplicate"}) {
            mock.caseName=kind;
            Expect(delegate{mock.Latest(Old,false);},kind);
        }
        foreach(string kind in new[]{"missing","fallback"}) {
            mock.caseName=kind;
            var o=mock.Latest(Old,false);
            Test(o.sha==mock.sha && o.size==mock.size && o.notes.Length>1,kind+" digest & notes");
        }
        mock.caseName="";
        Test(mock.Latest(new Version(version),false).sha==null && mock.Latest(new Version("99.1.1"),false).sha==null,"no repeat/no downgrade");
        Expect(delegate{mock.Latest(Old,true);},"no cross-package update");
        Expect(delegate{Releases.Parse(version+"-beta");},"preview tag");
        Expect(delegate{Releases.FindSum(mock.sha+"  x\n"+mock.sha+"  x","x");},"duplicated SHA entry");
        Test(!Releases.Allowed(new Uri("https://example.com/")) && !Releases.Allowed(new Uri("http://github.com/")) &&
                !Releases.Allowed(new Uri("https://github.com/other/user/releases/latest")),"URL restrictions");
        string folder=NewDir("停止");
        var runner=new Job(folder,Id(),Old,home,Process.GetCurrentProcess());
        Expect(delegate{runner.Run(mock,reg,version,new string('b',64),delegate{});},"changed release");
        File.WriteAllText(Path.Combine(folder,"cancel"),"");
        Expect(delegate{runner.Run(mock,reg,version,mock.sha,delegate{});},"cancel before download");
        Test(mock.downloads==0,"no download on check, stale offer or cancel");
        var stopFolder=NewDir("取消下载");
        var cancel=new Job(stopFolder,Id(),Old,home,Process.GetCurrentProcess());
        mock.halt=Path.Combine(stopFolder,"cancel");
        Expect(delegate{cancel.Run(mock,reg,version,mock.sha,delegate{});},"cancel partial download");
        Test(Directory.GetFileSystemEntries(home).Length==0 && mock.downloads==1,"partial download cleanup");
        mock.halt=null;mock.downloads=0;
    }
    // 退出确认由测试进程响应，不连接桌面中已经运行的玉环。
    static int OldProcess(string folder) {
        string state=Path.Combine(folder,"state.json");
        for(int n=0;n<2700;n++) {
            if(File.Exists(Path.Combine(folder,"stop")))return 7;
            try {
                if(File.Exists(state) && File.ReadAllText(state).Contains("\"phase\":\"ready\"")) {
                    File.WriteAllText(Path.Combine(folder,"commit"),"yes");
                    return 0;
                }
            }catch(IOException){}
            Thread.Sleep(100);
        }
        return 6;
    }
    static void Upgrade(MockReleases mock,bool setup,string previous) {
        string home=NewDir(setup?"安装版 玉环":"便携版 玉环");
        Fixture(home,setup);
        if(previous!=null) {
            foreach(var name in Patch.Files(false))
                if(File.Exists(Path.Combine(previous,name)))File.Copy(Path.Combine(previous,name),Path.Combine(home,name),true);
        }
        string folder=NewDir("通信");
        string key=Id();
        var reg=new MockRegistration(setup);
        var launch=new ProcessStartInfo(Assembly.GetExecutingAssembly().Location,"--old \""+folder+"\""){UseShellExecute=false,CreateNoWindow=true};
        using(var owner=Process.Start(launch)) {
            try {
                var runner=new Job(folder,key,Old,home,owner);
                int launches=0;
                runner.Run(mock,reg,null,null,delegate{throw new Exception("check launched app");});
                string state=Path.Combine(folder,"state.json");
                Test(mock.downloads==0 && File.ReadAllText(state).Contains("\"phase\":\"available\""),"metadata only "+mock.name);
                runner.Run(mock,reg,version,mock.sha,delegate(string target){
                    if(target!=home)throw new Exception("folder mismatch");
                    launches++;
                    Patch.Probe(target,Path.Combine(folder,"restart.log"));
                });
                string final=File.ReadAllText(state);
                if(!final.Contains("\"phase\":\"success\""))throw new Exception("status "+final);
                Test(owner.HasExited && owner.ExitCode==0 && launches==1 && mock.downloads==1,"old exit + headless restart "+mock.name);
                foreach(var f in Patch.Files(false)) {
                    if(Releases.Hash(Path.Combine(home,f))!=Releases.Hash(Path.Combine(bundle,"app","桌面玉环-"+version+"-便携版",f)))
                        throw new Exception("file differs: "+f);
                }
                Test(File.ReadAllText(Path.Combine(home,"用户文件.txt"))=="keep-personal-file" &&
                    !Directory.Exists(Path.Combine(home,".yuhuan-"+key)),"all five payload hashes + preserved user file + clean staging");
                Test(reg.writes==(setup?1:0) && (!setup || reg.stored==version) &&
                    File.Exists(Path.Combine(home,Patch.Uninstall))==setup,"type, uninstall entry and installation metadata "+setup);
            } finally {File.WriteAllText(Path.Combine(folder,"stop"),"done");}
        }
    }
    static int Main(string[] args) {
        if(args.Length==2 && args[0]=="--old")return OldProcess(args[1]);
        if(args.Length<2)return 2;
        try {
            dir=Path.Combine(Path.GetTempPath(),"Yuhuan-Tests-"+Id().Substring(0,10));
            Directory.CreateDirectory(dir);
            Console.WriteLine("TEST_ROOT "+dir);
            version=Releases.Parse(args[1]).ToString(3);
            bundle=Path.GetFullPath(args[0]);
            var mock=new MockReleases(bundle,version,false);
            Reject(mock);
            Rollback(true);Rollback(false);
            if(args.Length<3 || args[2]!="--quick") {
                string previous=args.Length>=3?args[2]:null;
                Upgrade(mock,false,previous);
                Upgrade(new MockReleases(bundle,version,true),true,previous);
            }
            Console.WriteLine("UPDATE_SUITE_OK "+count);return 0;
        } catch(Exception e){Console.WriteLine(e.ToString());return 1;}
    }
}
