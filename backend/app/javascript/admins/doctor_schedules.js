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
    const hasDays = !!weeklySection.querySelector("[data-weekly-row]:checked");
    weeklyButton.disabled = !hasDays && !weeklyModal.dataset.saveUrl;
    weeklyModal.querySelector("[data-weekly-empty]").hidden = hasDays;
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
  const error = weeklyModal.querySelector("[data-weekly-error]");
  const notice = weeklySection.querySelector("[data-weekly-notice]");
  const revision = weeklySection.querySelector("[name=weekly_revision]");
  const content = weeklyModal.querySelector(".modal-content");
  let originalValues;
  let saving = false;

  function rememberValues() {
    originalValues = Array.from(weeklyModal.querySelectorAll("select, input[type=number], input[type=checkbox]"),
      field => [field, field.type === "checkbox" ? field.checked : field.value]);
  }

  weeklyModal.addEventListener("show.bs.modal", () => {
    error.hidden = true;
    notice.hidden = true;
    rememberValues();
  });

  weeklyModal.addEventListener("hide.bs.modal", event => {
    if (saving) return event.preventDefault();
    originalValues?.forEach(([field, value]) => {
      if (field.tomselect) field.tomselect.setValue(value, true);
      else if (field.type === "checkbox") field.checked = value;
      else field.value = value;
      field.dispatchEvent(new Event(field.type === "number" ? "input" : "change", { bubbles: true }));
    });
    originalValues = null;
  });

  function useLatestWeek(fields) {
    weeklySection.querySelectorAll("[data-weekly-row]").forEach(checkbox => {
      const row = document.getElementById(checkbox.dataset.weeklyRow);
      const day = fields[row.id.slice("weekday-".length)];
      const select = row.querySelector("select");
      const night = row.querySelector('input[type="checkbox"]');
      const daySlot = day ? (day.time_slot || (night ? "" : "FULL")) : "FULL";
      select.tomselect.setValue(daySlot);
      row.querySelector('[name$="[capacity]"]').value = day?.capacity ?? "";
      select.dispatchEvent(new Event("change", { bubbles: true }));
      if (night) {
        night.checked = day?.night === "1";
        row.querySelector('[name$="[night_capacity]"]').value = day?.night_capacity ?? "";
        night.dispatchEvent(new Event("change", { bubbles: true }));
      }
      checkbox.checked = !!(day?.time_slot || night?.checked);
      checkbox.dispatchEvent(new Event("change"));
    });
  }

  apply.addEventListener("click", async () => {
    if (saving) return;
    const invalid = weeklyModal.querySelector("input:invalid, select:invalid");
    if (invalid) return invalid.reportValidity();
    const url = weeklyModal.dataset.saveUrl;
    if (url) {
      const data = new URLSearchParams();
      for (const [key, value] of new FormData(weeklyButton.form)) {
        if (key === "weekly_revision" || key.startsWith("weekly_schedule[")) data.append(key, value);
      }
      saving = true;
      content.inert = true;
      apply.disabled = true;
      error.hidden = true;
      try {
        const response = await fetch(url, { method: "PATCH", body: data, headers: {
          Accept: "application/json", "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
        } });
        const result = await response.json();
        if (window.handleBookingDemoResponse?.(result, error.parentElement)) return;
        if (response.status === 409 && result.fields && result.revision) {
          useLatestWeek(result.fields);
          revision.value = result.revision;
          rememberValues();
        }
        if (!response.ok || !result.revision) {
          error.textContent = result.message || "排班未保存，请重试。";
          error.hidden = false;
          return;
        }
        revision.value = result.revision;
        notice.textContent = result.message;
        notice.hidden = false;
      } catch {
        error.textContent = "未能确认保存结果，请重试以核对排班。";
        error.hidden = false;
        return;
      } finally {
        saving = false;
        content.inert = false;
        apply.disabled = false;
      }
    }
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
