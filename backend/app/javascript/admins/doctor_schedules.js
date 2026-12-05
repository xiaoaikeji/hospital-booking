window.initializeScheduleCapacity = (root) => {
  root.querySelectorAll("[data-schedule-capacity]").forEach((shift) => {
    const capacity = document.getElementById(shift.dataset.scheduleCapacity);
    const limits = JSON.parse(capacity.dataset.slotLimits || "null");
    const hint = document.getElementById(`${capacity.id}-hint`);
    const updateCapacity = () => {
      const code = shift.type === "checkbox" ? (shift.checked ? "NIGHT" : "") : shift.value;
      capacity.disabled = shift.disabled || !code;
      capacity.placeholder = code && !limits ? capacity.dataset.defaultCapacityHint : "";
      if (!hint) return;

      const limit = limits[code];
      const warning = Boolean(limit && Number(capacity.value) > limit);
      hint.textContent = warning ? `按当前时段最多可约 ${limit} 人` :
        limit && capacity.value === "" && !capacity.validity.badInput ? `按时段自动计算，共 ${limit} 号` : "";
      hint.classList.toggle("text-warning", warning);
      hint.hidden = !hint.textContent;
    };

    shift.addEventListener("change", updateCapacity);
    capacity.addEventListener("input", updateCapacity);
    updateCapacity();
  });
};
window.initializeScheduleCapacity(document);

document.querySelectorAll("[data-weekly-row]").forEach((checkbox) => {
  const row = document.getElementById(checkbox.dataset.weeklyRow);
  const label = checkbox.closest("label").querySelector("[data-weekly-label]");
  const day = row.querySelector("select");
  const night = row.querySelector('input[type="checkbox"]');
  const update = () => {
    const shifts = [day.value && day.selectedOptions[0].text, night?.checked && "晚班"].filter(Boolean);
    label.textContent = checkbox.checked && shifts.length ? `（${shifts.join("、")}）` : "";
    row.closest("details").hidden = !row.closest("section").querySelector("[data-weekly-row]:checked");
    row.hidden = !checkbox.checked;
    row.disabled = !checkbox.checked;
  };
  checkbox.addEventListener("change", update);
  row.addEventListener("change", update);
  row.addEventListener("invalid", () => { row.closest("details").open = true; }, true);
  window.addEventListener("pageshow", () => setTimeout(update, 0));
  update();
});
