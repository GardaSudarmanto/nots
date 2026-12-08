// Analitik situs (docs/11 §3): GA4 hanya dimuat bila ID diisi saat deploy.
// Event: click_download, view_pricing, faq_open. Tanpa cookie lain.
(function () {
  var GA_ID = ""; // mis. "G-XXXXXXX" — isi saat project produksi siap.
  function track(name, params) {
    if (window.gtag) window.gtag("event", name, params || {});
  }
  if (GA_ID) {
    var s = document.createElement("script");
    s.async = true;
    s.src = "https://www.googletagmanager.com/gtag/js?id=" + GA_ID;
    document.head.appendChild(s);
    window.dataLayer = window.dataLayer || [];
    window.gtag = function () { window.dataLayer.push(arguments); };
    window.gtag("js", new Date());
    window.gtag("config", GA_ID, { anonymize_ip: true });
  }
  document.querySelectorAll("[data-event]").forEach(function (el) {
    el.addEventListener("click", function () {
      track(el.getAttribute("data-event"), { location: el.getAttribute("data-location") || "" });
    });
  });
  document.querySelectorAll("details").forEach(function (d, i) {
    d.addEventListener("toggle", function () { if (d.open) track("faq_open", { index: i }); });
  });
  var pricing = document.getElementById("harga");
  if (pricing && "IntersectionObserver" in window) {
    var seen = false;
    new IntersectionObserver(function (entries) {
      if (!seen && entries[0].isIntersecting) { seen = true; track("view_pricing"); }
    }, { threshold: 0.4 }).observe(pricing);
  }
})();
