document.querySelectorAll("[data-single-image-field]").forEach((field) => {
  const file = field.querySelector("input[type=file]");
  const preview = field.querySelector("[data-image-preview]");
  const saved = field.querySelector("[data-image-saved]");
  const selected = field.querySelector("[data-image-selected]");
  const thumbnail = selected.querySelector("img");
  const button = field.querySelector("[data-image-remove]");
  const removal = field.querySelector("[data-image-remove-value]");
  const empty = field.querySelector("[data-image-empty]");
  const avatarError = field.querySelector("[data-avatar-error]");
  let previewUrl;

  // Some imported portraits already have a circular white or transparent margin in the file.
  if (field.querySelector(".avatar-upload.avatar-square")) {
    const sample = document.createElement("canvas");
    sample.width = sample.height = 32;
    const context = sample.getContext("2d", { willReadFrequently: true });
    function fitSquarePreview(image) {
      image.classList.remove("inset-circle-portrait");
      if (!context || image.naturalWidth !== image.naturalHeight || !image.naturalWidth) return;
      context.clearRect(0, 0, 32, 32);
      context.drawImage(image, 0, 0, 32, 32);
      const pixels = context.getImageData(0, 0, 32, 32).data;
      function blank(x, y) {
        const i = (y * 32 + x) * 4;
        return pixels[i + 3] < 24 || Math.min(pixels[i], pixels[i + 1], pixels[i + 2]) > 244;
      }
      const whiteCorners = [[2, 2], [29, 2], [2, 29], [29, 29]].every(([x, y]) => blank(x, y));
      const circularEdge = [[0, 7], [31, 7], [0, 24], [31, 24]].filter(([x, y]) =>
        blank(x, y) && !blank(x < 16 ? x + 5 : x - 5, y)
      ).length >= 3;
      image.classList.toggle("inset-circle-portrait", whiteCorners && circularEdge);
    }
    for (const image of [saved, thumbnail].filter(Boolean)) {
      image.addEventListener("load", () => fitSquarePreview(image));
      if (image.complete) fitSquarePreview(image);
    }
  }

  function render() {
    const removing = removal?.value === "1";
    selected.classList.toggle("d-none", !previewUrl);
    saved?.classList.toggle("d-none", Boolean(previewUrl));
    const showPreview = Boolean(previewUrl || (saved && !(empty && removing)));
    preview.classList.toggle("d-none", !showPreview);
    empty?.classList.toggle("d-none", showPreview);
    preview.classList.toggle("opacity-50", removing && !empty);
    button.classList.toggle("d-none", !removal && !file.files.length);
    if (button.dataset.imageClearLabel) {
      button.querySelector("[data-image-trash]").classList.add("d-none");
      button.querySelector("[data-image-undo]").classList.remove("d-none");
      button.querySelector("[data-image-action-label]").textContent = button.dataset.imageClearLabel;
      return;
    }
    button.classList.toggle(empty ? "btn-danger" : "btn-outline-danger", !removing);
    button.querySelector("[data-image-trash]").classList.toggle("d-none", removing);
    button.querySelector("[data-image-undo]").classList.toggle("d-none", !removing);
    button.querySelector("[data-image-action-label]").textContent = removing ? "撤销移除" : "移除";
  }

  function clearPreview() {
    if (previewUrl) URL.revokeObjectURL(previewUrl);
    previewUrl = undefined;
    thumbnail.removeAttribute("src");
  }

  function syncFile() {
    clearPreview();
    if (avatarError) avatarError.textContent = "";
    const image = file.files[0];
    if (image) {
      if (empty && !["image/jpeg", "image/png", "image/webp"].includes(image.type)) {
        file.value = "";
        avatarError.textContent = "请选择 JPG、PNG 或 WebP 图片。";
      } else if (image.type.startsWith("image/")) {
        if (removal) removal.value = "0";
        previewUrl = URL.createObjectURL(image);
        thumbnail.src = previewUrl;
      }
    }
    render();
  }

  file.addEventListener("change", syncFile);
  if (empty || button.dataset.imageClearLabel) window.addEventListener("pageshow", syncFile);

  button.addEventListener("click", () => {
    if (file.files.length) {
      file.value = "";
      clearPreview();
    } else if (removal) {
      removal.value = removal.value === "1" ? "0" : "1";
    }
    render();
    if (empty && button.classList.contains("d-none")) file.focus();
  });

  thumbnail.addEventListener("error", () => {
    if (!previewUrl) return;
    if (avatarError) {
      file.value = "";
      avatarError.textContent = "无法读取图片，请重新选择。";
    }
    clearPreview();
    render();
  });
});
