// docsify 設定：直接讀取 repository 內的 Markdown，不需要建置步驟
(function () {
  var mermaidReady, seq = 0;
  function loadMermaid() {              // 檔案約 3 MB，有圖的頁面才載入
    return mermaidReady || (mermaidReady = new Promise(function (ok, fail) {
      var s = document.createElement('script');
      s.src = 'assets/vendor/mermaid.min.js';
      s.onload = function () { mermaid.initialize({ startOnLoad: false, theme: 'dark' }); ok(); };
      s.onerror = fail;
      document.head.appendChild(s);
    }));
  }
  function escapeHtml(t) { return t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); }
  // 與 GitHub 相同的標題錨點規則，讓 GitHub 與網站共用同一組連結
  function slug(t) { return t.trim().toLowerCase().replace(/[^\p{L}\p{N}\p{M}_\- ]/gu, '').replace(/ /g, '-'); }

  function plugin(hook, vm) {
    hook.beforeEach(function (md) {
      var fenced = false;
      return md.split('\n').map(function (l) {
        if (/^\s*(```|~~~)/.test(l)) { fenced = !fenced; return l; }
        if (fenced) return l;
        // 表格與清單中的 [ ]、[x] 顯示為方框
        l = l.replace(/(\||^\s*-) \[ \](?= )/g, '$1 ☐').replace(/(\||^\s*-) \[x\](?= )/gi, '$1 ☑');
        // 粗體緊鄰全形標點時，內建解析器會漏掉，先轉成 <strong>；行內程式碼不處理
        var codes = [];
        l = l.replace(/`[^`]+`/g, function (c) { return '\u0001' + (codes.push(c) - 1) + '\u0002'; });
        l = l.replace(/\*\*(\S(?:.*?\S)??)\*\*/g, '<strong>$1</strong>');
        return l.replace(/\u0001(\d+)\u0002/g, function (_, i) { return codes[i]; });
      }).join('\n');
    });
    hook.doneEach(function () {
      document.querySelectorAll('.markdown-section a[href^="#/"]').forEach(function (a) {
        var h = a.getAttribute('href');          // 腳本不是 Markdown 頁面，直接開啟檔案
        if (/\.sql$/.test(h)) { a.href = h.slice(2); a.target = '_blank'; }
      });
      document.querySelectorAll('.markdown-section table').forEach(function (t) {
        var d = document.createElement('div');
        d.className = 'table-wrap'; t.parentNode.insertBefore(d, t); d.appendChild(t);
      });
      var id = vm.route.query.id;
      if (id && !document.getElementById(id)) {
        id = decodeURIComponent(id);
        var h = [].find.call(document.querySelectorAll('.markdown-section :is(h1,h2,h3,h4)'), function (e) { return slug(e.textContent) === id; });
        if (h) setTimeout(function () { h.scrollIntoView(); }, 50);
      }
      var ds = [].slice.call(document.querySelectorAll('pre.diagram'));
      if (ds.length) loadMermaid().then(function () {
        return ds.reduce(function (p, el) {
          return p.then(function () { return mermaid.render('diagram' + (++seq), el.textContent); })
                  .then(function (r) { var d = document.createElement('div'); d.className = 'diagram'; d.innerHTML = r.svg; el.replaceWith(d); })
                  .catch(function () { el.classList.add('failed'); });   // 失敗時保留原始文字
        }, Promise.resolve());
      });
    });
  }

  window.$docsify = {
    name: 'Oracle DBA 知識庫',
    nameLink: '#/',
    homepage: 'README.md',
    relativePath: true,
    loadSidebar: true,
    alias: { '/.*/_sidebar.md': '/_sidebar.md' },
    subMaxLevel: 0,
    auto2top: true,
    notFoundPage: false,
    search: { placeholder: '搜尋名詞或指令', noData: '找不到結果', depth: 3, paths: 'auto' },
    markdown: {
      renderer: {
        code: function (code, lang) {
          if (lang === 'mermaid') return '<pre class="diagram">' + escapeHtml(code) + '</pre>';
          return this.origin.code.apply(this, arguments);
        }
      }
    },
    plugins: [plugin]
  };
})();
