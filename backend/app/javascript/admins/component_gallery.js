(() => {
  document.addEventListener("DOMContentLoaded", () => {
    document.querySelectorAll("[data-component-gallery-dropzone]").forEach((zone) => {
      if (zone.dataset.galleryBound) return;
      zone.dataset.galleryBound = "true";

      const section = zone.closest(".card-body") || zone.parentElement;
      const clearButton = section?.querySelector("[data-gallery-clear]");
      if (!clearButton) return;

      function syncClear() {
        clearButton.classList.toggle("d-none", zone.querySelectorAll(".dropzone-item").length === 0);
      }

      for (const eventName of ["added.bs.dropzone", "removed.bs.dropzone", "rejected.bs.dropzone"]) {
        zone.addEventListener(eventName, syncClear);
      }

      clearButton.addEventListener("click", () => {
        window.tabler?.Dropzone.getOrCreateInstance(zone).clear();
        syncClear();
      });

      syncClear();
    });
  });
})();
