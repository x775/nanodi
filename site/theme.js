// Light/dark toggle in the header. The site follows the visitor's system
// appearance; the toggle overrides it for this page only. Nothing is stored,
// so the next page load follows the system again.
(() => {
  const root = document.documentElement;
  const button = document.querySelector(".theme-toggle");
  if (!button) return;

  const system = matchMedia("(prefers-color-scheme: dark)");
  const isDark = () => (root.dataset.theme ? root.dataset.theme === "dark" : system.matches);
  const update = () => button.setAttribute("aria-pressed", isDark());

  button.addEventListener("click", () => {
    root.dataset.theme = isDark() ? "light" : "dark";
    update();
  });
  system.addEventListener("change", update);

  button.hidden = false;
  update();
})();
