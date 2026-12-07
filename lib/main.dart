import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const bg = Color(0xFF080808);
const panel = Color(0xFF151515);
const red = Color(0xFFE01824);
const muted = Color(0xFF9A9A9A);

void main() => runApp(const GrokCloneApp());

class GrokCloneApp extends StatelessWidget {
  const GrokCloneApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'GrokClone',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(primary: red, secondary: red, surface: panel),
      appBarTheme: const AppBarTheme(backgroundColor: bg, elevation: 0, centerTitle: false),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: panel,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: red)),
      ),
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(overlayColor: Colors.transparent)),
      elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(overlayColor: Colors.transparent)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(overlayColor: Colors.transparent)),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(overlayColor: Colors.transparent)),
      snackBarTheme: const SnackBarThemeData(backgroundColor: panel, behavior: SnackBarBehavior.floating),
    ),
    home: const HomePage(),
  );
}

class ChatMessage {
  final String role;
  final String text;
  ChatMessage(this.role, this.text);
  Map<String, dynamic> toJson() => {'role': role, 'text': text};
  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(j['role'] ?? 'assistant', j['text'] ?? '');
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  final input = TextEditingController();
  final scroll = ScrollController();
  final messages = <ChatMessage>[];
  final attachments = <Map<String, dynamic>>[];
  bool busy = false;
  String model = 'deepseek-chat';
  String serverUrl = 'http://alfa-store-officials.alfamarket2.my.id:3748';
  String accessToken = '';
  String? currentProject;
  List<FileSystemEntity> projectItems = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      serverUrl = p.getString('server_url') ?? 'http://alfa-store-officials.alfamarket2.my.id:3748';
      accessToken = p.getString('access_token') ?? '';
      model = p.getString('model') ?? 'deepseek-chat';
      final raw = p.getString('history');
      if (raw != null) {
        try { messages.addAll((jsonDecode(raw) as List).map((e) => ChatMessage.fromJson(e))); } catch (_) {}
      }
    });
    await _refreshProjects();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('history', jsonEncode(messages.map((e) => e.toJson()).toList()));
  }


  Future<void> _settings() async {
    final urlCtrl = TextEditingController(text: serverUrl.isEmpty ? 'http://alfa-store-officials.alfamarket2.my.id:3748' : serverUrl);
    final tokenCtrl = TextEditingController(text: accessToken);
    String selected = model;
    bool checking = false;
    String status = '';
    await showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: panel,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Pengaturan Server AI', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          TextField(controller: urlCtrl, keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'URL API Server Pterodactyl', hintText: 'http://alamat-server:PORT')),
          const SizedBox(height: 12),
          TextField(controller: tokenCtrl, obscureText: true,
            decoration: const InputDecoration(labelText: 'Access Token (opsional)')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: selected,
            decoration: const InputDecoration(labelText: 'Model DeepSeek'),
            items: const [
              DropdownMenuItem(value: 'deepseek-chat', child: Text('DeepSeek Chat')),
              DropdownMenuItem(value: 'deepseek-reasoner', child: Text('DeepSeek Reasoner')),
            ],
            onChanged: (v) => setSheet(() => selected = v ?? 'deepseek-chat'),
          ),
          const SizedBox(height: 10),
          const Text('Gunakan URL dengan port allocation Pterodactyl yang sama persis dengan port server. API key DeepSeek hanya disimpan di environment server.', style: TextStyle(color: muted, fontSize: 12)),
          if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(status, style: TextStyle(color: status.startsWith('Terhubung') ? Colors.greenAccent : Colors.orangeAccent))),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: checking ? null : () async {
                setSheet(() { checking = true; status = ''; });
                try {
                  final uri = _serverUri(urlCtrl.text);
                  final r = await http.get(uri.replace(path: '/health', query: null)).timeout(const Duration(seconds: 12));
                  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
                  final data = jsonDecode(r.body);
                  final reported = int.tryParse('${data['port']}');
                  if (reported != uri.port) throw Exception('Port APK ${uri.port} berbeda dengan port server $reported');
                  setSheet(() => status = 'Terhubung • port ${uri.port} cocok');
                } catch (e) { setSheet(() => status = 'Gagal: $e'); }
                finally { setSheet(() => checking = false); }
              },
              child: checking ? const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)) : const Text('Tes Koneksi'),
            )),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: red),
              onPressed: () async {
                try { _serverUri(urlCtrl.text); } catch (e) { setSheet(() => status = '$e'); return; }
                serverUrl = urlCtrl.text.trim().replaceAll(RegExp(r'/+$'), '');
                accessToken = tokenCtrl.text.trim(); model = selected;
                final p = await SharedPreferences.getInstance();
                await p.setString('server_url', serverUrl);
                await p.setString('access_token', accessToken);
                await p.setString('model', model);
                if (mounted) { setState(() {}); Navigator.pop(ctx); }
              }, child: const Text('Simpan'),
            )),
          ]),
        ])),
      )),
    );
  }

  Uri _serverUri(String raw) {
    final value = raw.trim();
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || !uri.hasPort || uri.host.isEmpty || !['http','https'].contains(uri.scheme) || uri.port <= 0) {
      throw Exception('Masukkan URL lengkap dengan port, contoh http://host:12345');
    }
    return uri;
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return;
    final f = result.files.first;
    final bytes = f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
    if (bytes == null) return;
    final ext = (f.extension ?? '').toLowerCase();
    if (['png','jpg','jpeg','webp','gif'].contains(ext)) {
      attachments.add({'kind':'image','name':f.name,'mime': ext == 'jpg' ? 'image/jpeg' : 'image/$ext','data':base64Encode(bytes)});
    } else {
      String content;
      try { content = utf8.decode(bytes); } catch (_) { content = '[File biner tidak dapat ditampilkan sebagai teks: ${f.name}]'; }
      attachments.add({'kind':'text','name':f.name,'text':content.length > 50000 ? content.substring(0,50000) : content});
    }
    setState(() {});
  }


  Future<void> _send() async {
    final prompt = input.text.trim();
    if ((prompt.isEmpty && attachments.isEmpty) || busy) return;
    if (serverUrl.isEmpty) { _settings(); return; }
    final userText = prompt.isEmpty ? 'Tolong analisis lampiran ini.' : prompt;
    setState(() {
      messages.add(ChatMessage('user', userText + (attachments.isEmpty ? '' : '\n\nLampiran: ${attachments.map((e)=>e['name']).join(', ')}')));
      busy = true;
    });
    input.clear();
    final pending = List<Map<String,dynamic>>.from(attachments);
    attachments.clear();
    await _save();
    try {
      final base = _serverUri(serverUrl);
      final health = await http.get(base.replace(path: '/health', query: null)).timeout(const Duration(seconds: 12));
      if (health.statusCode != 200) throw Exception('API server tidak sehat (HTTP ${health.statusCode})');
      final healthData = jsonDecode(health.body);
      final serverPort = int.tryParse('${healthData['port']}');
      if (serverPort == null || serverPort != base.port) {
        throw Exception('PORT TIDAK COCOK: port APK ${base.port}, port server ${serverPort ?? 'tidak diketahui'}. Samakan dengan allocation Pterodactyl.');
      }

      final apiMessages = <Map<String,dynamic>>[
        {'role':'system','content':'Kamu adalah GrokClone, asisten AI yang membantu percakapan, analisis, penulisan, dan pemrograman. Jawab dengan jelas dalam bahasa pengguna. Untuk permintaan mengubah file, berikan hasil lengkap dan instruksi aman.'},
        ...messages.take(messages.length - 1).map((m) => {'role':m.role,'content':m.text}),
      ];
      final content = <Map<String,dynamic>>[{'type':'text','text':userText}];
      for (final a in pending) {
        if (a['kind'] == 'image') {
          content.add({'type':'image_url','image_url':{'url':'data:${a['mime']};base64,${a['data']}','detail':'high'}});
        } else {
          content.add({'type':'text','text':'\n\nFILE: ${a['name']}\n${a['text']}'});
        }
      }
      apiMessages.add({'role':'user','content':content});
      final headers = <String,String>{'Content-Type':'application/json'};
      if (accessToken.isNotEmpty) headers['Authorization'] = 'Bearer $accessToken';
      final response = await http.post(
        base.replace(path: '/v1/chat/completions', query: null),
        headers: headers,
        body: jsonEncode({'model':model,'messages':apiMessages,'stream':false,'max_tokens':4096}),
      ).timeout(const Duration(seconds: 120));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('API server HTTP ${response.statusCode}: ${response.body}');
      }
      final data = jsonDecode(response.body);
      final answer = data['choices'][0]['message']['content']?.toString() ?? 'Tidak ada jawaban.';
      setState(() => messages.add(ChatMessage('assistant', answer)));
    } catch (e) {
      setState(() => messages.add(ChatMessage('assistant', 'Koneksi GrokClone gagal:\n$e')));
    } finally {
      setState(() => busy = false);
      await _save();
      Future.delayed(const Duration(milliseconds: 100), () {
        if (scroll.hasClients) scroll.animateTo(scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });
    }
  }

  Future<Directory> _workspace() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/GrokCloneProjects');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _refreshProjects() async {
    final dir = await _workspace();
    final items = dir.listSync();
    if (mounted) setState(() => projectItems = items);
  }

  Future<void> _createProject() async {
    final c = TextEditingController();
    await showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: const Text('Project baru'),
      content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Nama project')),
      actions: [TextButton(onPressed:()=>Navigator.pop(ctx), child:const Text('Batal')), FilledButton(
        style: FilledButton.styleFrom(backgroundColor:red), onPressed:() async {
          final name = c.text.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
          if (name.isNotEmpty) { final d = Directory('${(await _workspace()).path}/$name'); await d.create(recursive:true); currentProject = name; }
          if (mounted) Navigator.pop(ctx); await _refreshProjects();
        }, child:const Text('Buat'))],
    ));
  }

  Future<void> _openProject(Directory dir) async {
    currentProject = dir.path.split(Platform.pathSeparator).last;
    await _refreshProjectFiles(dir);
    if (mounted) setState(() {});
  }

  Future<void> _refreshProjectFiles(Directory dir) async {
    final items = dir.listSync(recursive: true);
    setState(() => projectItems = items);
  }

  Future<void> _newFile() async {
    if (currentProject == null) { _toast('Pilih atau buat project terlebih dahulu.'); return; }
    final name = TextEditingController(text:'main.dart');
    await showDialog(context: context, builder:(ctx)=>AlertDialog(
      backgroundColor:panel, title:const Text('Buat file'),
      content:TextField(controller:name, decoration:const InputDecoration(hintText:'contoh: main.dart')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Batal')),FilledButton(
        style:FilledButton.styleFrom(backgroundColor:red),onPressed:() async {
          final d=Directory('${(await _workspace()).path}/$currentProject'); final file=File('${d.path}/${name.text.trim()}');
          await file.parent.create(recursive:true); await file.writeAsString(''); if(mounted)Navigator.pop(ctx); await _refreshProjectFiles(d);
        },child:const Text('Buat'))],
    ));
  }

  Future<void> _editFile(File file) async {
    final c = TextEditingController(text: await file.readAsString());
    await Navigator.push(context, MaterialPageRoute(builder:(ctx)=>Scaffold(
      appBar:AppBar(title:Text(file.uri.pathSegments.last),actions:[IconButton(icon:const Icon(Icons.save,color:red),onPressed:() async {await file.writeAsString(c.text); if(mounted){Navigator.pop(ctx);_toast('File tersimpan');}})]),
      body:Padding(padding:const EdgeInsets.all(12),child:TextField(controller:c,maxLines:null,expands:true,keyboardType:TextInputType.multiline,style:const TextStyle(fontFamily:'monospace',fontSize:13),decoration:const InputDecoration(hintText:'Tulis kode atau teks di sini',contentPadding:EdgeInsets.all(12)))),
    )));
    if(currentProject!=null) await _refreshProjectFiles(Directory('${(await _workspace()).path}/$currentProject'));
  }

  void _toast(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));

  Widget _chat() => Column(children:[
    Expanded(child:messages.isEmpty ? Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
      Image.asset('assets/grokclone_icon.png',width:90,height:90),
      const SizedBox(height:18),const Text('GrokClone',style:TextStyle(fontSize:28,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),const Text('Apa yang ingin kamu kerjakan hari ini?',style:TextStyle(color:muted)),
    ])) : ListView.builder(controller:scroll,padding:const EdgeInsets.all(14),itemCount:messages.length+(busy?1:0),itemBuilder:(ctx,i){
      if(i==messages.length)return const Align(alignment:Alignment.centerLeft,child:Padding(padding:EdgeInsets.all(12),child:Text('GrokClone sedang berpikir…',style:TextStyle(color:red))));
      final m=messages[i]; final user=m.role=='user';
      return Align(alignment:user?Alignment.centerRight:Alignment.centerLeft,child:Container(
        constraints:BoxConstraints(maxWidth:MediaQuery.of(ctx).size.width*.88),
        margin:const EdgeInsets.symmetric(vertical:6),padding:const EdgeInsets.all(13),
        decoration:BoxDecoration(color:user?const Color(0xFF321014):panel,borderRadius:BorderRadius.circular(16),border:Border.all(color:user?red.withOpacity(.35):Colors.white10)),
        child:user?SelectableText(m.text):MarkdownBody(data:m.text, selectable:true, styleSheet:MarkdownStyleSheet(p:const TextStyle(color:Colors.white,height:1.45),code:const TextStyle(color:Color(0xFFFF7777),fontFamily:'monospace'),codeblockDecoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(8)))),
      ));
    })),
    if(attachments.isNotEmpty) SizedBox(height:42,child:ListView(scrollDirection:Axis.horizontal,children:attachments.map((a)=>Padding(padding:const EdgeInsets.all(4),child:Chip(label:Text(a['name']),onDeleted:()=>setState(()=>attachments.remove(a))))).toList())),
    Padding(padding:const EdgeInsets.fromLTRB(12,6,12,12),child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
      IconButton(onPressed:_pickFile,icon:const Icon(Icons.attach_file,color:red)),
      Expanded(child:TextField(controller:input,minLines:1,maxLines:5,onSubmitted:(_)=>_send(),decoration:const InputDecoration(hintText:'Tanya GrokClone…',contentPadding:EdgeInsets.symmetric(horizontal:16,vertical:12)))),
      const SizedBox(width:8),IconButton(onPressed:busy?null:_send,icon:const Icon(Icons.arrow_upward,color:red,size:28)),
    ])),
  ]);

  Widget _workspaceTab() => Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[const Expanded(child:Text('Workspace',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold))),FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:red),onPressed:_createProject,icon:const Icon(Icons.create_new_folder),label:const Text('Project'))]),
    const SizedBox(height:8),const Text('Project dan file disimpan secara lokal di perangkat.',style:TextStyle(color:muted)),
    const SizedBox(height:18),
    Expanded(child:ListView(children:projectItems.whereType<Directory>().map((d)=>ListTile(leading:const Icon(Icons.folder,color:red),title:Text(d.path.split(Platform.pathSeparator).last),onTap:()=>_openProject(d))).toList())),
    if(currentProject!=null) ...[
      const Divider(color:Colors.white12),
      Row(children:[Expanded(child:Text(currentProject!,style:const TextStyle(fontWeight:FontWeight.bold))),IconButton(onPressed:_newFile,icon:const Icon(Icons.note_add,color:red),tooltip:'File baru')]),
      Expanded(child:FutureBuilder<Directory>(future:_workspace(),builder:(ctx,s){
        if(!s.hasData)return const SizedBox();
        final dir=Directory('${s.data!.path}/$currentProject');
        return FutureBuilder<List<FileSystemEntity>>(future:dir.list(recursive:true).toList(),builder:(ctx,snap){
          if(!snap.hasData)return const SizedBox();
          return ListView(children:snap.data!.whereType<File>().map((f)=>ListTile(leading:const Icon(Icons.description,color:muted),title:Text(f.path.substring(dir.path.length+1)),onTap:()=>_editFile(f))).toList());
        });
      })),
    ],
  ]));

  Widget _settingsTab()=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Pengaturan',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
    const SizedBox(height:20),ListTile(leading:const Icon(Icons.dns,color:red),title:const Text('API Server Pterodactyl'),subtitle:Text(serverUrl.isEmpty?'Belum diatur':serverUrl),trailing:const Icon(Icons.chevron_right),onTap:_settings),
    ListTile(leading:const Icon(Icons.memory,color:red),title:const Text('Model AI'),subtitle:Text(model)),
    ListTile(leading:const Icon(Icons.image,color:red),title:const Text('Lampiran gambar'),subtitle:const Text('Dikirim melalui API server; dukungan vision mengikuti model/provider yang dipakai')),
    ListTile(leading:const Icon(Icons.edit,color:red),title:const Text('Edit gambar'),subtitle:const Text('Memerlukan provider image-edit terpisah; belum diaktifkan')),
    ListTile(leading:const Icon(Icons.delete_outline,color:red),title:const Text('Hapus riwayat chat'),onTap:() async {setState(()=>messages.clear());await _save();}),
    const SizedBox(height:18),const Text('GrokClone • DeepSeek melalui API Server Pterodactyl',style:TextStyle(color:muted)),
  ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(
      title:Row(children:[ClipRRect(borderRadius:BorderRadius.circular(8),child:Image.asset('assets/grokclone_icon.png',width:30,height:30)),const SizedBox(width:10),const Text('GrokClone',style:TextStyle(fontWeight:FontWeight.bold))]),
      actions:[IconButton(onPressed:_settings,icon:const Icon(Icons.tune,color:red))],
    ),
    body:IndexedStack(index:tab,children:[_chat(),_workspaceTab(),_settingsTab()]),
    bottomNavigationBar:NavigationBar(backgroundColor:panel,indicatorColor:red.withOpacity(.18),selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const [
      NavigationDestination(icon:Icon(Icons.chat_bubble_outline),selectedIcon:Icon(Icons.chat,color:red),label:'Chat'),
      NavigationDestination(icon:Icon(Icons.folder_open),selectedIcon:Icon(Icons.folder,color:red),label:'Workspace'),
      NavigationDestination(icon:Icon(Icons.settings_outlined),selectedIcon:Icon(Icons.settings,color:red),label:'Pengaturan'),
    ]),
  );

  @override
  void dispose(){input.dispose();scroll.dispose();super.dispose();}
}
