document.addEventListener("DOMContentLoaded", () => {
  const dialog = document.getElementById("page-presentation");
  const trigger = document.querySelector('[data-bs-target="#page-presentation"]');

  dialog.addEventListener("hidden.bs.modal", () => {
    if (dialog.dataset.returnUrl) {
      window.location.replace(dialog.dataset.returnUrl);
    } else {
      dialog.querySelector("form").reset();
    }
  });

  // After a rejected submission, reopen the editor with the submitted values and error.
  if (dialog.dataset.returnUrl) trigger.click();
});
