// Measures of the website controls of an HTML page, posted to the parent
// frame as JSON: the navbar menus, the search overlay, the listing categories
// and the bar that replaces the sidebar on a narrow screen. Each part is
// measured only when the page has it. Run by measure() in html.sh.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil
window.addEventListener("load", () => {
  const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
  const key = (el, name) => el.dispatchEvent(new KeyboardEvent("keydown", { key: name, bubbles: true, cancelable: true }));
  const shown = (el) => Boolean(el) && el.getClientRects().length > 0;

  const measureMenus = async (out) => {
    out.menus = [];
    for (const toggle of document.querySelectorAll("#quarto-header .dropdown-toggle")) {
      if (!shown(toggle)) continue;
      const menu = { role: toggle.getAttribute("role") };
      toggle.focus();
      key(toggle, " ");
      await wait(200);
      menu.openedBySpace = toggle.getAttribute("aria-expanded") === "true";
      if (menu.openedBySpace) {
        key(toggle, "Escape");
        await wait(200);
      }
      out.menus.push(menu);
    }
  };

  const measureSearch = async (out) => {
    const trigger = [...document.querySelectorAll(".aa-DetachedSearchButton")].find(shown);
    if (!trigger) return;
    const behind = (overlay) => [...document.body.children].filter((el) => el !== overlay && el.tagName !== "SCRIPT");
    trigger.focus();
    trigger.click();
    await wait(500);
    const overlay = document.querySelector(".aa-DetachedOverlay");
    const container = overlay && overlay.querySelector(".aa-DetachedContainer");
    out.search = {
      opened: Boolean(container),
      role: container && container.getAttribute("role"),
      modal: container && container.getAttribute("aria-modal"),
      name: container && container.getAttribute("aria-label"),
      quartoName: JSON.parse(document.getElementById("quarto-search-options")?.textContent || "{}").language?.["search-label"],
      behindInert: Boolean(overlay) && behind(overlay).every((el) => el.inert),
      status: Boolean(container && container.querySelector('[role="status"]')),
      submitTabindex: container && container.querySelector(".aa-SubmitButton")?.getAttribute("tabindex"),
    };
    const input = overlay && overlay.querySelector(".aa-Input");
    if (input) key(input, "Escape");
    await wait(500);
    out.search.closed = !document.querySelector(".aa-DetachedOverlay");
    out.search.focusBack = document.activeElement === trigger;
    out.search.inertLeft = [...document.body.children].some((el) => el.inert);
    // A result taken closes the overlay too. Search results need a server,
    // so the measure adds a stand-in result to the open overlay and clicks it.
    trigger.click();
    await wait(500);
    const reopened = document.querySelector(".aa-DetachedOverlay");
    const panel = reopened && (reopened.querySelector(".aa-Panel") || reopened.querySelector(".aa-DetachedContainer"));
    if (panel) {
      const item = document.createElement("div");
      item.className = "aa-Item";
      item.tabIndex = -1;
      panel.append(item);
      item.focus();
      item.click();
      document.activeElement.blur();
      reopened.remove();
      await wait(300);
      out.search.focusAfterResult = document.activeElement === trigger ? "trigger" : "kept";
      // Enter on another control, with a result selected, takes no result.
      trigger.click();
      await wait(500);
      const third = document.querySelector(".aa-DetachedOverlay");
      const cancel = third && third.querySelector(".aa-DetachedCancelButton");
      const host = third && (third.querySelector(".aa-Panel") || third.querySelector(".aa-DetachedContainer"));
      if (cancel && host) {
        const selected = document.createElement("div");
        selected.className = "aa-Item";
        selected.setAttribute("aria-selected", "true");
        host.append(selected);
        cancel.focus();
        key(cancel, "Enter");
        document.activeElement.blur();
        third.remove();
        await wait(300);
        out.search.focusAfterCancel = document.activeElement === trigger ? "trigger" : "lost";
      }
    }
  };

  const measureListing = async (out) => {
    const categories = [...document.querySelectorAll(".quarto-listing-category .category, .listing-category")];
    if (!categories.length) return;
    const fact = (el) => ({
      inList: Boolean(el.closest(".quarto-listing-category")),
      role: el.getAttribute("role"),
      tabindex: el.getAttribute("tabindex"),
      pressed: el.getAttribute("aria-pressed"),
      active: el.classList.contains("active"),
    });
    out.listing = { categories: categories.map(fact) };
    const target = categories.find((el) => el.closest(".quarto-listing-category") && el.dataset.category && !el.classList.contains("active"));
    if (target) {
      target.focus();
      key(target, "Enter");
      await wait(300);
      out.listing.enter = fact(target);
    }
  };

  const measureSidebarBar = async (out) => {
    const bar = document.querySelector("nav.quarto-secondary-nav");
    if (!shown(bar)) return;
    const area = bar.querySelector('a[data-bs-toggle="collapse"]:not([href])');
    const button = bar.querySelector("button.quarto-btn-toggle");
    const glass = document.getElementById("quarto-sidebar-glass");
    const expanded = () => ({
      area: area && area.getAttribute("aria-expanded"),
      glass: glass && glass.getAttribute("aria-expanded"),
      button: button && button.getAttribute("aria-expanded"),
    });
    out.sidebarBar = { role: bar.getAttribute("role"), label: bar.getAttribute("aria-label"), glassPresent: Boolean(glass) };
    if (!area) return;
    area.click();
    await wait(800);
    out.sidebarBar.open = expanded();
    area.click();
    await wait(800);
    out.sidebarBar.closed = expanded();
  };

  setTimeout(async () => {
    const out = { width: window.innerWidth };
    await measureMenus(out);
    await measureSearch(out);
    await measureListing(out);
    await measureSidebarBar(out);
    parent.postMessage(JSON.stringify(out), "*");
  }, 300);
});
