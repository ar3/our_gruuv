/* Phase 1 locked reference — content-first (B) chrome only */
(function () {
  function qs(sel, root) {
    return (root || document).querySelector(sel);
  }

  function qsa(sel, root) {
    return Array.from((root || document).querySelectorAll(sel));
  }

  function showPage(pageId) {
    qsa(".proto-page").forEach(function (el) {
      el.classList.toggle("active", el.dataset.page === pageId);
    });
    qsa("[data-nav]").forEach(function (el) {
      el.classList.toggle("active", el.dataset.nav === pageId);
    });
    document.body.dataset.page = pageId;
    window.location.hash = pageId;
  }

  function currentPage() {
    var hash = (window.location.hash || "#home").replace("#", "");
    return hash || "home";
  }

  document.addEventListener("click", function (e) {
    var nav = e.target.closest("[data-nav]");
    if (nav && nav.dataset.nav) {
      e.preventDefault();
      showPage(nav.dataset.nav);
      var drawer = qs(".proto-drawer");
      var backdrop = qs(".proto-backdrop");
      if (drawer) drawer.classList.remove("open");
      if (backdrop) backdrop.classList.remove("show");
    }
  });

  document.addEventListener("click", function (e) {
    var openBtn = e.target.closest("[data-open-menu]");
    var closeBtn = e.target.closest("[data-close-menu]");
    var backdrop = e.target.closest(".proto-backdrop");
    var drawer = qs(".proto-drawer");
    var bd = qs(".proto-backdrop");
    if (!drawer) return;

    if (openBtn) {
      drawer.classList.add("open");
      if (bd) bd.classList.add("show");
    }
    if (closeBtn || backdrop) {
      drawer.classList.remove("open");
      if (bd) bd.classList.remove("show");
    }
  });

  document.addEventListener("click", function (e) {
    var back = e.target.closest("[data-proto-back]");
    if (!back) return;
    e.preventDefault();
    if (window.history.length > 1) {
      window.history.back();
    } else {
      showPage("home");
    }
  });

  document.addEventListener("DOMContentLoaded", function () {
    showPage(currentPage());
  });

  window.addEventListener("hashchange", function () {
    showPage(currentPage());
  });
})();
