// 只读取本仓库的稳定发行。远端说明只能作为纯文本，不接受脚本、路径或任意下载地址。
using System;
using System.IO;
using System.Net;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using System.Collections.Generic;
using System.Security.Cryptography;
using System.Diagnostics;

namespace Yuhuan.Update {
internal sealed class Notice : Exception {
    public Notice(string message) : base(message) {}
}
internal sealed class Offer {
    public string version, sha, notes;
    public long size;
    public bool installed;
    public string Name { get { return Filename(version,installed); } }
    public static string Filename(string v, bool setup) {
        return "Yuhuan-"+v+"-x64-"+(setup ? "Setup.exe" : "Portable.zip");
    }
}
internal class Releases {
    const string Repo="polaris0326/yuhuan-desktop";
    internal const string Web="https://github.com/"+Repo+"/releases/";
    const string Api="https://api.github.com/repos/"+Repo+"/releases/latest";
    const string Raw="https://raw.githubusercontent.com/"+Repo+"/v";
    internal const long Limit=768L*1024*1024;
    internal static Version Parse(string s) {
        if (s==null || !Regex.IsMatch(s,@"\A(?:0|[1-9][0-9]{0,3})\.(?:0|[1-9][0-9]{0,3})\.(?:0|[1-9][0-9]{0,3})\z"))
            throw new Notice("版本号格式不正确");
        return new Version(s);
    }
    internal static string Digest(string s) {
        if(s==null || !Regex.IsMatch(s,@"\A[0-9a-fA-F]{64}\z"))throw new Notice("缺少有效的 SHA-256 校验值");
        return s.ToLowerInvariant();
    }
    internal static string Hash(string src) {
        using(var sha=SHA256.Create())
        using(var f=File.OpenRead(src)) return BitConverter.ToString(sha.ComputeHash(f)).Replace("-","").ToLowerInvariant();
    }
    static Dictionary<string,object> Json(string str) {
        var v=new JavaScriptSerializer{MaxJsonLength=1048576,RecursionLimit=24}.DeserializeObject(str) as Dictionary<string,object>;
        if(v==null)throw new Notice("发行数据无法识别");
        return v;
    }
    static string Notes(string s) {
        if(String.IsNullOrWhiteSpace(s))return "新版已发布。更新前会自动校验文件。";
        s=Regex.Replace(s,@"!?\[([^\]]{0,256})\]\([^)]{0,1024}\)","$1");
        s=Regex.Replace(s,@"https?://\S+|<[^>]{0,512}>|[#*`]|[\u202A-\u202E\u2066-\u2069]"," ");
        s=Regex.Replace(s,@"\s+"," ").Trim();
        return s.Length>340 ? s.Substring(0,339)+"…" : s;
    }
    internal static bool Allowed(Uri u) {
        if(!u.IsAbsoluteUri || u.Scheme!="https" || u.Port!=443 || u.UserInfo.Length!=0 || u.Fragment.Length!=0)return false;
        if(u.Host=="github.com")return u.AbsoluteUri.StartsWith(Web,StringComparison.Ordinal);
        if(u.Host=="api.github.com")return u.AbsoluteUri==Api;
        if(u.Host=="raw.githubusercontent.com")return u.AbsoluteUri.StartsWith(Raw,StringComparison.Ordinal);
        return u.Host=="release-assets.githubusercontent.com" || u.Host=="objects.githubusercontent.com" ||
            u.Host=="github-releases.githubusercontent.com";
    }
    static HttpWebResponse Get(string url,bool follow,bool head=false) {
        var uri=new Uri(url);
        for(int i=0;i<5;i++) {
            if(!Allowed(uri))throw new Notice("下载地址不属于发行仓库");
            var req=(HttpWebRequest)WebRequest.Create(uri);
            req.Method=head ? "HEAD":"GET";
            req.UserAgent="YuhuanDesktop-Windows";
            req.AllowAutoRedirect=false;
            req.Timeout=13000;req.ReadWriteTimeout=20000;
            req.KeepAlive=false;
            req.Headers[HttpRequestHeader.CacheControl]="no-cache";
            if(uri.Host=="api.github.com")req.Accept="application/vnd.github+json";
            HttpWebResponse resp;
            try {resp=(HttpWebResponse)req.GetResponse();}
            catch(WebException ex) {if(ex.Response!=null)ex.Response.Close();throw;}
            if((int)resp.StatusCode==200)return resp;
            if((int)resp.StatusCode<300 || (int)resp.StatusCode>=400) {
                resp.Close(); throw new Notice("发行服务返回异常");
            }
            if(!follow)return resp;
            using(resp)uri=new Uri(uri,resp.Headers["Location"]);
        }
        throw new Notice("重定向次数过多");
    }
    internal virtual string Text(string url) {
        using(var r=Get(url,true))
        using(var input=r.GetResponseStream())
        using(var mem=new MemoryStream()) {
            byte[] buf=new byte[16384];int n;
            while((n=input.Read(buf,0,buf.Length))>0) {
                if(mem.Length+n>1048576)throw new Notice("发行信息过大");
                mem.Write(buf,0,n);
            }
            return Encoding.UTF8.GetString(mem.ToArray()).TrimStart('\uFEFF');
        }
    }
    internal virtual string Tag() {
        using(var r=Get(Web+"latest",false)) {
            string to=r.Headers["Location"] ?? "";
            if(!to.StartsWith(Web+"tag/v",StringComparison.Ordinal))throw new Notice("无法确认最新正式版");
            return to.Substring((Web+"tag/v").Length);
        }
    }
    static string Url(Offer o) {return Web+"download/v"+o.version+"/"+o.Name;}
    internal virtual long Head(Offer o) {using(var r=Get(Url(o),true,true))return r.ContentLength;}
    internal static string FindSum(string text,string name) {
        var m=Regex.Matches(text,@"(?im)^([a-f0-9]{64})[ \t]+\*?"+Regex.Escape(name)+@"[ \t]*\r?$");
        if(m.Count!=1)throw new Notice("此版本未提供对应的校验值");
        return Digest(m[0].Groups[1].Value);
    }
    static bool Optional(Exception e) {
        return e is WebException || e is IOException || e is ArgumentException || e is InvalidOperationException;
    }
    internal Offer Latest(Version current,bool installed) {
        Dictionary<string,object> data=null;
        string target=null;
        try {data=Json(Text(Api));}
        catch(Exception e) {if(!Optional(e))throw;}
        if(data!=null) {
            if(!Object.Equals(data["draft"],false) || !Object.Equals(data["prerelease"],false))throw new Notice("忽略预览版或草稿");
            string tag=data["tag_name"] as string;
            if(tag==null || !tag.StartsWith("v",StringComparison.Ordinal))throw new Notice("正式版标签格式不正确");
            target=tag.Substring(1);
        } else target=Tag();
        var release=Parse(target);
        if(release<=current)return new Offer{installed=installed,version=target};
        var o=new Offer{version=target,installed=installed};
        if(data!=null) {
            foreach(var item in (object[])data["assets"]) {
                var asset=(Dictionary<string,object>)item;
                if(!Object.Equals(asset["name"],o.Name))continue;
                if(o.size!=0 || !Object.Equals(asset["state"],"uploaded") || !Object.Equals(asset["browser_download_url"],Url(o)))
                    throw new Notice("发行附件与当前版本不匹配");
                o.size=Convert.ToInt64(asset["size"]);
                object d;
                if(asset.TryGetValue("digest",out d) && d!=null) {
                    string digest=Convert.ToString(d);
                    if(!digest.StartsWith("sha256:",StringComparison.Ordinal))throw new Notice("不支持该校验类型");
                    o.sha=Digest(digest.Substring(7));
                }
            }
            if(o.size==0)throw new Notice(installed ? "还没有对应的安装包" : "还没有对应的便携包");
            o.notes=Notes(data.ContainsKey("body")?data["body"] as string:null);
        } else {
            // 限流时仍按正式版标签取校验清单；HEAD 只获取大小，不预下载附件。
            o.size=Head(o);
            string text=null;
            try {text=Text(Raw+target+"/UPDATE-NOTES.txt");}
            catch(Exception e) {if(!Optional(e))throw;}
            o.notes=Notes(text);
        }
        if(o.size<1 || o.size>Limit)throw new Notice("发行包大小异常");
        if(o.sha==null)o.sha=FindSum(Text(Raw+target+"/SHA256SUMS.txt"),o.Name);
        return o;
    }
    internal virtual void Download(Offer o,string path,Action<long> progress) {
        using(var resp=Get(Url(o),true))
        using(var input=resp.GetResponseStream()) {
            if(resp.ContentLength>=0 && resp.ContentLength!=o.size)throw new Notice("下载长度不匹配");
            Copy(input,path,o.size,progress);
        }
    }
    internal static void Copy(Stream input,string path,long size,Action<long> progress) {
        if(size<=0 || size>Limit)throw new Notice("文件大小超出范围");
        using(var f=new FileStream(path,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
            byte[] buf=new byte[128*1024];int n;
            var elapsed=Stopwatch.StartNew();
            while((n=input.Read(buf,0,buf.Length))>0) {
                if(f.Length+n>size)throw new Notice("下载内容超出预期大小");
                f.Write(buf,0,n);
                if(elapsed.ElapsedMilliseconds>=220){progress(f.Length);elapsed.Restart();}
            }
            if(f.Length!=size)throw new Notice("下载没有完成");
            f.Flush(true);
        }
        progress(size);
    }
}
}
