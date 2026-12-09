import Cocoa
import WebKit

final class IPDebugLogger: NSObject, WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let text = message.body as? String else { return }
        let line = "\(Date()) \(text)\n"
        guard let data = line.data(using: .utf8) else { return }
        let url = URL(fileURLWithPath: "/tmp/ipregion-debug.log")
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }
}

struct AppConfig: Decodable {
    let baseURL: String
    let startPath: String?
    let hideIPRegion: Bool?
    let ipRegionFallback: Bool?
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate {
    static let ipRegionFallbackScript = #"""
    (function () {
      var PENDING_KEY = '__ipRegionPending';
      var GEO_CACHE = Object.create(null);

      function dbg(m) {
        try { window.webkit.messageHandlers.ipDebug.postMessage(String(m)); } catch (err) {}
      }

      dbg('script-loaded country=' + currentCountry());

      function currentCountry() {
        var m = location.search.match(/[?&]country=([a-zA-Z]{2})/);
        return m ? m[1].toUpperCase() : 'US';
      }

      function findIpButton() {
        var nodes = document.querySelectorAll('button, [role="button"]');
        for (var i = 0; i < nodes.length; i++) {
          var text = (nodes[i].textContent || '').replace(/\s+/g, '');
          if (text.indexOf('按IP区域生成') >= 0 || text.indexOf('GeneratebyIP') >= 0) return nodes[i];
        }
        return null;
      }

      function findIpInput() {
        var inputs = document.querySelectorAll('input');
        for (var i = 0; i < inputs.length; i++) {
          var ph = inputs[i].getAttribute('placeholder') || '';
          if (ph.indexOf('IPv4') >= 0) return inputs[i];
        }
        return null;
      }

      function setInputValue(input, value) {
        var setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
        setter.call(input, value);
        input.dispatchEvent(new Event('input', { bubbles: true }));
        input.dispatchEvent(new Event('change', { bubbles: true }));
      }

      function ipPanel() {
        return document.querySelector('section.ip-region-panel');
      }

      function updateIpDisplay(ip) {
        var panel = ipPanel();
        if (!panel) return false;
        var span = panel.querySelector('.ip-region-heading span');
        if (!span) return false;
        var replaced = false;
        for (var i = 0; i < span.childNodes.length; i++) {
          var node = span.childNodes[i];
          if (node.nodeType === 3 && /(?:\d{1,3}\.){3}\d{1,3}/.test(node.nodeValue || '')) {
            node.nodeValue = ip;
            replaced = true;
          }
        }
        if (!replaced) {
          var bold = span.querySelector('b');
          span.textContent = '';
          if (bold) span.appendChild(bold);
          span.appendChild(document.createTextNode(ip));
        }
        return true;
      }

      function fetchJson(url, timeoutMs) {
        return new Promise(function (resolve, reject) {
          var ctrl = new AbortController();
          var timer = setTimeout(function () {
            try { ctrl.abort(); } catch (err) {}
            reject(new Error('TIMEOUT'));
          }, timeoutMs);
          fetch(url, { cache: 'no-store', signal: ctrl.signal })
            .then(function (r) { return r.json(); })
            .then(function (j) { clearTimeout(timer); resolve(j); })
            .catch(function (e) { clearTimeout(timer); reject(e); });
        });
      }

      function displayIp(ip) {
        window.__RAG_LAST_IP = ip;
        updateIpDisplay(ip);
        var input = findIpInput();
        if (input) setInputValue(input, ip);
      }

      function storeGeo(j) {
        var ip = String(j.ip);
        var g = {
          ip: ip,
          country: String(j.country_code || '').toUpperCase(),
          region: j.region || '',
          city: j.city || ''
        };
        window.__IP_REGION_GEO = g;
        GEO_CACHE[ip] = g;
        dbg('geo-store ' + JSON.stringify(g));
        return g;
      }

      function applyLookup(j) {
        if (!j || j.success === false || !j.ip) throw new Error('IP_LOOKUP_FAILED');
        var ip = String(j.ip);
        displayIp(ip);
        return storeGeo(j);
      }

      function lookupSelfIp() {
        return fetchJson('https://api.ipify.org?format=json', 6000)
          .then(function (j) {
            if (!j || !j.ip) throw new Error('IPIFY_EMPTY');
            var ip = String(j.ip);
            window.__IP_REGION_GEO = null;
            displayIp(ip);
            dbg('ip-fast ' + ip);
            fetchJson('https://ipwho.is/' + encodeURIComponent(ip), 8000)
              .then(function (g) {
                if (g && g.success !== false && g.country_code) {
                  storeGeo(g);
                  dbg('geo-bg ' + JSON.stringify(g));
                }
              })
              .catch(function (e) { dbg('geo-bg-fail ' + (e && e.message)); });
            return ip;
          })
          .catch(function (e) {
            dbg('ipify-fail ' + (e && e.message));
            return fetchJson('https://ipwho.is/', 12000).then(function (j) {
              var g = applyLookup(j);
              dbg('ip-refreshed ' + JSON.stringify(g));
              return g.ip;
            });
          });
      }


      function refreshPublicIp(btn) {
        var label = btn.textContent;
        btn.disabled = true;
        btn.textContent = '识别中';
        lookupSelfIp()
          .then(function () {
            btn.textContent = '已更新';
            setTimeout(function () { btn.textContent = label; btn.disabled = false; }, 1500);
          })
          .catch(function (err) {
            dbg('ip-refresh-fail ' + (err && err.message));
            btn.textContent = '识别失败';
            setTimeout(function () { btn.textContent = label; btn.disabled = false; }, 2000);
          });
      }

      function reapplyDisplay() {
        var ip = window.__RAG_LAST_IP;
        if (!ip) return;
        var panel = ipPanel();
        if (!panel) return;
        var span = panel.querySelector('.ip-region-heading span');
        if (span && (span.textContent || '').indexOf(ip) < 0) updateIpDisplay(ip);
      }

      function ensureLayoutStyle() {
        if (!document.head || document.getElementById('rag-layout-style')) return;
        var style = document.createElement('style');
        style.id = 'rag-layout-style';
        style.textContent = [
          '.ip-region-controls{display:flex!important;flex-wrap:nowrap!important;align-items:center!important;gap:10px!important;width:100%!important;}',
          '.ip-region-controls [data-rag-role="ip"]{order:1!important;flex:1 1 auto!important;width:auto!important;min-width:180px!important;height:40px!important;margin:0!important;}',
          '.ip-region-controls button[data-rag-role="refresh"]{order:2!important;flex:0 0 148px!important;width:148px!important;height:40px!important;margin:0!important;white-space:nowrap!important;}',
          '.ip-region-controls button[data-rag-role="use"]{order:3!important;flex:0 0 148px!important;width:148px!important;height:40px!important;margin:0!important;white-space:nowrap!important;}',
          '.ip-region-controls button[data-rag-role="generate"]{order:4!important;flex:0 0 176px!important;width:176px!important;height:40px!important;margin:0!important;white-space:nowrap!important;}'
        ].join('\n');
        document.head.appendChild(style);
      }

      function markControlRoles(controls) {
        Array.prototype.forEach.call(controls.querySelectorAll('button'), function (b) {
          var text = (b.textContent || '').replace(/\s+/g, '');
          if (b.hasAttribute('data-rag-refresh')) {
            b.setAttribute('data-rag-role', 'refresh');
          } else if (text.indexOf('使用当前IP') >= 0) {
            b.setAttribute('data-rag-role', 'use');
          } else if (text.indexOf('按IP区域生成') >= 0 || text.indexOf('GeneratebyIP') >= 0) {
            b.setAttribute('data-rag-role', 'generate');
          }
        });
        var input = controls.querySelector('input[name="ip"]') || controls.querySelector('input');
        if (input) input.setAttribute('data-rag-role', 'ip');
      }

      function ensureRefreshButton() {
        reapplyDisplay();
        var panel = ipPanel();
        if (!panel) return;
        ensureLayoutStyle();
        var controls = panel.querySelector('.ip-region-controls');
        if (!controls) return;
        markControlRoles(controls);
        if (controls.querySelector('[data-rag-refresh]')) return;
        var btn = document.createElement('button');
        btn.type = 'button';
        btn.setAttribute('data-rag-refresh', '1');
        btn.setAttribute('aria-label', '重新识别当前公网 IP');
        btn.title = '重新识别当前公网 IP';
        var useBtn = null;
        Array.prototype.forEach.call(controls.querySelectorAll('button'), function (b) {
          if ((b.textContent || '').indexOf('使用当前IP') >= 0) useBtn = b;
        });
        if (useBtn && useBtn.className) btn.className = useBtn.className;
        btn.textContent = '重新识别';
        btn.addEventListener('click', function (e) {
          e.preventDefault();
          e.stopPropagation();
          refreshPublicIp(btn);
        }, true);
        controls.insertBefore(btn, controls.firstChild);
        markControlRoles(controls);
      }


      function watchIpPanel() {
        ensureRefreshButton();
        var pending = false;
        var observer = new MutationObserver(function () {
          if (pending) return;
          pending = true;
          setTimeout(function () { pending = false; ensureRefreshButton(); }, 200);
        });
        observer.observe(document.documentElement, { childList: true, subtree: true });
      }

      if (document.readyState === 'complete' || document.readyState === 'interactive') {
        setTimeout(watchIpPanel, 400);
      } else {
        document.addEventListener('DOMContentLoaded', function () { setTimeout(watchIpPanel, 400); });
      }

      function geoFor(ip) {
        if (GEO_CACHE[ip]) return Promise.resolve(GEO_CACHE[ip]);
        dbg('geo-start ' + ip);
        return fetch('https://ipwho.is/' + encodeURIComponent(ip), { cache: 'no-store' })
          .then(function (r) { return r.json(); })
          .then(function (j) {
            if (!j || j.success === false || !j.country_code) throw new Error('GEO_FAILED');
            var g = {
              ip: ip,
              country: String(j.country_code).toUpperCase(),
              region: j.region || '',
              city: j.city || ''
            };
            GEO_CACHE[ip] = g;
            dbg('geo-ok ' + JSON.stringify(g));
            return g;
          });
      }

      function bypassClick(btn) {
        window.__ipRegionBypass = true;
        try {
          btn.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window }));
        } catch (err) {
        } finally {
          setTimeout(function () { window.__ipRegionBypass = false; }, 0);
        }
      }

