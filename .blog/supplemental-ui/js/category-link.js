// On article pages (/til/<category>/...), add a link back to that
// category's post list at the top and bottom of the article.
(function () {
  var m = window.location.pathname.match(/^\/til\/([^/]+)\//);
  if (!m) return;
  var category = decodeURIComponent(m[1]);
  var slug = category.trim().toLowerCase().replace(/ /g, '-')
    .replace(/[^0-9a-z\-_가-힣]/g, '') || 'misc';
  var doc = document.querySelector('.doc');
  if (!doc) return;

  function makeLink(extraClass) {
    var a = document.createElement('a');
    a.className = 'category-back-link ' + extraClass;
    a.href = '/categories/' + slug + '.html';
    a.textContent = '← ' + category + ' 글 목록';
    return a;
  }

  var title = doc.querySelector('h1.page');
  var top = makeLink('is-top');
  if (title && title.nextSibling) {
    doc.insertBefore(top, title.nextSibling);
  } else {
    doc.insertBefore(top, doc.firstChild);
  }
  doc.appendChild(makeLink('is-bottom'));
})();
