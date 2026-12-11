(() => {
  if (document.querySelector("#complete-visit[data-reconfirm-visit]")) {
    document.addEventListener("DOMContentLoaded", () => {
      document.querySelector('[data-bs-target="#confirm-completed-visit"]').click();
    }, { once: true });
  }

  document.querySelectorAll("form[data-refund-review]").forEach((form) => {
    form.addEventListener("submit", (event) => {
      if (form.dataset.confirmed !== "true" || form.hasAttribute("aria-busy")) {
        event.preventDefault();
        return;
      }
      form.setAttribute("aria-busy", "true");
    });
    window.addEventListener("pageshow", () => {
      delete form.dataset.confirmed;
      form.removeAttribute("aria-busy");
    });
  });

  const dialog = document.getElementById("confirm-hospital-refund");
  if (!dialog) return;

  const confirm = dialog.querySelector("[data-refund-submit]");
  let draft;
  let reviewed;
  let confirmedForm;
  let submitting = false;

  function setSubmitting(busy) {
    submitting = busy;
    if (busy) dialog.setAttribute("aria-busy", "true");
    else dialog.removeAttribute("aria-busy");
    dialog.querySelectorAll("button").forEach(button => { button.disabled = busy; });
    if (draft) draft.elements.namedItem("refund[confirmed_available]").disabled = !busy;
  }

  function refundDetails(form) {
    return {
      amount: form.elements.namedItem("refund[amount]")?.value,
      available: form.elements.namedItem("refund[confirmed_available]").value,
      reason: form.elements.namedItem("refund[reason]").value.trim()
    };
  }

  dialog.addEventListener("show.bs.modal", () => {
    draft.closest(".modal").inert = true;
  });
  dialog.addEventListener("hide.bs.modal", (event) => {
    if (submitting) event.preventDefault();
  });
  dialog.addEventListener("hidden.bs.modal", () => {
    draft.closest(".modal").inert = false;
    reviewed = null;
  });

  document.querySelectorAll("form[data-refund-draft]").forEach((form) => {
    const amount = form.querySelector("[data-amount-format]");
    const format = amount && new RegExp(`^(?:${amount.dataset.amountFormat})$`);
    function validateAmount() {
      if (!amount) return true;
      const invalid = amount.value && !format.test(amount.value);
      amount.setCustomValidity(invalid ? "请输入整数或最多两位小数的金额，例如 0.50。" : "");
      return amount.reportValidity();
    }
    amount?.addEventListener("input", () => amount.setCustomValidity(""));
    form.addEventListener("submit", (event) => {
      if (confirmedForm === form) {
        confirmedForm = null;
        setSubmitting(true);
        return;
      }

      event.preventDefault();
      if (submitting || reviewed || !validateAmount()) return;
      const details = refundDetails(form);
      if (!details.reason) {
        const reason = form.elements.namedItem("refund[reason]");
        reason.value = "";
        reason.reportValidity();
        return;
      }

      draft = form;
      reviewed = details;
      const freeReturn = form.dataset.refundDraft === "return" && Number(details.available) === 0;
      const yuan = details.amount === undefined ? Number(details.available) / 100 : Number(details.amount);
      dialog.querySelector("#confirm-hospital-refund-title").textContent = form.dataset.refundTitle;
      dialog.querySelector("#confirm-hospital-refund-description").textContent = freeReturn ? "确认后取消预约并释放号源" : form.dataset.refundEffect;
      dialog.querySelector("[data-refund-summary-amount]").textContent = freeReturn ? "" : `本次退款 ${yuan} 元`;
      dialog.querySelector("[data-refund-summary-reason]").textContent = details.reason;
      (confirm.querySelector("[data-confirm-label]") || confirm).textContent = freeReturn ? "确认退号" : `确认退款 ¥${yuan}`;

      window.tabler.Modal.getOrCreateInstance(dialog).show(event.submitter || form.elements.namedItem("refund[reason]"));
    });
  });

  confirm.addEventListener("click", () => {
    if (submitting || !reviewed) return;
    const current = refundDetails(draft);
    if (current.amount !== reviewed.amount || current.available !== reviewed.available ||
        current.reason !== reviewed.reason || !draft.checkValidity()) {
      window.tabler.Modal.getInstance(dialog).hide();
      return;
    }

    if (draft.dataset.previewUrl) {
      window.location.assign(draft.dataset.previewUrl);
      return;
    }
    if (window.showBookingDemoFeedback) {
      window.showBookingDemoFeedback(dialog.querySelector(".modal-body"));
      return;
    }
    confirmedForm = draft;
    draft.requestSubmit();
    confirmedForm = null;
  });

  window.addEventListener("pageshow", () => {
    setSubmitting(false);
  });
})();
