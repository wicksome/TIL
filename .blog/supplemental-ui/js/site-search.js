(function () {
  var input = document.getElementById('site-search-input');
  var box = document.getElementById('site-search-results');
  if (!input || !box) return;
  var index = null;
  function load() {
    if (index) return Promise.resolve(index);
    return fetch('/search-index.json')
      .then(function (r) { return r.json(); })
      .then(function (data) { index = data; return data; })
      .catch(function () { return []; });
  }
  function render(items) {
    if (!items.length) { box.innerHTML = ''; box.style.display = 'none'; return; }
    box.innerHTML = items.slice(0, 12).map(function (it) {
      return '<a href="' + it.url + '" style="display:block;padding:8px 12px;color:#1a1a1a;text-decoration:none;border-bottom:1px solid #eef1f4">' +
        '<span style="font-weight:600">' + it.title + '</span>' +
        '<span style="color:#8a94a3;font-size:12px"> ' + it.category + '</span></a>';
    }).join('');
    box.style.display = 'block';
  }
  input.addEventListener('input', function () {
    var q = input.value.trim().toLowerCase();
    if (q.length < 2) { render([]); return; }
    load().then(function (data) {
      render(data.filter(function (it) {
        return (it.title + ' ' + it.category + ' ' + it.path).toLowerCase().indexOf(q) !== -1;
      }));
    });
  });
  document.addEventListener('click', function (e) {
    if (!box.contains(e.target) && e.target !== input) box.style.display = 'none';
  });
  document.addEventListener('keydown', function (e) {
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
      e.preventDefault(); input.focus();
    }
  });
})();
