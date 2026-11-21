"use strict";

(() => {
  const view = document.getElementById("map-viewport");
  const canvas = document.getElementById("map-canvas");
  const context = canvas.getContext("2d");
  let width = 0;
  let height = 0;
  let zoom = 1;
  let offset = {x: 0, y: 0};
  let imported;
  const pointers = new Map();
  const regions = [
    ["Paleto Bay", 144, 94], ["Mount Chiliad", 364, 145], ["Sandy Shores", 531, 211],
    ["Grapeseed", 680, 117], ["Los Santos", 472, 390], ["Pelabuhan", 711, 430]
  ];

  function schematic() {
    context.fillStyle = "#172635";
    context.fillRect(0, 0, 840, 500);
    context.beginPath();
    context.moveTo(0, 104);
    context.bezierCurveTo(190, -24, 609, 8, 843, 72);
    context.lineTo(844, 508);
    context.lineTo(157, 501);
    context.bezierCurveTo(211, 421, 125, 255, 0, 237);
    context.closePath();
    context.fillStyle = "#223c46";
    context.fill();

    context.beginPath();
    context.ellipse(564, 275, 111, 49, -.11, 0, Math.PI * 2);
    context.fillStyle = "#162c3b";
    context.fill();

    context.strokeStyle = "#69819055";
    context.lineWidth = 1;
    for (let i = 1; i <= 7; i++) {
      context.beginPath();
      context.ellipse(333, 133, 39 + i * 16, 13 + i * 9, -.1, 0, Math.PI * 2);
      context.stroke();
    }

    context.strokeStyle = "#7facbc";
    context.lineWidth = 3;
    context.beginPath();
    context.moveTo(144, 94);
    context.quadraticCurveTo(291, 280, 472, 390);
    context.quadraticCurveTo(605, 463, 711, 430);
    context.moveTo(472, 390);
    context.quadraticCurveTo(803, 304, 680, 117);
    context.moveTo(531, 211);
    context.quadraticCurveTo(452, 134, 364, 145);
    context.stroke();

    for (const [name, x, y] of regions) {
      context.beginPath();
      context.arc(x, y, 5, 0, 2 * Math.PI);
      context.fillStyle = "#edf8ff";
      context.fill();
      context.font = "600 16px -apple-system, sans-serif";
      context.lineWidth = 4;
      context.strokeStyle = "#142733";
      context.strokeText(name, x + 11, y - 5);
      context.fillText(name, x + 11, y - 5);
    }
  }

  function render() {
    if (!width || !height) return;
    const scale = canvas.width / width;
    context.setTransform(scale, 0, 0, scale, 0, 0);
    context.fillStyle = "#101c28";
    context.fillRect(0, 0, width, height);
    const iw = imported ? imported.naturalWidth : 840;
    const ih = imported ? imported.naturalHeight : 500;
    const factor = Math.min(width / iw, height / ih) * zoom;
    context.translate(width / 2 + offset.x, height / 2 + offset.y);
    context.scale(factor, factor);
    context.translate(-iw / 2, -ih / 2);
    if (imported) context.drawImage(imported, 0, 0);
    else schematic();
  }

  function changeZoom(next, middle = {x: width / 2, y: height / 2}) {
    const limited = Math.max(1, Math.min(6, next));
    const ratio = limited / zoom;
    offset.x += (1 - ratio) * (middle.x - width / 2 - offset.x);
    offset.y += (1 - ratio) * (middle.y - height / 2 - offset.y);
    zoom = limited;
    render();
  }

  function reset() {
    zoom = 1;
    offset = {x: 0, y: 0};
    render();
  }

  function position(event) {
    const rect = canvas.getBoundingClientRect();
    return {x: event.clientX - rect.left, y: event.clientY - rect.top};
  }

  new ResizeObserver(([entry]) => {
    ({width, height} = entry.contentRect);
    if (!width || !height) return;
    const scale = Math.min(window.devicePixelRatio || 1, 3);
    canvas.width = Math.round(width * scale);
    canvas.height = Math.round(height * scale);
    render();
  }).observe(view);

  canvas.addEventListener("pointerdown", event => {
    if (pointers.size >= 2) return;
    canvas.setPointerCapture(event.pointerId);
    pointers.set(event.pointerId, position(event));
  });
  canvas.addEventListener("pointermove", event => {
    const from = pointers.get(event.pointerId);
    if (!from) return;
    const to = position(event);
    pointers.set(event.pointerId, to);
    if (pointers.size === 1) {
      offset.x += to.x - from.x;
      offset.y += to.y - from.y;
      render();
      return;
    }
    const other = [...pointers.entries()].find(([id]) => id !== event.pointerId)[1];
    const previousDistance = Math.hypot(other.x - from.x, other.y - from.y);
    if (previousDistance > 1) {
      offset.x += (to.x - from.x) / 2;
      offset.y += (to.y - from.y) / 2;
      const ratio = Math.hypot(other.x - to.x, other.y - to.y) / previousDistance;
      changeZoom(zoom * ratio, {x: (other.x + to.x) / 2, y: (other.y + to.y) / 2});
    }
  });
  for (const name of ["pointerup", "pointercancel", "lostpointercapture"]) {
    canvas.addEventListener(name, event => pointers.delete(event.pointerId));
  }
  canvas.addEventListener("wheel", event => {
    event.preventDefault();
    changeZoom(zoom * Math.exp(-event.deltaY / 350), position(event));
  }, {passive: false});

  document.getElementById("map-plus").onclick = () => changeZoom(zoom * 1.24);
  document.getElementById("map-minus").onclick = () => changeZoom(zoom / 1.24);
  document.getElementById("map-reset").onclick = reset;
  document.getElementById("map-file").addEventListener("change", async event => {
    const file = event.target.files[0];
    event.target.value = "";
    if (!file) return;
    const caption = document.getElementById("map-caption");
    if (!["image/png", "image/jpeg", "image/webp"].includes(file.type) || file.size > 18000000) {
      caption.textContent = "Pilih gambar PNG, JPEG, atau WebP hingga 18 MB.";
      return;
    }
    const url = URL.createObjectURL(file);
    try {
      const next = new Image();
      next.src = url;
      await next.decode();
      if (next.naturalWidth * next.naturalHeight > 32000000) throw new Error("Image too large");
      imported = next;
      caption.textContent = "Peta dari perangkat · tersimpan untuk sesi ini";
      reset();
    } catch {
      caption.textContent = "Gambar peta belum dapat dimuat.";
    } finally {
      URL.revokeObjectURL(url);
    }
  });
})();
