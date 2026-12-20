// Floating table of contents built from the article's h2/h3 headings.
// Desktop: fixed panel on the right that follows scroll (scrollspy).
// Smaller screens: a collapsed "목차" button that toggles the panel.
(function () {
  var doc = document.querySelector('.doc');
  if (!doc) return;
  // Listing pages (home, pagination, categories, tags, tools) render post
  // titles as h2s, which would otherwise be picked up as TOC entries.
  // The floating TOC is only for individual article pages.
  if (doc.querySelector('.post-list, .tag-cloud, .tool-cards')) return;
  var path = window.location.pathname;
  if (path === '/' || /^\/(page|categories|tags)(\/|$)/.test(path) ||
      /^\/(categories|tags|tools|about|privacy|pages)\.html$/.test(path)) return;
  var headings = Array.prototype.slice.call(doc.querySelectorAll('h2, h3'))
    .filter(function (h) {
      return h.textContent.trim() && !h.closest('.post-list, .post-item');
    });
  if (headings.length < 3) return;

  headings.forEach(function (h, i) {
    if (!h.id) h.id = 'section-' + i;
  });

  var nav = document.createElement('nav');
  nav.className = 'floating-toc';
  nav.setAttribute('aria-label', '목차');
  var html = '<button type="button" class="floating-toc-toggle" aria-expanded="false">목차</button>' +
    '<div class="floating-toc-panel"><div class="floating-toc-title">목차</div><ul>';
  headings.forEach(function (h) {
    var level = h.tagName === 'H3' ? ' is-h3' : '';
    var text = h.textContent.replace(/§/g, '').trim();
    html += '<li class="floating-toc-item' + level + '"><a href="#' + h.id + '">' +
      text.replace(/&/g, '&amp;').replace(/</g, '&lt;') + '</a></li>';
  });
  html += '</ul></div>';
  nav.innerHTML = html;
  document.body.appendChild(nav);

  var toggle = nav.querySelector('.floating-toc-toggle');
  toggle.addEventListener('click', function () {
    var open = nav.classList.toggle('is-open');
    toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
  });
  nav.querySelectorAll('a').forEach(function (a) {
    a.addEventListener('click', function () {
      nav.classList.remove('is-open');
      toggle.setAttribute('aria-expanded', 'false');
    });
  });

  var links = Array.prototype.slice.call(nav.querySelectorAll('.floating-toc-item a'));
  function onScroll() {
    var current = 0;
    headings.forEach(function (h, i) {
      if (h.getBoundingClientRect().top <= 120) current = i;
    });
    links.forEach(function (a, i) {
      a.parentNode.classList.toggle('is-active', i === current);
    });
  }
  document.addEventListener('scroll', onScroll, { passive: true });
  onScroll();
})();