      document.addEventListener('click', function (e) {
        var btn = e.target && e.target.closest ? e.target.closest('button, [role="button"]') : null;
        if (!btn) return;
        var text = (btn.textContent || '').replace(/\s+/g, '');
        if (text.indexOf('使用当前IP') >= 0) {
          e.preventDefault();
          e.stopPropagation();
          dbg('use-current-ip');
          lookupSelfIp().catch(function (err) {
            dbg('use-current-ip-fail ' + (err && err.message));
            bypassClick(btn);
          });
          return;
        }
        if (text.indexOf('按IP区域生成') < 0 && text.indexOf('GeneratebyIP') < 0) return;
        if (window.__ipRegionBypass) return;
        e.preventDefault();
        e.stopPropagation();
        dbg('ip-click');
        var input = findIpInput();
        var ip = input ? input.value.trim() : '';
        dbg('ip-value ' + ip);
        if (!ip) { bypassClick(btn); return; }
        geoFor(ip).then(function (g) {
          if (g.country !== currentCountry()) {
            dbg('country-switch ' + g.country);
            try { sessionStorage.setItem(PENDING_KEY, JSON.stringify(g)); } catch (err) {}
            var u = new URL(location.href);
            u.searchParams.set('country', g.country.toLowerCase());
            u.searchParams.delete('mode');
            location.assign(u.toString());
          } else {
            window.__IP_REGION_GEO = g;
            dbg('bypass-same-country');
            bypassClick(btn);
          }
        }).catch(function (err) {
          dbg('geo-fail ' + (err && err.message));
          bypassClick(btn);
        });
      }, true);

