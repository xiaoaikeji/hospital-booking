// Date adjustments have their own form and revision, independent of an open doctor draft.
document.addEventListener("DOMContentLoaded", () => {
  const modal = document.getElementById("schedule-adjustment");
  const dialog = window.tabler.Modal.getOrCreateInstance(modal);
  const lookup = modal.querySelector("#schedule-date-lookup");
  const dateInput = lookup.elements.date;
  const fields = modal.querySelector("#schedule-day-fields");
  const feedback = modal.querySelector("#schedule-date-error");
  const headers = { "X-Requested-With": "XMLHttpRequest", Accept: "text/html, application/json" };
  let pendingRead;
  let saving = false;
  let opener;

  function validDate() {
    const value = dateInput.value;
    const date = new Date(value + "T00:00:00Z");
    return /^(?!0000)\d{4}-\d{2}-\d{2}$/.test(value) && Number.isFinite(date.getTime()) && date.toISOString().startsWith(value);
  }

  function syncActions(showError = false) {
    const invalid = !validDate();
    const dateChanged = dateInput.value !== fields.firstElementChild?.dataset.loadedDate;
    fields.querySelectorAll("button[type=submit], [data-bs-target]").forEach(button => {
      button.disabled = saving || invalid || dateChanged;
    });
    dateInput.classList.toggle("is-invalid", invalid && showError);
    feedback.classList.toggle("d-block", invalid && showError);
    if (invalid && showError) {
      dateInput.setAttribute("aria-invalid", "true");
      dateInput.setAttribute("aria-describedby", feedback.id);
    } else {
      dateInput.removeAttribute("aria-invalid");
      dateInput.removeAttribute("aria-describedby");
    }
  }

  function clearFields() {
    fields.querySelectorAll("select").forEach(select => select.tomselect?.destroy());
    window.tabler.dispose?.(fields);
    fields.replaceChildren();
  }

  function showNotice(container, message, kind) {
    const alert = document.createElement("div");
    alert.className = "alert alert-" + kind;
    alert.setAttribute("role", "alert");
    alert.textContent = message;
    container.prepend(alert);
    return alert;
  }

  function install(html) {
    const content = new DOMParser().parseFromString(html, "text/html").body.firstElementChild;
    if (!content?.hasAttribute("data-loaded-date")) throw new Error("Unexpected date form");
    clearFields();
    fields.append(content);
    window.initializeScheduleCapacity(fields);
    window.initializeAdminSelects?.(fields);
    window.tabler.init?.(fields);
    syncActions();
  }

  async function loadDay() {
    if (saving) return;
    pendingRead?.abort();
    syncActions(true);
    if (!validDate()) return;
    const read = new AbortController();
    pendingRead = read;
    const url = new URL(lookup.action);
    url.searchParams.set("date", dateInput.value);
    clearFields();
    fields.textContent = "正在读取排班…";
    try {
      const response = await fetch(url, { headers, signal: read.signal, cache: "no-store" });
      if (!response.ok || response.redirected) throw new Error("Date unavailable");
      const html = await response.text();
      if (!read.signal.aborted) install(html);
    } catch (error) {
      if (!read.signal.aborted) {
        clearFields();
        showNotice(fields, "未能读取排班，请点「查看当天」重试。", "danger");
      }
    }
  }

  lookup.addEventListener("submit", event => { event.preventDefault(); loadDay(); });
  dateInput.addEventListener("input", () => syncActions());
  dateInput.addEventListener("change", loadDay);
  dateInput.addEventListener("change.bs.datepicker", loadDay);

  document.addEventListener("click", event => {
    const trigger = event.target.closest("[data-schedule-date]");
    if (!trigger || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    opener = trigger;
    window.tabler.Datepicker.getInstance(dateInput)?.dispose();
    dateInput.value = trigger.dataset.scheduleDate;
    dialog.show(trigger);
    loadDay();
  });
  modal.addEventListener("hide.bs.modal", event => {
    if (event.target === modal && saving) event.preventDefault();
  });
  modal.addEventListener("hidden.bs.modal", () => {
    pendingRead?.abort();
    opener?.focus({ preventScroll: true });
  });

  fields.addEventListener("submit", async event => {
    event.preventDefault();
    const form = event.target;
    if (saving || !validDate() || dateInput.value !== form.elements.date.value) return;
    const body = new FormData(form);
    saving = true;
    lookup.inert = true;
    fields.inert = true;
    syncActions();
    try {
      const response = await fetch(form.action, { method: "POST", headers, body });
      if (response.headers.get("Content-Type")?.includes("application/json")) {
        const data = await response.json();
        if (window.handleBookingDemoResponse?.(data, fields)) return;
        if (!response.ok || !data.day) throw new Error("Save failed");
        document.dispatchEvent(new CustomEvent("schedule:adjusted", { detail: data }));
        document.getElementById("schedule-adjustment-notice")?.remove();
        const target = document.getElementById("weekly-schedule") || document.getElementById("doctor-schedule-month").parentElement.parentElement;
        showNotice(target, data.message, "success").id = "schedule-adjustment-notice";
        saving = false;
        dialog.hide();
      } else if ([409, 422].includes(response.status)) {
        install(await response.text());
      } else {
        throw new Error("Save failed");
      }
    } catch {
      clearFields();
      showNotice(fields, "未能确认保存结果，请点「查看当天」核对。", "danger");
    } finally {
      saving = false;
      lookup.inert = false;
      fields.inert = false;
      syncActions();
    }
  });

  if (modal.dataset.initialDate) {
    dialog.show();
    syncActions(dateInput.classList.contains("is-invalid"));
  }
});
