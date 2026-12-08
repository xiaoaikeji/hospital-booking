const slotSwitch = document.getElementById("appointment_booking_by_time_slot");
if (slotSwitch) {
  const defaultCapacity = document.getElementById("appointment-default-capacity");
  const slotCapacity = document.getElementById("appointment-slot-capacity");

  function setCapacityActive(group, active) {
    group.hidden = !active;
    group.querySelector("input").disabled = !active;
  }

  function updateCapacityFields() {
    setCapacityActive(defaultCapacity, !slotSwitch.checked);
    setCapacityActive(slotCapacity, slotSwitch.checked);
  }

  slotSwitch.addEventListener("change", updateCapacityFields);
  window.addEventListener("pageshow", updateCapacityFields);
}

const reminder = document.querySelector("#appointment_visit_reminder_text");
if (reminder) {
  const preview = document.querySelector("#reminder-preview");
  const fields = JSON.parse(preview.dataset.fields);
  const examples = Object.fromEntries(Object.entries(fields).map(([key, field]) => [key, field.example]));
  function renderReminder() {
    preview.textContent = window.NotificationVariables.render(reminder.value, fields, examples);
  }
  document.querySelector("#reminder-variables").addEventListener("click", event => {
    const button = event.target.closest("[data-insert-variable]");
    if (!button) return;
    reminder.setRangeText("{" + button.dataset.insertVariable + "}", reminder.selectionStart, reminder.selectionEnd, "end");
    renderReminder();
  });
  reminder.addEventListener("input", renderReminder);
  window.addEventListener("DOMContentLoaded", renderReminder);
}
