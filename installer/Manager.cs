using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Collections;
using System.Text;
using System.Security.Cryptography;
using System.IO.Compression;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using System.Drawing;
using System.Diagnostics;
[assembly: System.Reflection.AssemblyTitle("MiGTablet Installer")]
[assembly: System.Reflection.AssemblyProduct("MiGTablet")]
[assembly: System.Reflection.AssemblyVersion("1.0.2.0")]
[assembly: System.Reflection.AssemblyFileVersion("1.0.2.0")]
[assembly: System.Reflection.AssemblyInformationalVersion("1.0.2-beta")]

class Manager {

 static readonly HashSet<string> Retired=new HashSet<string>(new[]{"camera"});
 static readonly string[] WeaponIds={"weapons","slam","umbk","scalp","jdam-er"};
 static string[] Members(string id){return id=="weapon-pack-1"?new[]{"weapons","slam"}:id=="weapon-pack-2"?new[]{"umbk","scalp","jdam-er"}:new[]{id};}
 static Dictionary<string,object>[] VisibleFeatures(Dictionary<string,object>[] catalog){
  var ids=new HashSet<string>(catalog.Select(c=>S(c,"id")));
  bool p1=Members("weapon-pack-1").All(ids.Contains),p2=Members("weapon-pack-2").All(ids.Contains);
  var result=catalog.Where(c=>!Retired.Contains(S(c,"id"))&&(!(p1||p2)||!WeaponIds.Contains(S(c,"id")))).ToList();
  if(p1)result.Add(new Dictionary<string,object>{{"id","weapon-pack-1"},{"name","Weapon Pack 1 — JDAM / LGB / HARM / SLAM"},{"description","Stock-weapon integration. SLAM flight-tested by the user."},{"requires",new[]{"core"}}});
  if(p2)result.Add(new Dictionary<string,object>{{"id","weapon-pack-2"},{"name","Weapon Pack 2 — FAB-UMBK / SCALP / JDAM-ER"},{"description","Additional weapon models, with shared weapon support included."},{"requires",new[]{"core"}}});
  return result.ToArray();
 }
 static bool FeatureInstalled(string id,HashSet<string> installed){
  if(id=="weapon-pack-1")return Members(id).All(installed.Contains);
  if(id=="weapon-pack-2")return Members(id).All(installed.Contains);
  return installed.Contains(id);
 }
 static void SetAllChecks(CheckedListBox list,bool value){for(int i=0;i<list.Items.Count;i++)list.SetItemChecked(i,value);}