      function resumePending() {
        var raw = null;
        try { raw = sessionStorage.getItem(PENDING_KEY); } catch (err) {}
        if (!raw) return;
        var g = null;
        try { g = JSON.parse(raw); } catch (err) {}
        if (!g || !g.country) {
          try { sessionStorage.removeItem(PENDING_KEY); } catch (err) {}
          return;
        }
        if (g.country !== currentCountry()) return;
        var tries = 0;
        var input = null;
        var timer = setInterval(function () {
          tries += 1;
          if (!input) input = findIpInput();
          if (input) {
            clearInterval(timer);
            setInputValue(input, g.ip);
            dbg('resume-set ' + g.ip);
            window.__IP_REGION_GEO = g;
            var tries2 = 0;
            var timer2 = setInterval(function () {
              tries2 += 1;
              var btn = findIpButton();
              if (btn && !btn.disabled) {
                clearInterval(timer2);
                try { sessionStorage.removeItem(PENDING_KEY); } catch (err) {}
                dbg('resume-fire');
                bypassClick(btn);
              } else if (tries2 > 40) {
                clearInterval(timer2);
                try { sessionStorage.removeItem(PENDING_KEY); } catch (err) {}
              }
            }, 250);
            return;
          }
          if (tries > 40) {
            clearInterval(timer);
            try { sessionStorage.removeItem(PENDING_KEY); } catch (err) {}
          }
        }, 300);
      }

