using System;
using System.IO;
using System.Drawing.Drawing2D;
using Microsoft.Win32;
using System.Drawing;
using System.Text;
using System.Windows.Forms;
using System.Reflection;
using System.Diagnostics;
using System.Threading;
[assembly:AssemblyCompany("@bekirand")]
[assembly:AssemblyCopyright("Copyright (c) 2026 @bekirand")]
[assembly:AssemblyInformationalVersion("1.1.0")]
[assembly:AssemblyProduct("Workspace Desktop")]
[assembly:AssemblyTitle("Workspace Desktop")]
[assembly:AssemblyDescription("Workspace Desktop per-user setup")]
[assembly:AssemblyVersion("1.1.0.0")]
class Setup : Form {
 const string brand="Workspace Desktop";
 static readonly string release=((AssemblyInformationalVersionAttribute)Attribute.GetCustomAttribute(typeof(Setup).Assembly,typeof(AssemblyInformationalVersionAttribute))).InformationalVersion;
 Label heading,intro,details;
 ComboBox language;
 ActionButton save,repair,diagnose;
 string plan="install",previous="";
 bool resume;
 static readonly string[] modes={"auto","ru","en"};
 [System.Runtime.InteropServices.DllImport("kernel32.dll")]
 static extern ushort GetUserDefaultUILanguage();
 static bool IsRussian(string mode){
  return mode=="ru" || (mode=="auto" && (GetUserDefaultUILanguage() & 0x3ff)==0x19);
 }
 static string ReadMode(string dir){
  try{
   string value=File.ReadAllText(Path.Combine(dir,"Language.txt")).Trim();
   if(Array.IndexOf(modes,value)>=0)return value;
  }catch(IOException){}catch(UnauthorizedAccessException){}
  return "auto";
 }
 static string AppFolder(){
#if LAB
  return Path.Combine(Environment.GetEnvironmentVariable("WDTest"),"WorkspaceDesktop");
#else
  return Path.Combine(path(Environment.SpecialFolder.LocalApplicationData),"WorkspaceDesktop");
#endif
 }
 ActionButton go,cancel;
 CheckBox pin,gitGuard;
 bool busy,remove;
 string app,storage=WorkspacePath();
 ActionButton browse;
 static string[] files={"LICENSE","Install.ps1","WorkspaceDesktop.ps1","Places.ps1","Language.ps1","Upgrade.ps1","GitGuard.ps1","GitGuard8.dll","GitInspect.exe","WorkspaceLauncher.exe"};
 static string path(Environment.SpecialFolder f){return Environment.GetFolderPath(f);}
 static string Run(bool uninstall,bool quick,string mode,bool languageOnly,string operation,Action<string[]> progress=null,string guard="keep",string storage=null,Action<string> readStorage=null){
  string tmp=Path.Combine(Path.GetTempPath(),"WorkspaceSetup-"+Guid.NewGuid().ToString("N"));
  Directory.CreateDirectory(tmp);
  try{
   string selection=Path.Combine(tmp,"selection.txt");
   if(storage!=null)File.WriteAllText(selection,storage);
   foreach(string file in files){
    using(var input=Assembly.GetExecutingAssembly().GetManifestResourceStream(file))
    using(var output=new FileStream(Path.Combine(tmp,file),FileMode.CreateNew,FileAccess.Write)){input.CopyTo(output);}
   }
   var start=new ProcessStartInfo(Path.Combine(path(Environment.SpecialFolder.System),@"WindowsPowerShell\v1.0\powershell.exe"),
   "-NoProfile -NoLogo -STA -NonInteractive -ExecutionPolicy RemoteSigned -File \""+Path.Combine(tmp,"Install.ps1")+"\""+(uninstall?" -Remove":"")+(quick?" -Pin":"")+" -Language "+mode+(languageOnly?" -LanguageOnly":"")+" -Operation "+operation+" -GitGuard "+guard);
   if(!File.Exists(start.FileName))throw new FileNotFoundException(IsRussian(mode)?"Для установки нужен Windows PowerShell 5.1.":"Setup requires Windows PowerShell 5.1.");
   start.WorkingDirectory=tmp;start.UseShellExecute=false;start.CreateNoWindow=true;
   using(var p=Process.Start(start)){
    string stages=Path.Combine(tmp,"steps.txt");
    int last=0;
    do{
     bool exited=p.WaitForExit(110);
     if(progress!=null && File.Exists(stages)){
      try{
       string[] list=File.ReadAllLines(stages);
       if(list.Length>last){last=list.Length;progress(list);}
      }catch(IOException){}
     }
     if(exited)break;
    }while(true);
    string log=Path.Combine(tmp,"result.txt");
    string result=File.Exists(log)?File.ReadAllText(log):IsRussian(mode)?"Не удалось выполнить локальный установщик. Проверьте доступность Windows PowerShell 5.1 и ограничения политик.":"Could not run setup. Check Windows PowerShell 5.1 and your script execution policy.";
    if(p.ExitCode!=0 || !File.Exists(log))throw new Exception(result);
    if(readStorage!=null)readStorage(File.ReadAllText(selection));
    return result;
   }
  }finally{
   try{File.Delete(Path.Combine(tmp,"selection.txt"));foreach(var file in files)File.Delete(Path.Combine(tmp,file));File.Delete(Path.Combine(tmp,"result.txt"));File.Delete(Path.Combine(tmp,"steps.txt"));Directory.Delete(tmp,false);}catch{}
  }
 }
 static Color Hex(string code){return ColorTranslator.FromHtml("#"+code);}
 static bool Dark(){
#if LAB
  string theme=Environment.GetEnvironmentVariable("WDTheme");
  if(theme!=null)return theme=="dark";
#endif
  try{return (int)Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize","AppsUseLightTheme",1)==0;}catch{return false;}
 }
 [System.Runtime.InteropServices.DllImport("dwmapi.dll")]
 static extern int DwmSetWindowAttribute(IntPtr handle,int attr,ref int value,int size);
 bool dark=Dark();
 Color paper,ink,muted,edge,accent,tint,soft;
 ToolTip hint=new ToolTip();
 Label route,ready;
 Panel body,footer,stage;
 ActionButton back,copy,again,open;
 Label title,phase;
 TextBox output;
 Label[] rows=new Label[7];
 Panel track,bar;
 string[] latest=new string[0];
 bool diagnostic;
 static Font Face(float px,bool bold=false){return new Font(bold?"Segoe UI Semibold":"Segoe UI",px,FontStyle.Regular,GraphicsUnit.Pixel);}
 static GraphicsPath Round(Rectangle r,int n){
  var g=new GraphicsPath();
  g.AddArc(r.Left,r.Top,n,n,180,90);g.AddArc(r.Right-n,r.Top,n,n,270,90);
  g.AddArc(r.Right-n,r.Bottom-n,n,n,0,90);g.AddArc(r.Left,r.Bottom-n,n,n,90,90);
  g.CloseFigure();return g;
 }
 class ActionButton:Button{
  public bool Primary,Quiet;
  public Setup Host;
  bool hot,down;
  protected override void OnMouseEnter(EventArgs e){base.OnMouseEnter(e);hot=true;Invalidate();}
  protected override void OnMouseLeave(EventArgs e){base.OnMouseLeave(e);hot=down=false;Invalidate();}
  protected override void OnMouseDown(MouseEventArgs e){base.OnMouseDown(e);down=true;Invalidate();}
  protected override void OnMouseUp(MouseEventArgs e){base.OnMouseUp(e);down=false;Invalidate();}
  protected override void OnPaint(PaintEventArgs e){
   var g=e.Graphics;g.Clear(Parent.BackColor);g.SmoothingMode=SmoothingMode.AntiAlias;
   var r=new Rectangle(1,1,Width-3,Height-3);
   Color fill=Primary?Host.accent:Quiet?Parent.BackColor:Host.paper;
   if(hot)fill=Primary?ControlPaint.Dark(fill,down?.22f:.08f):Host.tint;
   Color text=Primary?Color.White:Quiet?Host.accent:Host.ink;
   if(Primary && Host.dark)text=Hex("071E30");
   if(SystemInformation.HighContrast){fill=Primary?SystemColors.Highlight:SystemColors.Control;text=Primary?SystemColors.HighlightText:SystemColors.ControlText;}
   using(var shape=Round(r,12))
   using(var brush=new SolidBrush(fill))
   using(var border=new Pen(Primary || Quiet?fill:Host.edge)){
    g.FillPath(brush,shape);g.DrawPath(border,shape);
   }
   TextRenderer.DrawText(g,Text,Font,r,text,TextFormatFlags.NoPrefix|TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.SingleLine);
   if(Focused && ShowFocusCues)ControlPaint.DrawFocusRectangle(g,Rectangle.Inflate(r,-4,-4),text,fill);
  }
 }
 ActionButton ButtonAt(Control parent,int x,int y,int width,bool primary,EventHandler click){
  var b=new ActionButton{Host=this,Primary=primary,Font=Face(14,true),FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand};
  b.SetBounds(x,y,width,40);b.Click+=click;parent.Controls.Add(b);return b;
 }
 Label Caption(Control parent,int x,int y,int width,int h,int px,bool bold,Color color){
  var l=new Label{UseMnemonic=false,ForeColor=color,Font=Face(px,bold),AutoEllipsis=true,BackColor=Color.Transparent};
  l.SetBounds(x,y,width,h);parent.Controls.Add(l);return l;
 }
 static string WorkspacePath(){
#if LAB
  return Path.Combine(Environment.GetEnvironmentVariable("WDTest"),"workspace");
#else
  return Path.Combine(path(Environment.SpecialFolder.UserProfile),"workspace");
#endif
 }
 void Colors(){
  paper=Hex(dark?"131F30":"FFFFFF");ink=Hex(dark?"F2F7FC":"132640");
  muted=Hex(dark?"B8CBDF":"425974");edge=Hex(dark?"415670":"CCD8E6");
  accent=Hex(dark?"74DECF":"1263C9");tint=Hex(dark?"203750":"EAF3FF");soft=Hex(dark?"101B2A":"F5F8FC");
  if(SystemInformation.HighContrast){paper=soft=tint=SystemColors.Window;ink=muted=accent=SystemColors.WindowText;edge=ink;}
 }
 [System.Runtime.InteropServices.DllImport("user32.dll",CharSet=System.Runtime.InteropServices.CharSet.Unicode)]
 static extern uint PrivateExtractIcons(string file,int index,int width,int height,out IntPtr icon,out uint id,uint count,uint flags);
 [System.Runtime.InteropServices.DllImport("user32.dll")]
 static extern bool DestroyIcon(IntPtr icon);
 Icon mark;
 void LoadMark(){
  IntPtr handle;uint id;
  try{
   if(PrivateExtractIcons(Assembly.GetExecutingAssembly().Location,0,96,96,out handle,out id,1,0)==1 && handle!=IntPtr.Zero){
    try{mark=(Icon)Icon.FromHandle(handle).Clone();}finally{DestroyIcon(handle);}
   }
  }catch(EntryPointNotFoundException){}
 }
 void DrawHeader(object sender,PaintEventArgs e){
  var g=e.Graphics;
  using(var bg=new LinearGradientBrush(new Rectangle(0,0,652,104),Hex("0A1930"),Hex("163961"),12f))g.FillRectangle(bg,0,0,652,104);
  g.SmoothingMode=SmoothingMode.AntiAlias;
  using(var pen=new Pen(Color.FromArgb(30,139,200,246),1)){
   for(int i=280;i<900;i+=24){g.DrawLine(pen,i,0,i-123,104);g.DrawLine(pen,i-110,0,i+13,104);}
  }
  g.DrawIcon(mark??Icon,new Rectangle(24,14,76,76));
  using(var f=Face(25,true))TextRenderer.DrawText(g,brand,f,new Point(106,20),Color.White,TextFormatFlags.NoPrefix);
  using(var f=Face(14))TextRenderer.DrawText(g,"v"+release+"    /    @bekirand",f,new Point(108,58),Hex("86E9D7"),TextFormatFlags.NoPrefix);
 }
 Setup(){
  app=AppFolder();
  resume=File.Exists(Path.Combine(app,"Disabled-WD1.json"));
  remove=File.Exists(Path.Combine(app,"Installed-WD1.json"));
  if(Directory.Exists(app)){
   try{
    string[] info=Run(false,false,ReadMode(app),false,"inspect",readStorage:value=>storage=value).Split('|');
    plan=info[0];previous=info[1];
   }catch{plan="unknown";}
  }
  remove=remove && plan=="same";

  Colors();DoubleBuffered=true;
  AutoScaleMode=AutoScaleMode.None;
  Font=Face(14);Text=brand;StartPosition=FormStartPosition.CenterScreen;
  FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;
  ClientSize=new Size(652,480);BackColor=paper;
  Icon=Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location);
  LoadMark();
  var header=new Panel{Bounds=new Rectangle(0,0,652,104)};
  header.Paint+=DrawHeader;Controls.Add(header);
  language=new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList,FlatStyle=FlatStyle.Flat,Font=Face(14),BackColor=Hex("16365A"),ForeColor=Color.White};
  language.SetBounds(466,38,154,30);
  language.BackColor=Color.White;language.ForeColor=Hex("122C48");
  language.Items.AddRange(new object[]{"Auto (Windows)","Русский","English"});
  language.SelectedIndex=Array.IndexOf(modes,ReadMode(app));
  header.Controls.Add(language);
  language.DrawMode=DrawMode.OwnerDrawFixed;language.ItemHeight=23;
  language.DrawItem+=(s,e)=>{
   if(e.Index<0)return;
   if((e.State & DrawItemState.ComboBoxEdit)!=0){
    e.Graphics.FillRectangle(Brushes.White,e.Bounds);
    var box=e.Bounds;box.X+=5;
    TextRenderer.DrawText(e.Graphics,language.Items[e.Index].ToString(),e.Font,box,Hex("102945"),TextFormatFlags.VerticalCenter|TextFormatFlags.SingleLine);
    if(language.Focused)ControlPaint.DrawFocusRectangle(e.Graphics,e.Bounds);
    return;
   }
   e.DrawBackground();
   var area=e.Bounds;area.X+=5;
   TextRenderer.DrawText(e.Graphics,language.Items[e.Index].ToString(),e.Font,area,e.ForeColor,TextFormatFlags.VerticalCenter|TextFormatFlags.SingleLine);
   e.DrawFocusRectangle();
  };
  body=new Panel{Bounds=new Rectangle(0,104,652,376),BackColor=paper};
  Controls.Add(body);
  heading=Caption(body,28,18,596,39,25,true,ink);
  intro=Caption(body,30,61,594,52,15,false,muted);
  route=Caption(body,32,118,588,44,15,true,ink);
  route.BackColor=tint;route.TextAlign=ContentAlignment.MiddleLeft;route.Padding=new Padding(41,0,10,0);
  route.Paint+=(s,e)=>{
   var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;
   using(var p=new Pen(accent,1.8f)){p.LineJoin=LineJoin.Round;
    g.DrawPolygon(p,new Point[]{new Point(14,15),new Point(21,15),new Point(24,18),new Point(32,18),new Point(32,29),new Point(14,29)});
    g.DrawLine(p,14,20,32,20);}
  };
  browse=ButtonAt(body,496,120,124,false,ChooseStorage);
  pin=new CheckBox{Checked=true,ForeColor=ink,Font=Face(14),Bounds=new Rectangle(33,171,582,30)};
  body.Controls.Add(pin);
  gitGuard=new CheckBox{Checked=File.Exists(Path.Combine(app,"GitGuard.txt")),ForeColor=ink,Font=Face(14),Bounds=new Rectangle(33,166,584,28)};
  body.Controls.Add(gitGuard);
  details=Caption(body,30,207,594,81,14,false,muted);
  footer=new Panel{Bounds=new Rectangle(0,296,652,80),BackColor=soft};
  footer.Paint+=(s,e)=>{using(var p=new Pen(edge))e.Graphics.DrawLine(p,0,0,652,0);};body.Controls.Add(footer);
  diagnose=ButtonAt(footer,19,20,142,false,Begin);diagnose.Quiet=true;
  repair=ButtonAt(body,30,244,154,false,Begin);
  go=ButtonAt(footer,466,20,156,true,Begin);
  save=ButtonAt(footer,443,20,179,true,Begin);
  cancel=ButtonAt(footer,344,20,112,false,(s,e)=>Close());