 static string Updates;
 static string Home(string d,string s){if(string.IsNullOrWhiteSpace(d)||string.IsNullOrWhiteSpace(s))return null;return Safe(s,"MiGTabletManager/"+Hash(Encoding.UTF8.GetBytes(Path.GetFullPath(d).ToLowerInvariant())).Substring(0,16));}
 static JavaScriptSerializer J=new JavaScriptSerializer{MaxJsonLength=int.MaxValue};
 static Dictionary<string,object> Obj(object o){return (Dictionary<string,object>)o;}
 static object[] Arr(object o){return ((IEnumerable)o).Cast<object>().ToArray();}
 static string S(Dictionary<string,object>d,string k){return d.ContainsKey(k)?Convert.ToString(d[k]):"";}
 static string Hash(byte[] b){using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(b)).Replace("-","").ToLowerInvariant();}
 static string FH(string p){return File.Exists(p)?Hash(File.ReadAllBytes(p)):"";}
 static string ResolvePath(string root,string rel){
  if(Path.IsPathRooted(rel)||rel.Split('/','\\').Any(x=>x=="..")||rel.Contains(":"))throw new Exception("Unsafe package path: "+rel);
  var r=Path.GetFullPath(root).TrimEnd('\\')+"\\";var p=Path.GetFullPath(Path.Combine(r,rel));
  if(!p.StartsWith(r,StringComparison.OrdinalIgnoreCase))throw new Exception("Path escapes target root");
  return p;
 }
 static string Safe(string root,string rel){
  string p=ResolvePath(root,rel);
  if(File.Exists(p)&&(File.GetAttributes(p)&FileAttributes.ReparsePoint)!=0)throw new Exception("Linked files are not supported: "+p);
  for(var q=Path.GetDirectoryName(p);q!=null;q=Path.GetDirectoryName(q))if(Directory.Exists(q)&&(File.GetAttributes(q)&FileAttributes.ReparsePoint)!=0)throw new Exception("Linked directories are not supported: "+q);
  return p;
 }
 static void Write(string p,byte[] b){Directory.CreateDirectory(Path.GetDirectoryName(p));var tmp=p+".migtmp";File.WriteAllBytes(tmp,b);if(File.Exists(p))File.Replace(tmp,p,null);else File.Move(tmp,p);}
 static void Json(string p,object o){Write(p,Encoding.UTF8.GetBytes(J.Serialize(o)));}
 static Dictionary<string,object> Read(string p){return Obj(J.DeserializeObject(File.ReadAllText(p)));}
 sealed class Slice:Stream{
  Stream s;long start,len;public Slice(Stream f,long a,long b){s=f;start=a;len=b;s.Position=a;}
  public override bool CanRead{get{return true;}}public override bool CanSeek{get{return true;}}public override bool CanWrite{get{return false;}}
  public override long Length{get{return len;}}public override long Position{get{return s.Position-start;}set{s.Position=start+value;}}
  public override int Read(byte[] b,int o,int c){return s.Read(b,o,(int)Math.Min(c,len-Position));}
  public override long Seek(long o,SeekOrigin w){Position=w==SeekOrigin.Begin?o:w==SeekOrigin.Current?Position+o:len+o;return Position;}
  public override void Flush(){}public override void SetLength(long x){throw new NotSupportedException();}public override void Write(byte[]b,int o,int c){throw new NotSupportedException();}
  protected override void Dispose(bool d){if(d)s.Dispose();base.Dispose(d);}
 }
 sealed class Pack:IDisposable{
  public ZipArchive Zip;public Dictionary<string,object>M;
  List<Pack> overlays=new List<Pack>();string source;
  public Pack(string path,string home):this(path){LoadUpdates(home);}
  public readonly HashSet<string> Offered=new HashSet<string>();
  void LoadUpdates(string home){
   var candidates=new Dictionary<string,Pack>(StringComparer.OrdinalIgnoreCase);
   string packSet=S(M,"packSet");
   // 1.0: packs bundled in this setup (payload entries updates/*.zip) come first, then ZIPs in the
   // update folder beside the EXE. Both go through the same checks below.
   var sources=new List<Func<Pack>>();
   foreach(var e in Zip.Entries.Where(x=>x.FullName.StartsWith("updates/",StringComparison.Ordinal)&&x.FullName.EndsWith(".zip",StringComparison.OrdinalIgnoreCase)).OrderBy(x=>x.FullName,StringComparer.OrdinalIgnoreCase).ToList()){var entry=e;sources.Add(()=>new Pack(entry));}
   if(Directory.Exists(Updates))foreach(var file in Directory.GetFiles(Updates,"*.zip").OrderBy(x=>x,StringComparer.OrdinalIgnoreCase)){var path=file;sources.Add(()=>new Pack(path));}
   foreach(var open in sources){
    var u=open();var m=u.M;
    if(S(m,"packSet")!=packSet){u.Dispose();continue;}
    if(!m.ContainsKey("updateSchema")||Convert.ToInt32(m["updateSchema"])!=1)throw new Exception("Not a MiGTablet update: "+u.Name);
    string id=S(m,"id");if(!System.Text.RegularExpressions.Regex.IsMatch(id,@"^[a-z0-9-]{1,64}$"))throw new Exception("Invalid update ID");
    Version ver,min,baseMin,baseMax;
    if(!Version.TryParse(S(m,"version"),out ver)||!Version.TryParse(S(m,"minInstaller"),out min)||!Version.TryParse(S(m,"baseMin"),out baseMin)||!Version.TryParse(S(m,"baseMax"),out baseMax))throw new Exception("Invalid update version");
    var installed=new Version("1.0.2");var baseline=new Version(S(M,"version"));
    bool compatible=S(m,"dcsVersion")==S(M,"dcsVersion");
    if(!compatible&&M.ContainsKey("compatibleUpdateHashes"))compatible=Arr(M["compatibleUpdateHashes"]).Contains(u.SourceHash());
    if(min>installed||baseline<baseMin||baseline>baseMax||!compatible)throw new Exception("Incompatible update: "+id);
    string identity=id+"@"+ver;
    if(candidates.ContainsKey(identity)){var old=candidates[identity];if(u.SourceHash()!=old.SourceHash())throw new Exception("Conflicting update versions: "+identity);u.Dispose();continue;}
    candidates[identity]=u;
   }

   var fs=Arr(M["files"]).Select(Obj).ToDictionary(f=>S(f,"root")+":"+S(f,"path"),StringComparer.OrdinalIgnoreCase);
   var cs=Arr(M["components"]).Select(Obj).ToDictionary(c=>S(c,"id"));var touched=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
   foreach(var u in candidates.Values.OrderBy(x=>S(x.M,"id")).ThenBy(x=>new Version(S(x.M,"version")))){
    if(u.M.ContainsKey("requiresUpdates"))foreach(var dep in Obj(u.M["requiresUpdates"])){
     // Same-ID updates extend an earlier version. Other update families may sort later.
     IEnumerable<Pack> available = S(u.M,"id")==dep.Key ? overlays : candidates.Values.AsEnumerable();
     var requiredVersion = new Version(Convert.ToString(dep.Value));
     if(!available.Any(x=>S(x.M,"id")==dep.Key&&new Version(S(x.M,"version"))>=requiredVersion))
      throw new Exception("Missing prerequisite update: "+dep.Key+" "+dep.Value);
    }
    var localKeys=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    foreach(var c in Arr(u.M["components"]).Select(Obj)){cs[S(c,"id")]=c;Offered.Add(S(c,"id"));}
    foreach(var f in Arr(u.M["files"]).Select(Obj)){
     string key=S(f,"root")+":"+S(f,"path");if(!localKeys.Add(key)||touched.ContainsKey(key)&&touched[key]!=S(u.M,"id"))throw new Exception("Overlapping updates: "+key);touched[key]=S(u.M,"id");fs[key]=f;
    }
    overlays.Add(u);
   }
   foreach(var id in Retired)cs.Remove(id);
   foreach(var f in fs.Values)if(f.ContainsKey("variants"))f["variants"]=Arr(f["variants"]).Select(Obj).Where(v=>!Arr(v["components"]).Any(x=>Retired.Contains(Convert.ToString(x)))).ToArray();
   M["components"]=cs.Values.ToArray();M["files"]=fs.Values.ToArray();
   foreach(var c in cs.Values)foreach(var dep in Arr(c["requires"]))if(!cs.ContainsKey(Convert.ToString(dep)))throw new Exception("Missing component dependency");
   var allowedGates=new HashSet<string>(cs.Keys);allowedGates.UnionWith(Retired);
   if(packSet.Length>0&&M.ContainsKey("optionalFileGates"))allowedGates.UnionWith(Arr(M["optionalFileGates"]).Select(Convert.ToString));
   foreach(var f in fs.Values){if(S(f,"root")!="dcs"&&S(f,"root")!="sg")throw new Exception("Invalid update root");ResolvePath(Path.GetTempPath(),S(f,"path"));foreach(var id in Arr(f["components"]))if(!allowedGates.Contains(Convert.ToString(id)))throw new Exception("Unknown file component");}
  }
  public void Cache(string home){foreach(var u in overlays){string dest=Safe(home,"update-packages/"+S(u.M,"id")+"-"+S(u.M,"version")+".zip");if(!File.Exists(dest))Write(dest,u.SourceBytes());else if(FH(dest)!=u.SourceHash())throw new Exception("Cached update conflict");}}
  public string Summary(){return overlays.Count==0?"No update ZIPs loaded.":"Updates: "+string.Join(", ",overlays.Select(u=>S(u.M,"id")+" "+S(u.M,"version")));}

  public Pack(string path){source=Path.GetFullPath(path);Stream f=File.OpenRead(path);if(!path.EndsWith(".zip",StringComparison.OrdinalIgnoreCase)&&!path.EndsWith(".mtpack",StringComparison.OrdinalIgnoreCase)){
   f.Seek(-16,SeekOrigin.End);var br=new BinaryReader(f);long off=br.ReadInt64();if(Encoding.ASCII.GetString(br.ReadBytes(8))!="MIGTAB01")throw new Exception("Installer payload is missing");f=new Slice(f,off,f.Length-off-16);
  }Open(f);}
  byte[] raw;
  Pack(ZipArchiveEntry e){if(e.Length>536870912)throw new Exception("Bundled update too large: "+e.FullName);using(var s=e.Open())using(var b=new MemoryStream()){s.CopyTo(b);raw=b.ToArray();}source="setup:"+e.FullName;Open(new MemoryStream(raw,false));}
  public string Name{get{return raw!=null?source.Substring(6):Path.GetFileName(source);}}
  public string SourceHash(){return raw!=null?Hash(raw):FH(source);}
  public byte[] SourceBytes(){return raw!=null?raw:File.ReadAllBytes(source);}
  void Open(Stream f){Zip=new ZipArchive(f,ZipArchiveMode.Read);
   if(Zip.Entries.Count>10000||Zip.Entries.Sum(e=>e.Length)>2147483648L)throw new Exception("Update archive too large");
   var names=new HashSet<string>(StringComparer.OrdinalIgnoreCase);foreach(var e in Zip.Entries){ResolvePath(Path.GetTempPath(),e.FullName);if(!names.Add(e.FullName))throw new Exception("Duplicate ZIP entry");}
   if(Zip.GetEntry("manifest.json")==null||Zip.GetEntry("manifest.json").Length>16777216)throw new Exception("Missing or oversized manifest");using(var r=new StreamReader(Zip.GetEntry("manifest.json").Open()))M=Obj(J.DeserializeObject(r.ReadToEnd()));if(Convert.ToInt32(M["schema"])!=1)throw new Exception("Unsupported package schema");}
  public byte[] Blob(string n){if(!System.Text.RegularExpressions.Regex.IsMatch(n,@"^blobs/[a-f0-9]{64}$"))throw new Exception("Invalid blob");using(var m=new MemoryStream()){var e=Zip.GetEntry(n);if(e==null){foreach(var u in overlays)if(u.Zip.GetEntry(n)!=null)return u.Blob(n);}if(e==null)throw new Exception("Missing payload: "+n);using(var s=e.Open())s.CopyTo(m);var b=m.ToArray();if(Hash(b)!=n.Substring(6))throw new Exception("Corrupt payload: "+n);return b;}}
  public byte[] Delta(byte[] b,object ops){using(var m=new MemoryStream()){foreach(var o in Arr(ops)){var d=Obj(o);if(d.ContainsKey("blob")){var v=Blob(S(d,"blob"));m.Write(v,0,v.Length);}else{int a=Convert.ToInt32(d["offset"]),n=Convert.ToInt32(d["length"]);if(a<0||n<0||a>b.Length-n)throw new Exception("Invalid patch span");m.Write(b,a,n);}}return m.ToArray();}}
  public void Dispose(){foreach(var u in overlays)u.Dispose();Zip.Dispose();}
 }
 static string Strip(string t,Dictionary<string,object> f){string a=S(f,"start"),b=S(f,"end");int i=t.IndexOf(a,StringComparison.Ordinal);if(i<0)return t;int j=t.IndexOf(b,i,StringComparison.Ordinal);if(j<0)throw new Exception("Incomplete MiGTablet hook: "+S(f,"path"));j+=b.Length;if(j<t.Length&&t[j]=='\r')j++;if(j<t.Length&&t[j]=='\n')j++;return t.Remove(i,j-i);}
 static bool Ships(Dictionary<string,object> f,string h){if(S(f,"kind")!="file"||h.Length==0)return false;if(S(f,"hash")==h)return true;if(f.ContainsKey("variants"))foreach(var v in Arr(f["variants"]).Select(Obj))if(v.ContainsKey("hash")&&S(v,"hash")==h)return true;return false;}
 static bool Any(Dictionary<string,object>f,HashSet<string> sel){return Arr(f["components"]).Any(x=>sel.Contains(Convert.ToString(x)));}
 enum SelectionMode { Replace, Install, Uninstall }
 static HashSet<string> InstalledComponents(Dictionary<string,object> state, Dictionary<string,object>[] comps, Dictionary<string,object>[] files){
  var installed=new HashSet<string>();
  if(state==null)return installed;
  installed.UnionWith(Arr(state["components"]).Select(Convert.ToString));
  if(!comps.Any(c=>S(c,"id")=="map-caucasus")){
   if(installed.Remove("map-caucasus")|installed.Remove("map-gulf")|installed.Remove("lockscreen")|installed.Remove("homescreen"))
    installed.Add("core");
  }
  installed.ExceptWith(Retired);
  return installed;
 }
 static HashSet<string> ResolveSelection(string selected,SelectionMode mode,Dictionary<string,object> state,Dictionary<string,object>[] comps,Dictionary<string,object>[] files){
  var aliases=new HashSet<string>(selected.Split(new[]{','},StringSplitOptions.RemoveEmptyEntries));
  var catalog=comps.ToDictionary(c=>S(c,"id"));var requested=new HashSet<string>();
  foreach(var alias in aliases)foreach(var id in Members(alias)){if(!catalog.ContainsKey(id))throw new Exception("Unknown component: "+alias);requested.Add(id);}
  var result=mode==SelectionMode.Replace?new HashSet<string>():InstalledComponents(state,comps,files);
  result.IntersectWith(catalog.Keys);
  if(mode!=SelectionMode.Replace&&requested.Count==0)throw new Exception("Select a component first.");
  if(mode==SelectionMode.Uninstall){
   result.ExceptWith(requested);
   if(aliases.Contains("weapon-pack-1")&&Members("weapon-pack-2").Any(result.Contains))result.Add("weapons");
   if(aliases.Contains("weapon-pack-2")&&!WeaponIds.Where(x=>x!="weapons").Any(result.Contains))result.Remove("weapons");
   foreach(var c in comps.Where(c=>result.Contains(S(c,"id"))))foreach(var dep in Arr(c["requires"]).Select(Convert.ToString))if(!result.Contains(dep))throw new Exception("Uninstall "+S(c,"name")+" before removing "+dep+".");
  }else{
   var pending=new Stack<string>(requested);
   while(pending.Count>0){var id=pending.Pop();if(result.Add(id))foreach(var dep in Arr(catalog[id]["requires"]))pending.Push(Convert.ToString(dep));}
  }
  return result;
 }
 static void Apply(string package,string dcs,string sg,string selected,Action<string> log,SelectionMode mode=SelectionMode.Replace){
  if(string.IsNullOrWhiteSpace(dcs)||string.IsNullOrWhiteSpace(sg))throw new Exception("Choose both installation folders.");
  using(var gate=new System.Threading.Mutex(false,"Local\\MiGTablet-"+Hash(Encoding.UTF8.GetBytes(Path.GetFullPath(dcs).ToLowerInvariant())).Substring(0,24))){bool held=false;try{try{held=gate.WaitOne(0);}catch(System.Threading.AbandonedMutexException){held=true;}if(!held)throw new Exception("Another MiGTablet installer is already working on this DCS folder.");ApplyInner(package,dcs,sg,selected,log,mode);}finally{if(held)gate.ReleaseMutex();}}
 }
 static void ApplyInner(string package,string dcs,string sg,string selected,Action<string> log,SelectionMode mode){
  dcs=Path.GetFullPath(dcs);sg=Path.GetFullPath(sg);if(dcs==sg)throw new Exception("DCS and Saved Games must be different folders.");
  if(Process.GetProcessesByName("DCS").Length>0)throw new Exception("Close DCS before installing or uninstalling.");
  string home=Safe(sg,"MiGTabletManager/"+Hash(Encoding.UTF8.GetBytes(dcs.ToLowerInvariant())).Substring(0,16));Directory.CreateDirectory(home);
  string statePath=Path.Combine(home,"state.json"),journal=Path.Combine(home,"transaction.json");
  if(File.Exists(journal))throw new Exception("An interrupted transaction needs recovery. Run this installer with --recover and the same folder paths.");
  using(var p=new Pack(package,home)){
   var comps=Arr(p.M["components"]).Select(Obj).ToArray();
   var files=Arr(p.M["files"]).Select(Obj).ToArray();
   var state=File.Exists(statePath)?Read(statePath):null;
   var sel=ResolveSelection(selected,mode,state,comps,files);
   foreach(var id in sel)if(!comps.Any(c=>S(c,"id")==id))throw new Exception("Unknown component: "+id);
   foreach(var c in comps.Where(c=>sel.Contains(S(c,"id"))))foreach(var dep in Arr(c["requires"]))if(!sel.Contains(Convert.ToString(dep)))throw new Exception(S(c,"name")+" requires "+dep);
   if(sel.Count>0){var cfg=Safe(dcs,"autoupdate.cfg");if(!File.Exists(cfg)||S(Read(cfg),"version")!=S(p.M,"dcsVersion"))throw new Exception("This baseline requires DCS "+S(p.M,"dcsVersion")+". Select its installation folder.");}
   var records=state!=null?Obj(state["records"]):new Dictionary<string,object>();
   var next=new Dictionary<string,object>();var actions=new List<Dictionary<string,object>>();string txn=Path.Combine(home,"staging-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(txn);
   var seen=new HashSet<string>();
   try{
    foreach(var f in files){string root=S(f,"root");if(root!="dcs"&&root!="sg")throw new Exception("Invalid target root");string key=root+":"+S(f,"path"),target=Safe(root=="dcs"?dcs:sg,S(f,"path"));if(!seen.Add(key))throw new Exception("Duplicate target: "+key);
     bool active=Any(f,sel);if(!active&&!records.ContainsKey(key)){
      bool legacy=File.Exists(target)&&(f.ContainsKey("legacyHashes")&&Arr(f["legacyHashes"]).Contains(FH(target))||S(f,"kind")=="hook"&&File.ReadAllText(target).Contains(S(f,"start")));
      if(!legacy)continue;
     }
     byte[] current=File.Exists(target)?File.ReadAllBytes(target):null;string hash=current==null?"":Hash(current);Dictionary<string,object> rec;
     if(records.ContainsKey(key)){rec=Obj(records[key]);if(hash!=S(rec,"lastHash")){
      string kind=S(f,"kind");
      bool stock=root=="dcs"&&current!=null&&Convert.ToBoolean(rec["originalExists"])&&(kind=="hook"||kind=="patch"&&hash==S(f,"baseHash"));
      string backup=S(rec,"backup"),managed=Safe(home,"backups/"+Path.GetFileName(backup));
      if(stock&&string.Equals(managed,backup,StringComparison.OrdinalIgnoreCase)&&!(hash!=FH(managed))){}
      // 1.0.2: a DCS update replaced a patched file with ED's new stock file (the one this setup's patch is built on),
      // or another tool rewrote a file this setup hooks: the current file (without the MiGTablet block) is the new original.
      else if(kind=="patch"&&stock||kind=="hook"){
       byte[] original=current==null?null:kind=="hook"?Encoding.UTF8.GetBytes(Strip(Encoding.UTF8.GetString(current),f)):current;
       string kept=Path.Combine(home,"backups",Guid.NewGuid().ToString("N"));if(original!=null)Write(kept,original);
       rec=new Dictionary<string,object>{{"target",target},{"backup",kept},{"originalExists",original!=null},{"lastHash",hash}};
      }
      // 1.0.2: the file already holds bytes this setup installs (for example a fix applied by hand before this release).
      else if(!Ships(f,hash))throw new Exception("File changed outside installer; no files modified: "+target);
     }}
     else{
      byte[] original=current;
      if(S(f,"kind")=="patch"){
       if(hash==S(f,"baseHash")){}else if(f.ContainsKey("legacyHashes")&&Arr(f["legacyHashes"]).Contains(hash)){original=p.Delta(current,f["legacyReverse"]);if(Hash(original)!=S(f,"baseHash"))throw new Exception("Original reconstruction failed");}else throw new Exception("Unrecognized game file; no files modified: "+target);
      }else if(S(f,"kind")=="hook"){
       if(current!=null)original=Encoding.UTF8.GetBytes(Strip(Encoding.UTF8.GetString(current),f));
      }else if(f.ContainsKey("legacyHashes")&&Arr(f["legacyHashes"]).Contains(hash))original=null;
      string backup=Path.Combine(home,"backups",Guid.NewGuid().ToString("N"));if(original!=null)Write(backup,original);
      rec=new Dictionary<string,object>{{"target",target},{"backup",backup},{"originalExists",original!=null},{"lastHash",hash}};
     }
     byte[] baseline=Convert.ToBoolean(rec["originalExists"])?File.ReadAllBytes(S(rec,"backup")):null;byte[] desired=baseline;
     if(active){
      if(f.ContainsKey("variants") && S(f,"kind")!="patch")foreach(var v in Arr(f["variants"]).Select(Obj))if(Arr(v["components"]).All(x=>sel.Contains(Convert.ToString(x)))){var resolved=new Dictionary<string,object>(f);foreach(var kv in v)if(kv.Key!="components")resolved[kv.Key]=kv.Value;f.Clear();foreach(var kv in resolved)f[kv.Key]=kv.Value;break;}
      string kind=S(f,"kind"),expected=S(f,"hash");if(kind=="file")desired=p.Blob(S(f,"blob"));else if(kind=="derive"){
       byte[] source=File.ReadAllBytes(Safe(dcs,S(f,"source")));if(Hash(source)!=S(f,"sourceHash"))throw new Exception("Native cockpit version mismatch");desired=p.Delta(source,f["ops"]);
      }else if(kind=="patch"){
       if(baseline==null||Hash(baseline)!=S(f,"baseHash"))throw new Exception("Backup version mismatch: "+target);object ops=f["ops"];
       if(f.ContainsKey("variants"))foreach(var v in Arr(f["variants"]).Select(Obj))if(Arr(v["components"]).All(x=>sel.Contains(Convert.ToString(x)))){ops=v["ops"];expected=S(v,"hash");break;}
       desired=p.Delta(baseline,ops);
      }else if(kind=="hook"){
       string t=baseline==null?"":Encoding.UTF8.GetString(baseline);string block=S(f,"start")+"\r\n"+S(f,"content")+"\r\n"+S(f,"end")+"\r\n";string anchor=S(f,"anchor");
       if(anchor.Length>0){int at=t.IndexOf(anchor,StringComparison.Ordinal);if(at<0)throw new Exception("Mission scripting anchor missing");at+=anchor.Length;t=t.Insert(at,"\r\n"+block);}else t+=(t.Length>0&&!t.EndsWith("\n")?"\r\n":"")+block;
       desired=Encoding.UTF8.GetBytes(t);expected="";
      }else throw new Exception("Unknown file operation");
      if(expected.Length>0&&Hash(desired)!=expected)throw new Exception("Payload output hash mismatch: "+target);
      rec["lastHash"]=Hash(desired);next[key]=rec;
     }
     string want=desired==null?"":Hash(desired);if(want==hash)continue;
     int n=actions.Count;string old=Path.Combine(txn,n+".old"),fresh=Path.Combine(txn,n+".new");if(current!=null)File.WriteAllBytes(old,current);if(desired!=null)File.WriteAllBytes(fresh,desired);
     actions.Add(new Dictionary<string,object>{{"target",target},{"old",old},{"new",fresh},{"oldExists",current!=null},{"newExists",desired!=null}});log("Prepared "+S(f,"path"));
    }
    foreach(var key in records.Keys.Where(k=>!seen.Contains(k))){
     bool game=key.StartsWith("dcs:",StringComparison.OrdinalIgnoreCase);
     if(!game&&!key.StartsWith("sg:",StringComparison.OrdinalIgnoreCase))throw new Exception("Invalid installed record");
     string target=Safe(game?dcs:sg,key.Substring(game?4:3));var record=Obj(records[key]);
     if(!string.Equals(target,S(record,"target"),StringComparison.OrdinalIgnoreCase))throw new Exception("Unexpected installed target");
     if(!File.Exists(target)||FH(target)!=S(record,"lastHash"))throw new Exception("Installed file changed: "+target);
     int n=actions.Count;string old=Path.Combine(txn,n+".old"),fresh=Path.Combine(txn,n+".new");
     File.Copy(target,old);bool restore=Convert.ToBoolean(record["originalExists"]);
     if(restore){string backup=Safe(Path.Combine(home,"backups"),Path.GetFileName(S(record,"backup")));File.Copy(backup,fresh);}
     actions.Add(new Dictionary<string,object>{{"target",target},{"old",old},{"new",fresh},{"oldExists",true},{"newExists",restore}});
    }

    string oldState=Path.Combine(txn,"state.old");if(File.Exists(statePath))File.Copy(statePath,oldState);
    var j=new Dictionary<string,object>{{"actions",actions},{"state",statePath},{"oldState",oldState},{"stateExisted",File.Exists(statePath)}};Json(journal,j);
    try{foreach(var a in actions){string target=S(a,"target");if(Convert.ToBoolean(a["newExists"]))Write(target,File.ReadAllBytes(S(a,"new")));else if(File.Exists(target))File.Delete(target);
#if TEST
     if(Environment.GetEnvironmentVariable("MIGTABLET_TEST_FAIL")=="1")throw new Exception("Injected transaction failure");
#endif
    }
     Json(statePath,new{version=S(p.M,"version"),dcs=dcs,sg=sg,components=sel.ToArray(),records=next});File.Delete(journal);
    }catch{Restore(j);File.Delete(journal);throw;}
    log("Complete. "+sel.Count+" components installed. Original backups retained in "+home);
   }finally{if(!File.Exists(journal)){foreach(var f in Directory.GetFiles(txn))File.Delete(f);Directory.Delete(txn);}}
  }
 }
 static void Restore(Dictionary<string,object> j){foreach(var a in Arr(j["actions"]).Select(Obj).Reverse()){string target=S(a,"target");if(Convert.ToBoolean(a["oldExists"]))Write(target,File.ReadAllBytes(S(a,"old")));else if(File.Exists(target))File.Delete(target);}if(Convert.ToBoolean(j["stateExisted"]))Write(S(j,"state"),File.ReadAllBytes(S(j,"oldState")));else if(File.Exists(S(j,"state")))File.Delete(S(j,"state"));}
 [STAThread]static int Main(string[] args){try{
  string exe=Application.ExecutablePath;Func<string,string,string> arg=(name,def)=>{int i=Array.IndexOf(args,name);return i>=0&&i+1<args.Length?args[i+1]:def;};string pack=arg("--package",exe);Updates=arg("--updates",Path.Combine(Path.GetDirectoryName(exe),"update"));
  if(args.Contains("--recover")){string d=Path.GetFullPath(arg("--dcs","")),sg=arg("--sg","");string j=Safe(sg,"MiGTabletManager/"+Hash(Encoding.UTF8.GetBytes(d.ToLowerInvariant())).Substring(0,16)+"/transaction.json");Restore(Read(j));File.Delete(j);return 0;}
  if(args.Any(a=>a=="--apply"||a=="--install-selected"||a=="--uninstall-selected")){
   var mode=args.Contains("--install-selected")?SelectionMode.Install:args.Contains("--uninstall-selected")?SelectionMode.Uninstall:SelectionMode.Replace;
   Apply(pack,arg("--dcs",""),arg("--sg",""),arg("--components",""),Console.WriteLine,mode);return 0;
  }
  Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);if(args.Contains("--preview")){using(var w=new Window(pack)){w.Show();Application.DoEvents();using(var b=new Bitmap(w.Width,w.Height)){w.DrawToBitmap(b,new Rectangle(0,0,w.Width,w.Height));b.Save(arg("--preview","preview.png"));}w.Close();}return 0;}Application.Run(new Window(pack));return 0;
 }catch(Exception e){if(args.Length>0)Console.Error.WriteLine(e.Message);else MessageBox.Show(e.Message,"MiGTablet",MessageBoxButtons.OK,MessageBoxIcon.Error);return 1;}}
 sealed class Window:Form{
  TextBox dcs=new TextBox(),sg=new TextBox(),status=new TextBox();CheckedListBox list=new CheckedListBox();Button apply=new Button(),remove=new Button();string pack;Dictionary<string,object>[] comps;Dictionary<string,object>[] catalogComponents;Dictionary<string,object>[] catalogFiles;Action refresh;
  readonly string settings=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"MiGTablet","installer-paths-v22.json");
  public Window(string p){pack=p;Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);Text="MiGTablet | Version 1.0.2 Beta";ClientSize=new Size(860,700);MinimumSize=Size;BackColor=Color.FromArgb(237,242,248);Font=new Font("Segoe UI",10);
   var title=new Label{Text="MiGTablet",Font=new Font("Segoe UI",28,FontStyle.Bold),ForeColor=Color.White,BackColor=Color.FromArgb(23,42,63),Bounds=new Rectangle(0,0,860,90),Padding=new Padding(25,15,0,0)};Controls.Add(title);
   FolderRow("DCS World",dcs,110);FolderRow("Saved Games / DCS",sg,155);
   if(File.Exists(settings)){var paths=Read(settings);dcs.Text=S(paths,"dcs");sg.Text=S(paths,"sg");}
   using(var z=new Pack(pack,Home(dcs.Text,sg.Text))){catalogComponents=Arr(z.M["components"]).Select(Obj).ToArray();comps=VisibleFeatures(catalogComponents.Where(c=>z.Offered.Contains(S(c,"id"))).ToArray());catalogFiles=Arr(z.M["files"]).Select(Obj).ToArray();}list.Bounds=new Rectangle(25,200,810,224);list.CheckOnClick=true;list.Font=new Font("Segoe UI",12);foreach(var c in comps)list.Items.Add(S(c,"name"),false);Controls.Add(list);
   FormClosed+=(sender,ev)=>{if(File.Exists(Path.Combine(dcs.Text,"autoupdate.cfg"))&&Directory.Exists(sg.Text)){Directory.CreateDirectory(Path.GetDirectoryName(settings));Json(settings,new Dictionary<string,object>{{"dcs",dcs.Text},{"sg",sg.Text}});}};
   var detail=new Label{Text="Highlight a pack to manage it individually.",Bounds=new Rectangle(25,429,810,30)};Controls.Add(detail);list.SelectedIndexChanged+=(s,e)=>{if(list.SelectedIndex>=0)detail.Text=S(comps[list.SelectedIndex],"description");};
   refresh=()=>{try{
    var home=Home(dcs.Text,sg.Text);
    if(home==null){SetAllChecks(list,false);return;}
    var statePath=Path.Combine(home,"state.json");
    if(!File.Exists(statePath)){SetAllChecks(list,false);return;}
    var installed=InstalledComponents(Read(statePath),catalogComponents,catalogFiles);
    for(int i=0;i<comps.Length;i++)list.SetItemChecked(i,FeatureInstalled(S(comps[i],"id"),installed));
   }catch{}};Shown+=(s,e)=>refresh();dcs.TextChanged+=(s,e)=>refresh();sg.TextChanged+=(s,e)=>refresh();
   status.Bounds=new Rectangle(25,459,810,101);status.Multiline=true;status.ReadOnly=true;status.ScrollBars=ScrollBars.Vertical;status.Text="Highlight a pack to install or uninstall it. Select all checks every item without installing. Apply selection installs the checked features.\r\nEvery pack is included in this setup. Newer update ZIPs can go in an update folder beside this EXE (then click Refresh updates). Close DCS before applying changes.";Controls.Add(status);
   apply.Text="Apply selection";apply.Bounds=new Rectangle(575,585,260,42);apply.Click+=(s,e)=>Run(SelectionMode.Replace,false);Controls.Add(apply);remove.Text="Uninstall all / restore";remove.Bounds=new Rectangle(25,640,250,38);remove.Click+=(s,e)=>Run(SelectionMode.Replace,true);Controls.Add(remove);
   var installOne=new Button{Text="Install selected feature",Bounds=new Rectangle(305,640,250,38),Enabled=false};
   var removeOne=new Button{Text="Uninstall selected feature",Bounds=new Rectangle(585,640,250,38),Enabled=false};
   installOne.Click+=(s,e)=>Run(SelectionMode.Install,false);
   removeOne.Click+=(s,e)=>Run(SelectionMode.Uninstall,false);
   list.SelectedIndexChanged+=(s,e)=>installOne.Enabled=removeOne.Enabled=list.SelectedIndex>=0;
   Controls.Add(installOne);Controls.Add(removeOne);
   var reload=new Button{Text="Refresh updates",Bounds=new Rectangle(25,585,170,42)};
   reload.Click+=(sender,ev)=>{try{
    var selectedIds=new HashSet<string>(list.CheckedIndices.Cast<int>().Select(i=>S(comps[i],"id")));
    using(var z=new Pack(pack,Home(dcs.Text,sg.Text))){catalogComponents=Arr(z.M["components"]).Select(Obj).ToArray();comps=VisibleFeatures(catalogComponents.Where(c=>z.Offered.Contains(S(c,"id"))).ToArray());catalogFiles=Arr(z.M["files"]).Select(Obj).ToArray();list.Items.Clear();foreach(var c in comps)list.Items.Add(S(c,"name"),selectedIds.Contains(S(c,"id")));status.Text=z.Summary()+"\r\nSelect a row or apply the full checklist.";}
    refresh();
   }catch(Exception err){MessageBox.Show(err.Message,"MiGTablet update");}};Controls.Add(reload);
   var all=new Button{Text="Select all",Bounds=new Rectangle(205,585,170,42)};all.Click+=(sender,ev)=>SetAllChecks(list,true);Controls.Add(all);
   var clear=new Button{Text="Clear all",Bounds=new Rectangle(385,585,170,42)};clear.Click+=(sender,ev)=>SetAllChecks(list,false);Controls.Add(clear);
  }
  void FolderRow(string text,TextBox box,int y){Controls.Add(new Label{Text=text,Bounds=new Rectangle(25,y+4,180,25)});box.Bounds=new Rectangle(210,y,523,28);Controls.Add(box);
   var clear=new Button{Text="×",AccessibleName="Clear "+text,Bounds=new Rectangle(738,y,32,28)};
   clear.Click+=(sender,ev)=>{
    box.Clear();
    Directory.CreateDirectory(Path.GetDirectoryName(settings));
    Json(settings,new Dictionary<string,object>{{"dcs",dcs.Text},{"sg",sg.Text}});
    box.Focus();
   };
   Controls.Add(clear);var b=new Button{Text="…",Bounds=new Rectangle(780,y,55,28)};b.Click+=(s,e)=>{using(var f=new FolderBrowserDialog())if(f.ShowDialog()==DialogResult.OK)box.Text=f.SelectedPath;};Controls.Add(b);}
  async void Run(SelectionMode mode,bool uninstallAll){
   string ids;
   if(uninstallAll){
    if(MessageBox.Show("Restore original files and remove all managed MiGTablet components?","MiGTablet",MessageBoxButtons.YesNo)!=DialogResult.Yes)return;
    ids="";
   }else if(mode==SelectionMode.Replace){
    ids=string.Join(",",list.CheckedIndices.Cast<int>().Select(i=>S(comps[i],"id")));
   }else{
    if(list.SelectedIndex<0)return;
    var feature=comps[list.SelectedIndex];
    if(mode==SelectionMode.Uninstall&&MessageBox.Show("Uninstall "+S(feature,"name")+"?","MiGTablet",MessageBoxButtons.YesNo)!=DialogResult.Yes)return;
    ids=S(feature,"id");
   }
   string d=dcs.Text,g=sg.Text;
   Enabled=false;
   try{
    await System.Threading.Tasks.Task.Run(()=>Apply(pack,d,g,ids,t=>BeginInvoke((Action)(()=>status.Text=t)),mode));
    Directory.CreateDirectory(Path.GetDirectoryName(settings));Json(settings,new Dictionary<string,object>{{"dcs",d},{"sg",g}});
    refresh();
    status.Text="Completed successfully. Restart DCS to load the installed components.";
   }catch(Exception e){
    status.Text=e.Message;MessageBox.Show(e.Message,"MiGTablet",MessageBoxButtons.OK,MessageBoxIcon.Error);
   }finally{Enabled=true;}
  }
 }
}