      if (document.readyState === 'complete' || document.readyState === 'interactive') {
        setTimeout(resumePending, 600);
      } else {
        document.addEventListener('DOMContentLoaded', function () { setTimeout(resumePending, 600); });
      }

      var originalFetch = window.fetch.bind(window);
      window.fetch = function (input, init) {
        var url = typeof input === 'string' ? input : (input && input.url) || '';
        if (url.indexOf('/v1/generate') >= 0 && url.indexOf('mode=ip-region') >= 0) {
          var g = window.__IP_REGION_GEO;
          dbg('fetch-ipgen geo=' + JSON.stringify(g || null));
          if (g && g.country) {
            var u = new URL(url, location.origin);
            u.searchParams.delete('mode');
            u.searchParams.delete('ip');
            u.searchParams.set('country', g.country);
            if (g.region) u.searchParams.set('region', g.region);
            if (g.city) u.searchParams.set('city', g.city);
            var attempt = function () {
              return originalFetch(u.toString(), init).then(function (resp) {
                return resp.clone().json().then(function (data) {
                  var ok = !!(data && data.data && data.data.result);
                  if (!ok) return { resp: resp, ok: false };
                  if (data.data.mode !== 'ip-region') {
                    data.data.mode = 'ip-region';
                    if (!data.data.ipMatchLevel) {
                      data.data.ipMatchLevel = g.city ? 'city' : (g.region ? 'region' : 'country');
                    }
                    if (!data.data.ipRegion) {
                      data.data.ipRegion = { country: g.country, region: g.region, city: g.city };
                    }
                    var headers = new Headers(resp.headers);
                    headers.set('content-type', 'application/json');
                    var patched = new Response(JSON.stringify(data), {
                      status: resp.status,
                      statusText: resp.statusText,
                      headers: headers
                    });
                    return { resp: patched, ok: true };
                  }
                  return { resp: resp, ok: true };
                }).catch(function () {
                  return { resp: resp, ok: false };
                });
              });
            };
            return attempt().then(function (r1) {
              dbg('attempt1 ok=' + r1.ok + ' url=' + u.toString());
              if (r1.ok) {
                setTimeout(function () {
                  try {
                    var t = document.body.innerText || '';
                    var m = t.match(/\u5b8c\u6574\u5730\u5740\s*\n\s*([^\n]+)/);
                    dbg('ui-addr ' + (m ? m[1] : 'NONE'));
                  } catch (e) {}
                }, 1800);
                return r1.resp;
              }
              u.searchParams.delete('city');
              return attempt().then(function (r2) {
                dbg('attempt2 ok=' + r2.ok);
                if (r2.ok) return r2.resp;
                u.searchParams.delete('region');
                dbg('attempt3 url=' + u.toString());
                return originalFetch(u.toString(), init);
              });
            });
          }
        }
        return originalFetch(input, init);
      };
    })();
    """#

    static let chromePolishScript = #"""
    (function () {
      var REPO = 'https://github.com/Forest0622/real-address-generator';
      var pending = false;

      function isApiDocs(a) {
        var text = (a.textContent || '').replace(/\s+/g, '');
        if (text.indexOf('API文档') >= 0 || text.indexOf('API文件') >= 0) return true;
        if (text.toLowerCase().indexOf('api docs') >= 0) return true;
        var href = a.getAttribute('href') || '';
        return href.indexOf('/zh-CN/api') >= 0 ||
          href.indexOf('/en/api') >= 0 ||
          href.indexOf('/api/') >= 0 ||
          href === '/api';
      }

      function polish() {
        var links = document.querySelectorAll('a[href]');
        for (var i = links.length - 1; i >= 0; i--) {
          var a = links[i];
          if (isApiDocs(a)) {
            var item = a.closest('li');
            if (item) item.remove(); else a.remove();
            continue;
          }
          var href = a.getAttribute('href') || '';
          var isGithub = a.classList.contains('github-link') ||
            href.indexOf('daimon3332') >= 0 ||
            (a.getAttribute('aria-label') || '').toLowerCase().indexOf('github') >= 0;
          if (isGithub) {
            a.setAttribute('href', REPO);
            a.setAttribute('target', '_blank');
            a.setAttribute('rel', 'noopener noreferrer');
            a.setAttribute('aria-label', 'GitHub 仓库');
            a.setAttribute('title', 'GitHub 仓库');
          }
        }
      }

      function schedule() {
        if (pending) return;
        pending = true;
        setTimeout(function () { pending = false; polish(); }, 100);
      }

      polish();
      document.addEventListener('DOMContentLoaded', polish);
      var observer = new MutationObserver(schedule);
      observer.observe(document.documentElement, { childList: true, subtree: true });
    })();
    """#

    private var window: NSWindow!
    private var webView: WKWebView!
    private var overlay: NSView!
    private var statusLabel: NSTextField!
    private var spinner: NSProgressIndicator!
    private var retryButton: NSButton!

    private var config = AppConfig(baseURL: "https://address.333186.xyz", startPath: "/zh-CN/", hideIPRegion: nil, ipRegionFallback: nil)
    private var configSource: URL?
    private var appURL: URL!
    private var readyURL: URL!
    private var baseHost = ""
    private var isLocal = false
    private var hideIPRegion = false
    private var ipRegionFallback = false
    private let ipDebug = IPDebugLogger()
    private var didLoadOnce = false
    private var autoRetryCount = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadConfig()
        buildMenu()
        buildWindow()
        start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private func loadConfig() {
        // 优先级：RAG_CONFIG 环境变量 > 应用旁边的 config.json（可分发/可覆盖）> 包内默认配置
        let bundleConfig = Bundle.main.resourceURL?.appendingPathComponent("config.json")
        let siblingConfig = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("config.json")
        let envConfig = ProcessInfo.processInfo.environment["RAG_CONFIG"].map { URL(fileURLWithPath: $0) }
        for candidate in [envConfig, siblingConfig, bundleConfig].compactMap({ $0 }) {
            if let data = try? Data(contentsOf: candidate),
               let parsed = try? JSONDecoder().decode(AppConfig.self, from: data) {
                config = parsed
                configSource = candidate
                break
            }
        }

        var components = URLComponents(string: config.baseURL) ?? URLComponents(string: "https://address.333186.xyz")!
        if let path = config.startPath, !path.isEmpty {
            components.path = path.hasPrefix("/") ? path : "/" + path
        }
        appURL = components.url!
        baseHost = components.host ?? ""
        isLocal = (baseHost == "127.0.0.1" || baseHost == "localhost")
        hideIPRegion = config.hideIPRegion ?? false
        ipRegionFallback = config.ipRegionFallback ?? false

        var ready = components
        ready.path = "/api/v1/ready"
        readyURL = ready.url
    }

    private func buildMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 真实地址生成器", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "隐藏", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let fileItem = NSMenuItem()
        mainMenu.addItem(fileItem)
        let fileMenu = NSMenu(title: "文件")
        fileMenu.addItem(withTitle: "重新加载", action: #selector(reloadPage), keyEquivalent: "r")
        fileMenu.addItem(withTitle: "强制刷新（忽略缓存）", action: #selector(forceReloadPage), keyEquivalent: "R")
        fileMenu.addItem(withTitle: "在浏览器中打开当前页面", action: #selector(openInBrowser), keyEquivalent: "O")
        fileMenu.addItem(NSMenuItem.separator())
        fileMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileItem.submenu = fileMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        let viewItem = NSMenuItem()
        mainMenu.addItem(viewItem)
        let viewMenu = NSMenu(title: "显示")
        viewMenu.addItem(withTitle: "放大", action: #selector(zoomIn), keyEquivalent: "+")
        viewMenu.addItem(withTitle: "缩小", action: #selector(zoomOut), keyEquivalent: "-")
        viewMenu.addItem(withTitle: "实际大小", action: #selector(actualSize), keyEquivalent: "0")
        viewMenu.addItem(NSMenuItem.separator())
        viewMenu.addItem(withTitle: "进入全屏", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        viewItem.submenu = viewMenu

        NSApp.mainMenu = mainMenu
    }

    private func buildWindow() {
        let frame = NSRect(x: 0, y: 0, width: 1180, height: 820)
        window = NSWindow(contentRect: frame,
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered,
                          defer: false)
        window.title = "真实地址生成器"
        window.minSize = NSSize(width: 960, height: 640)
        window.setFrameAutosaveName("MainWindow")
        window.center()
        window.isReleasedWhenClosed = false

        let container = NSView(frame: frame)
        window.contentView = container

        let wkConfig = WKWebViewConfiguration()
        wkConfig.websiteDataStore = .default()
        wkConfig.userContentController.addUserScript(
            WKUserScript(source: AppDelegate.chromePolishScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        if hideIPRegion {
            let source = """
            (function () {
              var style = document.createElement('style');
              style.textContent = '.ip-region-panel{display:none !important;}';
              (document.head || document.documentElement).appendChild(style);
            })();
            """
            wkConfig.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
            )
        }
        if ipRegionFallback {
            if ProcessInfo.processInfo.environment["RAG_DEBUG"] == "1" {
                wkConfig.userContentController.add(ipDebug, name: "ipDebug")
            }
            wkConfig.userContentController.addUserScript(
                WKUserScript(source: AppDelegate.ipRegionFallbackScript, injectionTime: .atDocumentStart, forMainFrameOnly: true)
            )
        }
        webView = WKWebView(frame: container.bounds, configuration: wkConfig)
        webView.autoresizingMask = [.width, .height]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsMagnification = true
        webView.isHidden = true
        container.addSubview(webView)

        overlay = NSView(frame: container.bounds)
        overlay.autoresizingMask = [.width, .height]
        overlay.wantsLayer = true
        overlay.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        container.addSubview(overlay)

        spinner = NSProgressIndicator()
        spinner.style = .spinning
        spinner.controlSize = .regular
        spinner.frame = NSRect(x: 0, y: 0, width: 26, height: 26)
        spinner.startAnimation(nil)
        overlay.addSubview(spinner)

        statusLabel = NSTextField(labelWithString: "正在连接云端…")
        statusLabel.font = NSFont.systemFont(ofSize: 15, weight: .medium)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.alignment = .center
        overlay.addSubview(statusLabel)

        retryButton = NSButton(title: "重试", target: self, action: #selector(retryClicked))
        retryButton.bezelStyle = .rounded
        retryButton.isHidden = true
        overlay.addSubview(retryButton)

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        layoutOverlay()
    }

    private func layoutOverlay() {
        guard let size = window?.contentView?.bounds.size else { return }
        let spinnerSize = spinner.frame.size
        spinner.setFrameOrigin(NSPoint(x: (size.width - spinnerSize.width) / 2,
                                       y: size.height / 2 + 10))
        statusLabel.sizeToFit()
        let labelSize = statusLabel.frame.size
        let labelWidth = min(max(labelSize.width, 260), size.width - 80)
        statusLabel.frame = NSRect(x: (size.width - labelWidth) / 2,
                                   y: size.height / 2 - 30,
                                   width: labelWidth,
                                   height: labelSize.height)
        retryButton.sizeToFit()
        let buttonSize = retryButton.frame.size
        retryButton.setFrameOrigin(NSPoint(x: (size.width - buttonSize.width) / 2,
                                           y: size.height / 2 - 70))
    }

    private func setStatus(_ text: String) {
        DispatchQueue.main.async {
            self.statusLabel.stringValue = text
            self.layoutOverlay()
        }
    }

    private func start() {
        if isLocal {
            startLocalStack()
        } else {
            setStatus("正在连接云端…")
            DispatchQueue.main.async { self.loadInterface(forceReload: true) }
        }
    }

    private func startLocalStack() {
        DispatchQueue.global(qos: .userInitiated).async {
            self.setStatus("正在启动本地服务…")

            let deployDir = ProcessInfo.processInfo.environment["RAG_DEPLOY_DIR"]
                ?? Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
                    .appendingPathComponent("deploy").path

            let script = """
            DEPLOY="\(deployDir)"
            if [ ! -f "$DEPLOY/docker-compose.yml" ]; then exit 2; fi
            DOCKER_BIN="/usr/local/bin/docker"
            [ -x "$DOCKER_BIN" ] || DOCKER_BIN="$(command -v docker)"
            if ! "$DOCKER_BIN" info >/dev/null 2>&1; then
              /usr/bin/open -a Docker
              for i in {1..60}; do
                sleep 2
                if "$DOCKER_BIN" info >/dev/null 2>&1; then break; fi
              done
            fi
            cd "$DEPLOY" || exit 1
            "$DOCKER_BIN" compose up -d >/dev/null 2>&1 || exit 1
            exit 0
            """

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = ["-c", script]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe

            do {
                try process.run()
            } catch {
                self.showFatalError("无法启动本地服务：\(error.localizedDescription)")
                return
            }
            process.waitUntilExit()

            if process.terminationStatus != 0 {
                self.showFatalError("Docker 没能正常启动。请确认 Docker Desktop 已安装，并且已经登录启动过。")
                return
            }

            self.setStatus("正在等待地址库就绪…")
            var ready = false
            for _ in 0..<90 {
                if let data = try? Data(contentsOf: self.readyURL),
                   let text = String(data: data, encoding: .utf8),
                   text.contains("ready") {
                    ready = true
                    break
                }
                Thread.sleep(forTimeInterval: 2)
            }

            DispatchQueue.main.async {
                if ready {
                    self.loadInterface(forceReload: true)
                } else {
                    self.showLoadError("服务启动超时。可以稍等一分钟再点一次，或查看 server 目录里的同步日志。")
                }
            }
        }
    }

    private func loadInterface(forceReload: Bool) {
        spinner.isHidden = false
        spinner.startAnimation(nil)
        retryButton.isHidden = true
        setStatus("正在加载界面…")
        webView.isHidden = false
        overlay.isHidden = false
        let policy: URLRequest.CachePolicy = forceReload ? .reloadIgnoringLocalCacheData : .useProtocolCachePolicy
        var request = URLRequest(url: appURL, cachePolicy: policy, timeoutInterval: 30)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        webView.load(request)
        window.makeFirstResponder(webView)
    }

    private func showLoadError(_ message: String) {
        DispatchQueue.main.async {
            self.spinner.stopAnimation(nil)
            self.spinner.isHidden = true
            self.statusLabel.stringValue = message
            self.retryButton.isHidden = false
            self.overlay.isHidden = false
            self.layoutOverlay()
        }
    }

    private func showFatalError(_ message: String) {
        DispatchQueue.main.async {
            self.spinner.stopAnimation(nil)
            self.spinner.isHidden = true
            self.statusLabel.stringValue = message
            self.retryButton.isHidden = false
            self.overlay.isHidden = false
            self.layoutOverlay()
        }
    }

    @objc private func retryClicked() {
        autoRetryCount = 0
        loadInterface(forceReload: true)
    }

    @objc private func reloadPage() {
        if webView.isHidden || webView.url == nil {
            loadInterface(forceReload: false)
        } else {
            webView.reload()
        }
    }

    @objc private func forceReloadPage() {
        loadInterface(forceReload: true)
    }

    @objc private func openInBrowser() {
        let url = webView.url ?? appURL!
        NSWorkspace.shared.open(url)
    }

    @objc private func zoomIn() {
        webView.pageZoom = min(webView.pageZoom + 0.1, 3.0)
    }

    @objc private func zoomOut() {
        webView.pageZoom = max(webView.pageZoom - 0.1, 0.5)
    }

    @objc private func actualSize() {
        webView.pageZoom = 1.0
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        didLoadOnce = true
        autoRetryCount = 0
        spinner.stopAnimation(nil)
        overlay.isHidden = true
        window.title = "真实地址生成器"
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationFailure(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleNavigationFailure(error)
    }

    private func handleNavigationFailure(_ error: Error) {
        let nsError = error as NSError
        if nsError.code == NSURLErrorCancelled { return }
        if didLoadOnce {
            window.title = "真实地址生成器（网络异常，可按 ⌘R 刷新）"
            return
        }
        if autoRetryCount < 2 {
            autoRetryCount += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self.loadInterface(forceReload: true)
            }
            setStatus("连接失败，正在自动重试（\(autoRetryCount)/2）…")
            return
        }
        showLoadError("无法连接云端服务，请检查网络后点击重试。\n\(nsError.localizedDescription)")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        didLoadOnce = false
        showLoadError("页面进程异常退出，点“重试”即可恢复。")
    }

    private func isApiDocsURL(_ url: URL) -> Bool {
        let path = url.path.lowercased()
        return path == "/api" || path.hasPrefix("/api/") ||
            path.hasPrefix("/zh-cn/api") || path.hasPrefix("/en/api")
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        if isApiDocsURL(url) {
            decisionHandler(.cancel)
            return
        }
        // 子页面（例如内嵌 Google 地图）一律允许在应用内加载，不能当成外部链接丢给浏览器
        if let frame = navigationAction.targetFrame, !frame.isMainFrame {
            decisionHandler(.allow)
            return
        }
        if url.scheme == "about" || url.scheme == "data" || url.scheme == "blob" {
            decisionHandler(.allow)
            return
        }
        // 只有用户主动点击的主框架外部链接才交给系统浏览器
        if navigationAction.navigationType != .linkActivated {
            decisionHandler(.allow)
            return
        }
        if let host = url.host, host == baseHost || host == "127.0.0.1" || host == "localhost" {
            decisionHandler(.allow)
            return
        }
        NSWorkspace.shared.open(url)
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        if isApiDocsURL(url) { return nil }
        if let host = url.host, host == baseHost || host == "127.0.0.1" || host == "localhost" {
            webView.load(navigationAction.request)
        } else if url.scheme == "http" || url.scheme == "https" {
            NSWorkspace.shared.open(url)
        }
        return nil
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
