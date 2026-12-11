document.addEventListener("DOMContentLoaded", async () => {
  const sample = document.getElementById("sample-poster");
  const canvas = sample.querySelector("[data-poster-canvas]");
  const marker = sample.querySelector("[data-poster-box]");
  const fields = Array.from(sample.querySelectorAll("[data-layout-input]"));
  const status = sample.querySelector("[data-status]");
  const layout = window.BookingPosterLayout;
  try {
    const [background, code] = await Promise.all([layout.image(sample.dataset.background), layout.image(sample.dataset.code)]);
    canvas.width = background.naturalWidth;
    canvas.height = background.naturalHeight;
    canvas.hidden = false;
    function render() {
      try {
        const box = layout.box(canvas, fields.map(input => input.value));
        layout.draw(canvas, background, code, box);
        layout.placeMarker(canvas, marker, box, true);
        status.textContent = `原图 ${canvas.width} × ${canvas.height} 像素`;
      } catch (error) {
        marker.hidden = true;
        layout.draw(canvas, background, null, null);
        status.textContent = error.message;
      }
    }
    fields.forEach(input => input.addEventListener("input", render));
    layout.bindMarker(canvas, marker, fields, () => !marker.hidden, render);
    render();
  } catch (error) {
    status.textContent = error.message;
  }
});
