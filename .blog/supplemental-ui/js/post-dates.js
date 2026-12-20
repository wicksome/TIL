// Show post dates as YYYY-MM-DD in the reader's local timezone.
// The original datetime (which may include a time and offset) stays in the
// datetime attribute; only the visible text is converted.
(function () {
  function pad(n) {
    return String(n).padStart(2, "0");
  }

  function formatLocalDate(raw) {
    if (/^\d{4}-\d{2}-\d{2}$/.test(raw)) return raw;
    // Accept "YYYY-MM-DD HH:MM(:SS)? (+HH:MM)?" as well as ISO "T" form.
    var normalized = raw.replace(/^(\d{4}-\d{2}-\d{2})[ ]/, "$1T").replace(/ ([+-]\d{2}:?\d{2}|Z)$/, "$1");
    var d = new Date(normalized);
    if (isNaN(d.getTime())) {
      var m = raw.match(/^\d{4}-\d{2}-\d{2}/);
      return m ? m[0] : raw;
    }
    return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate());
  }

  function apply() {
    document.querySelectorAll("time.post-date[datetime]").forEach(function (el) {
      var raw = (el.getAttribute("datetime") || "").trim();
      if (raw) el.textContent = formatLocalDate(raw);
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", apply);
  } else {
    apply();
  }
})();
