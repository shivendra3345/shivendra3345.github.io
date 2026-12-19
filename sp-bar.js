/* SP Solutions network bar.
   One file, shared by every site on spsolutions.tech. Edit SITES below to add or
   rename a site; every page that loads this file updates automatically.
   Load it as the first thing inside <body>:
     main site:  <script src="/sp-bar.js"></script>
     sub-sites:  <script src="https://spsolutions.tech/sp-bar.js"></script> */
(function () {
  "use strict";
  var ROOT = "https://spsolutions.tech";
  var SITES = [
    { name: "LOOP", href: "/", desc: "Helpdesk, CRM and Migrate for SharePoint",
      match: function (p) { return p === "/" || p === "/index.html" || p.indexOf("/loop-") === 0 || p.indexOf("/sharepoint-2016-to-subscription") === 0; } },
    { name: "Spark Lab", href: "/spark-lab/", desc: "500+ science projects for kids",
      match: function (p) { return p.indexOf("/spark-lab") === 0; } },
    { name: "SP Toolbox", href: "/pdf-tools/", desc: "Free PDF and image tools",
      match: function (p) { return p.indexOf("/pdf-tools") === 0; } },
    { name: "IT Roadmap", href: "/index-3.html", desc: "Plan and level up your IT career",
      match: function (p) { return p.indexOf("/index-3") === 0; } },
    { name: "About", href: "/about.html", desc: "SharePoint and Power Platform consulting", footer: false,
      match: function (p) { return p.indexOf("/about") === 0; } }
  ];
  var PRODUCTS = [
    { name: "LOOP Helpdesk", href: "/", match: function (p) { return p === "/" || p === "/index.html" || p.indexOf("/loop-helpdesk") === 0; } },
    { name: "LOOP CRM", href: "/loop-crm.html", match: function (p) { return p.indexOf("/loop-crm") === 0; } },
    { name: "LOOP Migrate", href: "/index.html#migrate", match: function (p) { return p.indexOf("/sharepoint-2016-to-subscription") === 0; } }
  ];
  if (document.getElementById("sp-bar")) return;
  var path = location.pathname || "/";

  var css =
    "#sp-bar{background:#0A1326;border-bottom:1px solid rgba(255,255,255,.08);font:500 13px/1 system-ui,-apple-system,'Segoe UI',Roboto,sans-serif;position:relative;z-index:60}" +
    "#sp-bar .spb-in{max-width:1160px;margin:0 auto;padding:0 16px;display:flex;align-items:center;gap:4px;min-height:38px;overflow-x:auto;scrollbar-width:none}" +
    "#sp-bar .spb-in::-webkit-scrollbar{display:none}" +
    "#sp-bar a{color:#B9C6DC;text-decoration:none;white-space:nowrap;padding:12px 10px;display:inline-flex;align-items:center;gap:7px;border:0;margin:0}" +
    "#sp-bar a:hover{color:#fff}" +
    "#sp-bar a[aria-current=page]{color:#fff;box-shadow:inset 0 -2px 0 #FFB020}" +
    "#sp-bar .spb-brand{color:#fff;font-weight:700;padding-left:0;margin-right:10px}" +
    "#sp-bar .spb-dot{width:8px;height:8px;border-radius:50%;background:#FFB020;flex:none}" +
    "#sp-bar a:focus-visible,#sp-foot a:focus-visible{outline:2px solid #FFB020;outline-offset:-2px;border-radius:4px}" +
    "#sp-foot{background:#0A1326;color:#8FA3C4;font:400 14px/1.5 system-ui,-apple-system,'Segoe UI',Roboto,sans-serif;padding:28px 16px;border-top:1px solid rgba(255,255,255,.08)}" +
    "#sp-foot .spf-in{max-width:1160px;margin:0 auto}" +
    "#sp-foot p{margin:0 0 14px;color:#fff;font-weight:600}" +
    "#sp-foot ul{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:10px}" +
    "#sp-foot a{display:block;text-decoration:none;color:#fff;font-weight:600;padding:12px 14px;border:1px solid rgba(255,255,255,.12);border-radius:10px}" +
    "#sp-foot a:hover{border-color:#FFB020}" +
    "#sp-foot a span{display:block;font-weight:400;color:#8FA3C4;font-size:13px;margin-top:2px}" +
    "#sp-foot a[aria-current=page]{border-color:rgba(255,176,32,.5)}" +
    "#sp-foot .spf-copy{margin:18px 0 0;padding-top:14px;border-top:1px solid rgba(255,255,255,.08);font-size:13px;color:#8FA3C4}" +
    "@media (max-width:520px){#sp-bar .spb-brand span{display:none}#sp-bar .spb-brand{margin-right:2px}}" +
    "@media (max-width:760px){#sp-bar .spb-in{-webkit-mask-image:linear-gradient(90deg,#000 82%,transparent);mask-image:linear-gradient(90deg,#000 82%,transparent)}#sp-bar .spb-in.spb-end{-webkit-mask-image:none;mask-image:none}}" +
    ".lp-tabs{display:flex;gap:4px;align-items:center;margin:0 0 0 18px;flex:none}" +
    ".lp-tabs a{color:#cbd5e8;text-decoration:none;font:600 14px/1 system-ui,-apple-system,'Segoe UI',Roboto,sans-serif;padding:9px 13px;border-radius:999px;white-space:nowrap;border:1px solid transparent}" +
    ".lp-tabs a:hover{color:#fff;background:rgba(255,255,255,.08)}" +
    ".lp-tabs a[aria-current=page]{color:#0A1326;background:#FFB020}" +
    "@media (max-width:1100px){.lp-tabs{margin-left:10px}.lp-tabs a{padding:8px 10px;font-size:13px}}" +
    "@media (max-width:860px){.lp-tabs{order:5;flex-basis:100%;margin:6px 0 0;overflow-x:auto}}" +
    ".nav.lp-wrap .nav-inner{flex-wrap:wrap;row-gap:0}" +
    ".nav.lp-wrap .lp-tabs{order:9;flex-basis:100%;margin:0 0 10px;padding:0;overflow-x:auto}" +
    "@media (min-width:901px){.nav.lp-wrap .nav-inner{gap:12px}.nav.lp-wrap .nav-links{gap:14px}.nav.lp-wrap .nav-links a{font-size:14px}.nav.lp-wrap .btn-dl .long{display:none}}" +
    "@media print{#sp-bar,#sp-foot{display:none!important}}";

  function link(s, cls, inner) {
    var a = document.createElement("a");
    a.href = ROOT + s.href;
    if (cls) a.className = cls;
    if (s.match(path)) a.setAttribute("aria-current", "page");
    a.innerHTML = inner;
    return a;
  }
  function esc(t) { return String(t).replace(/[&<>"]/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]; }); }

  var style = document.createElement("style");
  style.textContent = css;
  (document.head || document.documentElement).appendChild(style);

  // top bar
  var bar = document.createElement("nav");
  bar.id = "sp-bar";
  bar.setAttribute("aria-label", "SP Solutions sites");
  var inner = document.createElement("div");
  inner.className = "spb-in";
  var brand = document.createElement("a");
  brand.href = ROOT + "/";
  brand.className = "spb-brand";
  brand.innerHTML = '<i class="spb-dot" aria-hidden="true"></i><span>SP Solutions</span>';
  brand.setAttribute("aria-label", "SP Solutions home");
  inner.appendChild(brand);
  SITES.forEach(function (s) { inner.appendChild(link(s, "", esc(s.name))); });
  bar.appendChild(inner);
  function addBar() { if (document.body && !bar.parentNode) document.body.insertBefore(bar, document.body.firstChild); }
  addBar();
  // phones: bring the current site into view, and drop the fade once scrolled to the end
  var cur = inner.querySelector("[aria-current=page]");
  if (cur && inner.scrollWidth > inner.clientWidth) inner.scrollLeft = Math.max(0, cur.offsetLeft - 60);
  function edge() { inner.classList.toggle("spb-end", inner.scrollLeft + inner.clientWidth >= inner.scrollWidth - 4); }
  inner.addEventListener("scroll", edge, { passive: true });
  setTimeout(edge, 0);

  // LOOP product tabs: shown in the page's own header, next to its brand
  function addProducts() {
    var b = document.querySelector("header .brand");
    if (!b || document.getElementById("lp-tabs") || !PRODUCTS.some(function (x) { return x.match(path); })) return;
    var cur = PRODUCTS.filter(function (x) { return x.match(path); })[0];
    b.textContent = cur.name;
    b.setAttribute("href", cur.href);
    if (cur.name === "LOOP Helpdesk" && b.insertAdjacentHTML) b.insertAdjacentHTML("afterbegin", "<i></i>");
    var t = document.createElement("nav");
    t.id = "lp-tabs"; t.className = "lp-tabs"; t.setAttribute("aria-label", "LOOP products");
    PRODUCTS.forEach(function (x) {
      var a = document.createElement("a");
      a.href = x.href; a.textContent = x.name;
      if (x === cur) a.setAttribute("aria-current", "page");
      t.appendChild(a);
    });
    var hd = b.closest("header");
    if (hd && hd.classList.contains("nav")) { hd.classList.add("lp-wrap"); }
    else { b.style.marginRight = "0"; t.style.marginRight = "auto"; }
    b.parentNode.insertBefore(t, b.nextSibling);
  }

  // footer row
  function addFoot() {
    addBar();
    addProducts();
    if (document.getElementById("sp-foot")) return;
    var f = document.createElement("aside");
    f.id = "sp-foot";
    f.setAttribute("aria-label", "More from SP Solutions");
    var html = '<div class="spf-in"><p>More from SP Solutions</p><ul></ul></div>';
    f.innerHTML = html;
    var ul = f.querySelector("ul");
    SITES.forEach(function (s) {
      if (s.footer === false) return;
      var li = document.createElement("li");
      li.appendChild(link(s, "", esc(s.name) + "<span>" + (s.match(path) ? "You're here" : esc(s.desc)) + "</span>"));
      ul.appendChild(li);
    });
    var copy = document.createElement("p");
    copy.className = "spf-copy";
    copy.textContent = "\u00A9 " + new Date().getFullYear() + " SP Solutions. All rights reserved. Content and code on spsolutions.tech may not be copied or republished without permission.";
    f.querySelector(".spf-in").appendChild(copy);
    document.body.appendChild(f);
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", addFoot);
  else addFoot();
})();
