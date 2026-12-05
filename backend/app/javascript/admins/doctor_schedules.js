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

const weeklySection = document.getElementById("weekly-schedule");
const weeklyButton = weeklySection?.querySelector('[data-bs-target="#weekly-shifts"]');
const weeklyModal = document.getElementById("weekly-shifts");

document.querySelectorAll("[data-weekly-row]").forEach((checkbox) => {
  const row = document.getElementById(checkbox.dataset.weeklyRow);
  const label = checkbox.closest("label").querySelector("[data-weekly-label]");
  const day = row.querySelector("select");
  const night = row.querySelector('input[type="checkbox"]');
  const update = () => {
    const shifts = [day.value && day.selectedOptions[0].text, night?.checked && "晚班"].filter(Boolean);
    label.textContent = checkbox.checked && shifts.length ? `（${shifts.join("、")}）` : "";
    weeklyButton.disabled = !weeklySection.querySelector("[data-weekly-row]:checked");
    row.hidden = !checkbox.checked;
    row.disabled = !checkbox.checked;
  };
  checkbox.addEventListener("change", update);
  row.addEventListener("change", update);
  window.addEventListener("pageshow", () => setTimeout(update, 0));
  update();
});

if (weeklyModal) {
  const apply = weeklyModal.querySelector("[data-apply-weekly]");
  let originalValues;

  weeklyModal.addEventListener("show.bs.modal", () => {
    originalValues = Array.from(weeklyModal.querySelectorAll("select, input[type=number], input[type=checkbox]"),
      field => [field, field.type === "checkbox" ? field.checked : field.value]);
  });

  weeklyModal.addEventListener("hide.bs.modal", () => {
    originalValues?.forEach(([field, value]) => {
      if (field.tomselect) field.tomselect.setValue(value, true);
      else if (field.type === "checkbox") field.checked = value;
      else field.value = value;
      field.dispatchEvent(new Event(field.type === "number" ? "input" : "change", { bubbles: true }));
    });
    originalValues = null;
  });

  apply.addEventListener("click", () => {
    const invalid = weeklyModal.querySelector("input:invalid, select:invalid");
    if (invalid) return invalid.reportValidity();
    originalValues = null;
    window.tabler.Modal.getInstance(weeklyModal).hide();
  });

  weeklyModal.addEventListener("keydown", event => {
    if (event.key === "Enter" && event.target.matches('input[type="number"]')) {
      event.preventDefault();
      apply.click();
    }
  });

  weeklyModal.addEventListener("invalid", event => {
    if (weeklyModal.classList.contains("show")) return;
    event.preventDefault();
    const invalid = weeklyModal.querySelector("input:invalid, select:invalid");
    if (event.target !== invalid) return;
    weeklyModal.addEventListener("shown.bs.modal", () => invalid.reportValidity(), { once: true });
    weeklyButton.click();
  }, true);
}
