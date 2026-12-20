// Spotlight-style search modal (Ctrl/Cmd+K or the header search icon).
// Uses Fuse.js for fuzzy matching over /search-index.json, with a plain
// substring fallback if the CDN copy fails to load.
(function () {
  var FUSE_CDN = 'https://cdn.jsdelivr.net/npm/fuse.js@7.0.0/dist/fuse.min.js';
  var overlay = null;
  var input = null;
  var list = null;
  var fuse = null;
  var indexData = null;
  var results = [];
  var selected = 0;
  var loading = null;

  function escapeHtml(s) {
    return String(s == null ? '' : s)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function buildModal() {
    overlay = document.createElement('div');
    overlay.className = 'search-overlay';
    overlay.hidden = true;
    overlay.innerHTML =
      '<div class="search-modal" role="dialog" aria-modal="true" aria-label="검색">' +
        '<div class="search-modal-head">' +
          '<span class="search-modal-icon" aria-hidden="true">⌕</span>' +
          '<input class="search-modal-input" type="search" placeholder="글 검색" aria-label="글 검색" autocomplete="off">' +
          '<kbd class="search-modal-esc">esc</kbd>' +
        '</div>' +
        '<div class="search-modal-results" role="listbox"></div>' +
        '<div class="search-modal-foot">↑↓ 이동 · Enter 열기 · Esc 닫기</div>' +
      '</div>';
    document.body.appendChild(overlay);
    input = overlay.querySelector('.search-modal-input');
    list = overlay.querySelector('.search-modal-results');
    overlay.addEventListener('mousedown', function (e) {
      if (e.target === overlay) close();
    });
    input.addEventListener('input', function () { search(input.value); });
    input.addEventListener('keydown', onInputKeydown);
  }

  function loadFuse() {
    if (window.Fuse) return Promise.resolve(window.Fuse);
    return new Promise(function (resolve) {
      var s = document.createElement('script');
      s.src = FUSE_CDN;
      s.onload = function () { resolve(window.Fuse || null); };
      s.onerror = function () { resolve(null); };
      document.head.appendChild(s);
    });
  }

  function loadIndex() {
    if (loading) return loading;
    loading = Promise.all([
      fetch('/search-index.json').then(function (r) { return r.json(); }).catch(function () { return []; }),
      loadFuse()
    ]).then(function (pair) {
      indexData = pair[0] || [];
      var Fuse = pair[1];
      if (Fuse) {
        fuse = new Fuse(indexData, {
          keys: [
            { name: 'title', weight: 2 },
            { name: 'category', weight: 1 },
            { name: 'path', weight: 0.5 }
          ],
          threshold: 0.4,
          ignoreLocation: true
        });
      }
      return indexData;
    });
    return loading;
  }

  function search(q) {
    q = q.trim();
    if (!q) {
      results = [];
      render('<div class="search-modal-empty">검색어를 입력하세요</div>');
      return;
    }
    loadIndex().then(function () {
      if (input.value.trim() !== q) return; // stale query
      if (fuse) {
        results = fuse.search(q, { limit: 12 }).map(function (r) { return r.item; });
      } else {
        var needle = q.toLowerCase();
        results = indexData.filter(function (it) {
          return (it.title + ' ' + it.category + ' ' + it.path).toLowerCase().indexOf(needle) !== -1;
        }).slice(0, 12);
      }
      selected = 0;
      renderResults();
    });
  }

  function render(html) { list.innerHTML = html; }

  function renderResults() {
    if (!results.length) {
      render('<div class="search-modal-empty">결과가 없습니다</div>');
      return;
    }
    render(results.map(function (it, i) {
      return '<a class="search-result' + (i === selected ? ' is-selected' : '') +
        '" role="option" data-index="' + i + '" href="' + escapeHtml(it.url) + '">' +
        '<span class="search-result-title">' + escapeHtml(it.title) + '</span>' +
        '<span class="search-result-meta">' + escapeHtml(it.category) + '</span></a>';
    }).join(''));
    list.querySelectorAll('.search-result').forEach(function (el) {
      el.addEventListener('mousemove', function () {
        selected = Number(el.getAttribute('data-index'));
        highlight();
      });
    });
  }

  function highlight() {
    list.querySelectorAll('.search-result').forEach(function (el, i) {
      el.classList.toggle('is-selected', i === selected);
      if (i === selected) el.scrollIntoView({ block: 'nearest' });
    });
  }

  function onInputKeydown(e) {
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      e.preventDefault();
      if (!results.length) return;
      selected = (selected + (e.key === 'ArrowDown' ? 1 : -1) + results.length) % results.length;
      highlight();
    } else if (e.key === 'Enter') {
      if (results[selected]) window.location.href = results[selected].url;
    } else if (e.key === 'Escape') {
      close();
    }
  }

  function open() {
    if (!overlay) buildModal();
    overlay.hidden = false;
    document.body.classList.add('search-open');
    input.value = '';
    results = [];
    render('<div class="search-modal-empty">검색어를 입력하세요</div>');
    loadIndex();
    input.focus();
  }

  function close() {
    if (!overlay) return;
    overlay.hidden = true;
    document.body.classList.remove('search-open');
  }

  function isOpen() { return overlay && !overlay.hidden; }

  document.addEventListener('keydown', function (e) {
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
      e.preventDefault();
      isOpen() ? close() : open();
    } else if (e.key === 'Escape' && isOpen()) {
      close();
    }
  });

  var button = document.getElementById('site-search-button');
  if (button) button.addEventListener('click', open);
})();
