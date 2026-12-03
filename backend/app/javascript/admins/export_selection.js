document.querySelectorAll("[data-export-selection]").forEach((list) => {
  const form = document.getElementById(list.dataset.exportSelection);
  const button = form.querySelector("[data-export-selected]");
  const count = form.querySelector("[data-export-selected-count]");

  function sync() {
    const selected = list.querySelectorAll(".table-selectable-check:checked").length;
    button.disabled = selected === 0;
    count.textContent = String(selected);
  }

  list.addEventListener("change.bs.select-all", sync);
  form.closest(".modal").addEventListener("show.bs.modal", sync);
  window.addEventListener("pageshow", sync);
});
