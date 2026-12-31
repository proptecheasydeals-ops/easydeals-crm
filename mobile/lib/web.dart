import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'core.dart';
import 'native.dart';
import 'store.dart';
import 'ui.dart';

/// Opens a page of the web CRM inside the app with the same login.
/// [js] runs once the page has loaded the person's profile (for example "go('zones')").
Future<void> openWeb(BuildContext c, String path, String title, {String? js}) async {
  if (kIsWeb) return openUrl('$webCrm$path');
  await push(c, WebPage(path, title, js: js));
}

class WebPage extends StatefulWidget {
  final String path, title;
  final String? js;
  const WebPage(this.path, this.title, {super.key, this.js});
  @override
  State<WebPage> createState() => _WebPageState();
}

class _WebPageState extends State<WebPage> {
  static final _key = 'sb-${Uri.parse(sbUrl).host.split('.').first}-auth-token';
  final w = WebViewController();
  int progress = 0;
  String? error;
  bool started = false, opened = false, closing = false;
  Timer? t;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    t?.cancel();
    if (!closing) sb.auth.startAutoRefresh();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      // Only one side may renew the login at a time: the page does it while it is open.
      var x = sb.auth.currentSession;
      if (x == null) return;
      if (x.expiresAt == null || x.expiresAt! * 1000 - DateTime.now().millisecondsSinceEpoch < 600000) {
        x = (await sb.auth.refreshSession()).session ?? x;
      }
      sb.auth.stopAutoRefresh();
      await w.setJavaScriptMode(JavaScriptMode.unrestricted);
      await w.addJavaScriptChannel('EDSave', onMessageReceived: (m) async {
        try {
          final a = jsonDecode(m.message) as List;
          final ok = await Native.saveFile(s(a[0]), s(a[1]), base64Decode(s(a[2]).replaceAll(RegExp(r'\s'), '')));
          toast(ok ? 'Saved in Downloads: ${a[0]}' : 'Could not save the file', err: !ok);
        } catch (e) {
          toast('Could not save the file: ${errText(e)}', err: true);
        }
      });
      await w.setOnJavaScriptAlertDialog((r) async {
        if (mounted) await showDialog<void>(context: context, builder: (c) => AlertDialog(content: Text(r.message), actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]));
      });
      await w.setOnJavaScriptConfirmDialog((r) async => mounted && await ask(context, 'Please confirm', r.message, 'OK'));
      await w.setOnJavaScriptTextInputDialog((r) async => mounted ? await _prompt(r.message, r.defaultText) : '');
      final p = w.platform;
      if (p is AndroidWebViewController) {
        await p.setOnShowFileSelector((f) => Native.pickFiles(f.mode == FileSelectorMode.openMultiple));
      }
      await w.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url), home = Uri.parse(webCrm);
          if (u == null || u.scheme == 'about' || u.scheme == 'data' || !r.isMainFrame) return NavigationDecision.navigate;
          if (u.host == home.host) return NavigationDecision.navigate;
          openUrl(r.url); // tel:, WhatsApp and other sites open in their own app
          return NavigationDecision.prevent;
        },
        onProgress: (v) {
          if (mounted) setState(() => progress = v);
        },
        onPageFinished: (u) => _finished(u, x!),
        onWebResourceError: (e) {
          if (mounted && (e.isForMainFrame ?? false)) setState(() => error = 'This page did not open. Check the internet and try again.');
        },
      ));
      // Blank page on the CRM's address, only to put the login in its storage.
      await w.loadHtmlString('<html><body></body></html>', baseUrl: webCrm);
      t = Timer.periodic(const Duration(seconds: 30), (_) => _takeBack());
    } catch (e) {
      if (mounted) setState(() => error = errText(e));
    }
  }

  Future<String> _prompt(String msg, String? def) async {
    final c = TextEditingController(text: def);
    final r = await showDialog<String>(
        context: context,
        builder: (x) => AlertDialog(
            title: Text(msg), content: TextField(controller: c, autofocus: true), actions: [TextButton(onPressed: () => Navigator.pop(x, ''), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(x, c.text), child: const Text('OK'))]));
    return r ?? '';
  }

  Future<void> _finished(String url, dynamic x) async {
    if (!started) {
      started = true;
      await w.runJavaScript('try{localStorage.setItem(${jsonEncode(_key)},${jsonEncode(jsonEncode(x.toJson()))})}catch(e){}');
      await w.loadRequest(Uri.parse('$webCrm${widget.path}'));
      return;
    }
    if (!url.startsWith(webCrm)) return;
    await w.runJavaScript(
        "window.EDApp={saveFile:function(n,m,b){EDSave.postMessage(JSON.stringify([n,m,b]));return 'ok'}};");
    if (!opened && widget.js != null) {
      await w.runJavaScript('(function(){var n=0,i=setInterval(function(){try{if(typeof ME!=="undefined"&&ME&&ME.role){clearInterval(i);setTimeout(function(){${widget.js}},400)}}catch(e){}if(++n>80)clearInterval(i)},250)})()');
    }
    opened = true;
    if (mounted) setState(() {});
  }

  /// Copies a renewed login from the page back into the app, so that the app stays signed in.
  Future<void> _takeBack({bool end = false}) async {
    if (!opened) return;
    try {
      final k = jsonEncode(_key);
      var v = await w.runJavaScriptReturningResult('(function(){try{return localStorage.getItem($k)||""}catch(e){return "x"}})()');
      var j = '$v';
      if (j.startsWith('"')) j = s(jsonDecode(j));
      if (end) await w.runJavaScript('try{localStorage.removeItem($k)}catch(e){}');
      if (j == 'x') return;
      if (j.isEmpty) {
        if (end) await sb.auth.signOut(); // the person logged out on the page
        return;
      }
      final r = s((jsonDecode(j) as Map)['refresh_token']);
      if (end && r.isNotEmpty && r != sb.auth.currentSession?.refreshToken) await sb.auth.setSession(r);
    } catch (_) {}
  }

  Future<void> _close() async {
    if (closing) return;
    closing = true;
    t?.cancel();
    if (mounted) Navigator.pop(context);
    await _takeBack(end: true);
    sb.auth.startAutoRefresh();
    props.clear();
    zones.load(force: true);
    dataChanged(); // something may have been changed on the page
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        if (opened && error == null && await w.canGoBack() && !s(await w.currentUrl()).endsWith(widget.path)) return w.goBack();
        _close();
      },
      child: Scaffold(
          appBar: AppBar(title: Text(widget.title), leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _close), actions: [
            IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
                onPressed: () {
                  setState(() => error = null);
                  opened ? w.reload() : _open();
                })
          ]),
          body: Column(children: [
            if (error == null && (!opened || progress < 100)) LinearProgressIndicator(value: opened ? progress / 100 : null),
            if (error != null) Padding(padding: const EdgeInsets.all(14), child: ErrBox(Exception(error), () {
              setState(() => error = null);
              opened ? w.reload() : _open();
            })),
            if (error == null) Expanded(child: opened ? WebViewWidget(controller: w) : const SizedBox()),
          ])));
}