  stage=new Panel{BackColor=paper,Bounds=body.Bounds,Visible=false};
  Controls.Add(stage);
  ready=Caption(stage,32,220,588,46,15,true,ink);
  ready.BackColor=tint;ready.TextAlign=ContentAlignment.MiddleLeft;ready.Padding=new Padding(12,0,10,0);
  title=Caption(stage,28,18,596,40,25,true,ink);
  phase=Caption(stage,30,66,590,46,15,false,muted);
  track=new Panel{Bounds=new Rectangle(32,124,588,5),BackColor=tint};
  bar=new Panel{Height=5,Width=0,BackColor=accent};track.Controls.Add(bar);stage.Controls.Add(track);
  for(int i=0;i<rows.Length;i++)rows[i]=Caption(stage,32,59+24*i,590,24,14,true,ink);
  output=new TextBox{ReadOnly=true,Multiline=true,ScrollBars=ScrollBars.Vertical,BorderStyle=BorderStyle.None,ForeColor=muted,BackColor=paper,Font=Face(14)};
  stage.Controls.Add(output);
  copy=ButtonAt(stage,26,318,173,false,CopyReport);
  again=ButtonAt(stage,207,318,224,false,(s,e)=>Begin(diagnose,e));
  back=ButtonAt(stage,465,318,156,false,(s,e)=>{if(finished)Close();else Home();});
  open=ButtonAt(stage,388,318,234,true,OpenWorkspace);
  language.SelectionChangeCommitted+=(s,e)=>Localize();
  Localize();Home();
  Shown+=(s,e)=>{if(save.Visible)save.Focus();else if(go.Visible)go.Focus();else cancel.Focus();};
  FormClosing+=(s,e)=>{if(busy)e.Cancel=true;};
  Shown+=(s,e)=>{try{int value=dark?1:0;DwmSetWindowAttribute(Handle,20,ref value,4);}catch{}};
  Disposed+=(s,e)=>{hint.Dispose();if(mark!=null)mark.Dispose();};
 }
 bool finished;
 string moveTarget;
 void ChooseStorage(object sender,EventArgs e){
  using(var picker=new FolderBrowserDialog()){
   picker.Description=Ru?"Выберите или создайте папку для хранения оригиналов проектов.":"Choose or create a folder for the original project folders.";
   if(remove)picker.Description=Ru?"Выберите родительскую папку. Далее укажите имя нового хранилища.":"Choose a parent folder. Next, name the new storage folder.";
   picker.SelectedPath=Directory.Exists(storage)?storage:Path.GetDirectoryName(storage);
   if(picker.ShowDialog(this)!=DialogResult.OK)return;
   if(remove){
    string name=Microsoft.VisualBasic.Interaction.InputBox(Ru?"Имя новой папки для оригиналов проектов":"New folder name for your original projects",brand,Path.GetFileName(storage));
    if(name.Length==0)return;
    if(name.Trim()!=name || name.EndsWith(".") || name.IndexOfAny(Path.GetInvalidFileNameChars())>=0){
     MessageBox.Show(this,Ru?"Укажите допустимое имя папки.":"Enter a valid folder name.",brand);return;
    }
    string dest=Path.Combine(picker.SelectedPath,name);
    if(Directory.Exists(dest)||File.Exists(dest)){
     MessageBox.Show(this,Ru?"Путь занят. Выберите новое имя.":"That path exists. Choose a new name.",brand);return;
    }
    string warning=Ru?"Закройте проекты, окна истории и приостановите синхронизацию. Не меняйте файлы до завершения переноса.\n\nСтарый путь останется скрытой ссылкой. При смене диска исходная папка сохранится как резервная копия. Потребуется место для всех файлов. Новая копия доступна вам, администраторам и системе. Особые разрешения не переносятся.\n\nПеренести хранилище?":"Close projects and history windows and pause sync. Do not edit files until the move finishes.\n\nThe old path will remain a hidden junction. Moving across drives keeps the original as a backup and requires space for a full copy. Access is limited to you, administrators and SYSTEM. Custom permissions are not copied.\n\nMove storage?";
    if(MessageBox.Show(this,storage+"\n→ "+dest+"\n\n"+warning,brand,MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes)return;
    moveTarget=dest;Begin(browse,EventArgs.Empty);return;
   }
   storage=picker.SelectedPath;
   route.Text=storage;
   hint.SetToolTip(route,storage);
  }
 }
 void Home(){
  stage.Hide();body.Show();language.Enabled=plan!="recover" && plan!="continue";
  CancelButton=cancel;AcceptButton=remove?save:go.Visible?go:null;
 }
 void Localize(){
  bool ru=IsRussian(modes[language.SelectedIndex]);
  language.Items[0]=ru?"Авто (Windows)":"Auto (Windows)";
  language.AccessibleName=ru?"Язык":"Language";
  diagnose.Text=ru?"Диагностика":"Run diagnostics";
  repair.Text=ru?"Восстановить":"Repair";
  details.Text="";
  bool install=plan=="install";
  pin.Visible=install;
  browse.Visible=install || remove;
  browse.Text=ru?"Обзор…":"Browse…";
  if(remove)browse.Text=ru?"Перенести…":"Move…";
  route.Width=browse.Visible?452:588;
  route.Text=storage;
  hint.SetToolTip(route,route.Text);
  go.Visible=plan!="unknown" && plan!="newer";
  go.Primary=!remove;
  go.Invalidate();
  go.SetBounds(remove?176:466,20,remove?138:156,40);
  cancel.Left=remove?322:344;
  save.Visible=remove;
  repair.Visible=plan=="same";
  if(plan=="finishmove"){
   heading.Text=ru?"Завершить перенос?":"Finish moving storage?";
   intro.Text=ru?"Перенос прервался. Закройте проекты и подключите оба диска. Нажмите «Продолжить», чтобы восстановить привязки.":"The move was interrupted. Close projects and connect both drives. Choose Continue to restore links.";
   go.Text=ru?"Продолжить":"Continue";
  }else if(plan=="update" || plan=="repair"){
   bool fix=plan=="repair";
   heading.Text=fix?(ru?"Восстановить файлы?":"Repair installation?"):(ru?"Доступно обновление":"Update available");
   intro.Text=fix?(ru?"Файлы программы изменены или отсутствуют. Установщик сохранит копию и заменит их файлами этой версии.":"Program files are missing or modified. Setup will back them up and restore this version."):
    (ru?"Установлено ":"Installed ")+previous+"   →   "+release+Environment.NewLine+
    (resume?(ru?"Интеграция останется отключённой.":"Integration will stay disabled."):(ru?"Обработчик будет перезапущен.":"The watcher will restart."));
   details.Text=ru?"Закройте окна истории. Установщик сохранит резервную копию программы и настроек. При ошибке изменения будут отменены. Папки проектов не копируются.":"Close any history windows. Setup will back up the program and settings and roll back on failure. Project folders are not copied.";
   go.Text=fix?repair.Text:(ru?"Обновить":"Update");
  }else if(plan=="continue"){
   heading.Text=ru?"Завершить установку?":"Finish interrupted setup?";
   intro.Text=ru?"Установка прервалась. Продолжим с выбранным хранилищем и прежними настройками. Папки проектов останутся на месте.":"Setup stopped before it finished. Continue with the saved storage folder and settings. Your projects will stay in place.";
   go.Text=ru?"Продолжить":"Continue";
  }else if(plan=="recover"){
   heading.Text=ru?"Обновление прервано":"Update interrupted";
   intro.Text=ru?"Верните предыдущую установку из сохранённой копии. Затем повторите обновление.":"Restore the previous installation from the backup, then retry the update.";
   language.Enabled=false;
   go.Text=ru?"Вернуть версию":"Roll back";
  }else if(plan=="unknown" || plan=="newer"){
   heading.Text=ru?"Установка остановлена":"Setup stopped";
   intro.Text=plan=="newer"?(ru?"Установлена более новая версия. Понижение версии заблокировано.":"A newer version is installed. Downgrades are blocked."):(ru?"Не удалось подтвердить версию или расположение установки. Файлы останутся без изменений.":"Could not verify the installation or its location. Files will stay unchanged.");
   go.Visible=false;
  }else if(remove){
   heading.Text=ru?"Настройки Workspace Desktop":"Workspace Desktop settings";
   intro.Text=ru?"Настройте язык и проверку Git для папок в workspace. Для GitGuard нужен Git for Windows.":"Choose a language and Git checks for workspace folders. GitGuard requires Git for Windows.";
   details.Text=ru?"Отключение остановит восстановление путей и проверки Git. Папки и история сохранятся.":"Disabling stops path recovery and Git checks. Folders and history are preserved.";
   go.Text=ru?"Отключить":"Disable";
  }else if(resume){
   heading.Text=ru?"Включить интеграцию?":"Enable integration?";
   intro.Text=ru?"Вернёт меню и автозапуск с сохранённой историей.":"Restore the Explorer commands and start the watcher at sign-in with your saved history.";
   details.Text=ru?"Имена папок и видимость значков сохранятся.":"Folder names and desktop icon visibility will stay the same.";
   go.Text=ru?"Включить":"Enable";
  }else{
   heading.Text=ru?"Где хранить проекты?":"Where will you keep your projects?";
   intro.Text=ru?"Выберите общую папку для проектов. В ней будут храниться оригиналы. На рабочем столе можно показывать и скрывать ссылки на них.":"Choose a home for your project folders. The originals stay here. You can show or hide links to them on your desktop.";
   details.Text=(ru?"Программа устанавливается отдельно в ":"The app installs separately in ")+app+Environment.NewLine+(ru?"Для GitGuard нужен Git for Windows.":"GitGuard requires Git for Windows.");
   hint.SetToolTip(details,details.Text);
   go.Text=ru?"Установить":"Install";
  }
  if(plan=="update" && previous==release)intro.Text=(ru?"Новая сборка версии ":"New build of version ")+release+"\n"+(resume?(ru?"Интеграция останется отключённой.":"Integration will stay disabled."):(ru?"Фоновый процесс будет перезапущен.":"The watcher will restart."));
  pin.Text=ru?"Закрепить выбранную папку в быстром доступе":"Pin the selected folder to Quick Access";
  gitGuard.Visible=install || plan=="update" || plan=="same" || plan=="repair";
  gitGuard.Text=ru?"GitGuard — предупреждать о рисках Git в Проводнике":"GitGuard — warn about Git risks in Explorer";
  hint.SetToolTip(gitGuard,ru?"Для доверенных проектов в workspace. Нужен Git for Windows.":"For trusted projects in workspace. Requires Git for Windows.");
  pin.SetBounds(33,163,582,26);
  gitGuard.Top=install?189:165;
  details.Top=install?218:194;
  details.Height=install?76:plan=="same"?48:99;
  cancel.Text=ru?"Отмена":"Cancel";
  save.Text=ru?"Сохранить":"Save settings";
 }

 bool Ru{get{return IsRussian(modes[language.SelectedIndex]);}}
 string StageName(string key){
  bool ru=Ru;
  switch(key){
   case "copy":return ru?"Копирование проектов":"Copying projects";
   case "system":return ru?"Windows, PowerShell и Проводник":"Windows, PowerShell and Explorer";
   case "access":return ru?"Доступ к папкам":"Folder permissions";
   case "identity":return ru?"Идентификаторы папок NTFS":"NTFS folder identity";
   case "junction":return ru?"Создание и перенаправление Junction":"Create and redirect a junction";
   case "visibility":return ru?"Видимость и удаление ссылки":"Visibility and link removal";
   case "files":return ru?"Файлы программы":"Program files";
   case "backup":return ru?"Резервная копия":"Backup";
   case "watch":return ru?"Запуск фонового процесса":"Starting the watcher";
   case "shell":return ru?"Настройка Проводника":"Explorer integration";
   case "verify":return ru?"Проверка установки":"Verifying installation";
   case "rollback":return ru?"Восстановление предыдущей версии":"Restoring the previous version";
   case "integration":return ru?"Меню и автозапуск":"Menu and startup";
   default:return ru?"Параметры программы":"Application settings";
  }
 }
 void HomeStage(bool check,string caption){
  diagnostic=check;latest=new string[0];busy=true;
  CancelButton=null;AcceptButton=null;
  body.Hide();language.Enabled=false;
  title.ForeColor=ink;title.Text=caption;phase.Visible=track.Visible=!check;bar.Width=0;
  phase.Text=Ru?"Подготовка…":"Preparing…";
  foreach(var row in rows)row.Hide();
  foreach(Control c in new Control[]{ready,output,open,back,copy,again})c.Hide();
  stage.Show();
 }
 void Progress(string[] names,bool done,bool ok){
  latest=names;
  int count=names.Length;
  if(count==0)return;
  phase.Text=StageName(names[count-1])+"…";
  if(!diagnostic){
   bar.Width=track.Width*Math.Min(10,count)/11;
   return;
  }
  for(int i=0;i<Math.Min(count,rows.Length);i++){
   int k=Math.Max(0,count-rows.Length)+i;
   bool last=k==count-1,good=!last || (done && ok);
   rows[i].Text=(good?"✓    ":done?"×    ":"…    ")+StageName(names[k]);
   rows[i].ForeColor=good?(dark?Hex("79E2CA"):Hex("056D5D")):done?(dark?Hex("FFA59A"):Hex("B03030")):accent;
   if(SystemInformation.HighContrast)rows[i].ForeColor=ink;
   rows[i].Show();
  }
 }
 void Complete(string msg,bool ok,bool allowOpen){
  busy=false;finished=ok && !diagnostic;
  bool ru=Ru;
  Progress(latest,true,ok);
  phase.Hide();track.Hide();
  title.ForeColor=!ok?(dark?Hex("FFA59A"):Hex("B03030")):ink;
  title.Text=!ok?(ru?"Операция остановлена":"Operation stopped"):diagnostic?(ru?"Проверка пройдена":"Checks passed"):allowOpen?(ru?"Workspace Desktop готов":"Workspace Desktop is ready"):(ru?"Готово":"Done");
  ready.Visible=finished && allowOpen;
  if(ready.Visible){
   ready.Text="✓    "+route.Text;
   hint.SetToolTip(ready,route.Text);
  }
  int y=diagnostic?68+24*Math.Min(rows.Length,latest.Length):72;
  output.ScrollBars=ScrollBars.None;
  output.SetBounds(32,y,592,(ready.Visible?204:296)-y);output.Text=msg.Replace("\r\n","\n").Replace("\n","\r\n");
  if(TextRenderer.MeasureText(output.Text,output.Font,new Size(560,0),TextFormatFlags.WordBreak|TextFormatFlags.NoPrefix).Height>output.Height-6 || output.Text.Length>260)output.ScrollBars=ScrollBars.Vertical;
  output.AccessibleName=title.Text;output.Show();output.Select(0,0);
  copy.Visible=again.Visible=!finished;
  copy.Text=ru?"Скопировать отчёт":"Copy report";
  again.Text=ru?"Повторить проверку":"Run diagnostics again";
  open.Text=ru?"Открыть workspace":"Open workspace";
  open.Visible=finished && allowOpen;
  back.Text=finished?(ru?"Закрыть":"Close"):(ru?"Назад":"Back");
  back.Left=open.Visible?223:465;
  back.Primary=!open.Visible;back.Show();back.Focus();
  CancelButton=back;AcceptButton=back;
 }
 void CopyReport(object sender,EventArgs e){
  try{
   string text="";
   foreach(var row in rows)if(row.Visible)text+=row.Text+Environment.NewLine;
   Clipboard.SetText(text+output.Text);
   copy.Text=Ru?"Скопировано":"Copied";
  }catch{output.Focus();output.SelectAll();}
 }
 void OpenWorkspace(object sender,EventArgs e){
  try{
   string dir=storage;
   if(!Directory.Exists(dir))throw new DirectoryNotFoundException(dir);
   Process.Start(new ProcessStartInfo(dir){UseShellExecute=true});Close();
  }catch(Exception ex){MessageBox.Show(this,ex.Message,brand,MessageBoxButtons.OK,MessageBoxIcon.Warning);}
 }
 void Begin(object sender,EventArgs e){
  if(busy)return;
  bool check=sender==diagnose,only=sender==save,disable=remove && sender==go;
  string mode=modes[language.SelectedIndex];
  string operation=sender==browse?"move":check?"diagnose":sender==repair?"repair":(plan=="install"||plan=="same"?"normal":plan);
  bool ru=Ru;
  if(sender==repair && MessageBox.Show(this,ru?"Сохранить копию и восстановить файлы программы?":"Back up and reinstall the program files?",brand,MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes)return;
  string choice=gitGuard.Checked?"on":"off";
  bool quick=!check && pin.Checked && plan=="install";
  string caption=check?(ru?"Диагностика":"Diagnostics"):only?(ru?"Сохранение настроек":"Saving settings"):disable?(ru?"Отключение":"Disabling integration"):operation=="update"?(ru?"Обновление":"Updating"):operation=="repair"||operation=="recover"?(ru?"Восстановление":"Restoring"):resume?(ru?"Включение":"Enabling integration"):(ru?"Установка":"Installing");
  bool moving=operation=="move" || operation=="finishmove";
  if(moving)caption=ru?"Перенос хранилища":"Moving storage";
  HomeStage(check,caption);
  ThreadPool.QueueUserWorkItem(delegate{
   string msg;bool ok=true;
   try{msg=Run(disable,quick,mode,only,operation,list=>BeginInvoke((MethodInvoker)delegate{Progress(list,false,true);}),choice,operation=="move"?moveTarget:storage);}
   catch(Exception ex){msg=ex.Message;ok=false;}
   BeginInvoke((MethodInvoker)delegate{if(ok && operation=="move"){storage=moveTarget;route.Text=storage;}Complete(msg,ok,!moving && !only && !disable && !check && !((operation=="update" || operation=="repair") && resume) && operation!="recover");});
  });
 }

 [STAThread] static int Main(string[] args){
  Application.EnableVisualStyles();
#if LAB
  try{
   string mode=ReadMode(AppFolder());
   if(args.Length>1 && Array.IndexOf(modes,args[1])>=0)mode=args[1];
   if(args.Length>0 && args[0]=="ui"){
    using(var form=new Setup()){
     Console.WriteLine("plan="+form.plan);
     int saved=form.language.SelectedIndex;
     for(int i=0;i<modes.Length;i++){
      form.language.SelectedIndex=i;
      form.Localize();
      if(form.diagnose.Text!=(IsRussian(modes[i])?"Диагностика":"Run diagnostics") || form.language.SelectedIndex!=i || form.language.Text.Length==0 || form.cancel.Text!=(IsRussian(modes[i])?"Отмена":"Cancel"))throw new Exception("Language selection");
      Console.WriteLine(form.heading.Text);
     }
     if(modes[saved]!=mode)throw new Exception("Stored language");
     return 0;
    }
   }
   string action=args.Length>0?args[0]:"normal";
   if(Array.IndexOf(new[]{"move","finishmove","continue","inspect","update","repair","recover","diagnose"},action)<0)action="normal";
   Console.WriteLine(Run(args.Length>0 && args[0]=="remove",false,mode,args.Length>0 && args[0]=="language",action,null,args.Length>2?args[2]:"keep",args.Length>3?args[3]:null));return 0;
  }catch(Exception ex){Console.WriteLine(ex.Message);return 1;}
#else
  bool first;
  using(var m=new Mutex(true,@"Local\WorkspaceDesktop.Setup.v1",out first)){
   if(!first){MessageBox.Show(IsRussian(ReadMode(AppFolder()))?"Установщик уже запущен.":"Setup is already running.",brand);return 1;}
   Application.Run(new Setup());
  }
  return 0;
#endif
 }
}
