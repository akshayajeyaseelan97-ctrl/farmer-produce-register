// ============================================================
// app.js — Farmer Producer Group Collection Register
// Talks to the Flask API. No calculation happens here that the
// server doesn't redo and check; the preview is just a preview.
// ============================================================

const API = ""; // same origin as the Flask app

let produceTypesById = {};

// ---------------- Tabs ----------------
document.querySelectorAll(".tab-btn").forEach((btn) => {
  btn.addEventListener("click", () => {
    document.querySelectorAll(".tab-btn").forEach((b) => {
      b.classList.remove("active");
      b.setAttribute("aria-selected", "false");
    });
    document.querySelectorAll(".panel").forEach((p) => p.classList.remove("active"));

    btn.classList.add("active");
    btn.setAttribute("aria-selected", "true");
    document.getElementById(btn.dataset.tab).classList.add("active");

    if (btn.dataset.tab === "register") loadCollections();
  });
});

// ---------------- Load reference data ----------------
async function loadReferenceData() {
  const memberSelect = document.getElementById("member_id");
  const produceSelect = document.getElementById("produce_type_id");

  try {
    const [membersRes, produceRes] = await Promise.all([
      fetch(`${API}/api/members`),
      fetch(`${API}/api/produce-types`),
    ]);
    const members = await membersRes.json();
    const produceTypes = await produceRes.json();

    members
      .filter((m) => m.is_active)
      .forEach((m) => {
        const opt = document.createElement("option");
        opt.value = m.member_id;
        opt.textContent = `${m.name} (${m.village || "—"})`;
        memberSelect.appendChild(opt);
      });

    produceTypes.forEach((pt) => {
      produceTypesById[pt.produce_type_id] = pt;
      const opt = document.createElement("option");
      opt.value = pt.produce_type_id;
      opt.textContent = `${pt.name} (₹${pt.default_rate}/${pt.unit})`;
      produceSelect.appendChild(opt);
    });
  } catch (err) {
    showFormMessage("Could not load members/produce list. Is the server running?", "error");
  }
}

// ---------------- Task 1: New slip form ----------------
const form = document.getElementById("collection-form");
const quantityInput = document.getElementById("quantity");
const rateInput = document.getElementById("rate");
const unitLabel = document.getElementById("unit-label");
const amountPreview = document.getElementById("amount-preview-value");
const produceSelect = document.getElementById("produce_type_id");

// default the date field to today, and cap it so a future date can't be picked
const dateInput = document.getElementById("collection_date");
const today = new Date().toISOString().slice(0, 10);
dateInput.value = today;
dateInput.max = today;

produceSelect.addEventListener("change", () => {
  const pt = produceTypesById[produceSelect.value];
  if (pt) {
    unitLabel.textContent = pt.unit;
    if (!rateInput.value) rateInput.value = pt.default_rate;
  } else {
    unitLabel.textContent = "unit";
  }
  updateAmountPreview();
});

[quantityInput, rateInput].forEach((el) => el.addEventListener("input", updateAmountPreview));

function updateAmountPreview() {
  const q = parseFloat(quantityInput.value);
  const r = parseFloat(rateInput.value);
  const amount = !isNaN(q) && !isNaN(r) && q > 0 && r > 0 ? q * r : 0;
  amountPreview.textContent = `₹${amount.toFixed(2)}`;
}

function showFormMessage(text, kind) {
  const el = document.getElementById("form-message");
  el.textContent = text;
  el.className = `form-message ${kind}`;
  el.hidden = false;
}

form.addEventListener("submit", async (e) => {
  e.preventDefault();
  const submitBtn = form.querySelector(".btn-primary");
  submitBtn.disabled = true;
  submitBtn.textContent = "Saving…";

  const payload = {
    member_id: document.getElementById("member_id").value,
    produce_type_id: document.getElementById("produce_type_id").value,
    quantity: quantityInput.value,
    rate: rateInput.value,
    collection_date: dateInput.value,
    notes: document.getElementById("notes").value,
  };

  try {
    const res = await fetch(`${API}/api/collections`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });
    const data = await res.json();

    if (!res.ok) {
      showFormMessage(data.error || "Could not save this record.", "error");
    } else {
      showFormMessage(
        `Saved. ${data.member_name} — ₹${data.amount.toFixed(2)} for ${data.quantity} ${data.unit} of ${data.produce_name}.`,
        "success"
      );
      form.reset();
      dateInput.value = today;
      dateInput.max = today;
      unitLabel.textContent = "unit";
      updateAmountPreview();
    }
  } catch (err) {
    showFormMessage("Network error — could not reach the server.", "error");
  } finally {
    submitBtn.disabled = false;
    submitBtn.textContent = "Save slip";
  }
});

// ---------------- Task 2: Register listing / search / filter ----------------
const listEl = document.getElementById("register-list");
const countEl = document.getElementById("result-count");
const searchInput = document.getElementById("search-input");
const statusFilter = document.getElementById("status-filter");
const slipTemplate = document.getElementById("slip-template");

let searchDebounce;
searchInput.addEventListener("input", () => {
  clearTimeout(searchDebounce);
  searchDebounce = setTimeout(loadCollections, 250);
});
statusFilter.addEventListener("change", loadCollections);

async function loadCollections() {
  countEl.textContent = "Loading…";
  listEl.innerHTML = "";

  const params = new URLSearchParams();
  if (searchInput.value.trim()) params.set("q", searchInput.value.trim());
  if (statusFilter.value) params.set("status", statusFilter.value);

  try {
    const res = await fetch(`${API}/api/collections?${params.toString()}`);
    if (!res.ok) throw new Error("Server returned an error");
    const data = await res.json();

    countEl.textContent = `${data.count} record${data.count === 1 ? "" : "s"} shown`;

    if (data.count === 0) {
      listEl.innerHTML = `<div class="empty-state">No matching records. Try clearing the search or filter.</div>`;
      return;
    }

    data.results.forEach((rec) => listEl.appendChild(renderSlip(rec)));
  } catch (err) {
    countEl.textContent = "";
    listEl.innerHTML = `<div class="error-state">Could not load the register. Is the server running?</div>`;
  }
}

function renderSlip(rec) {
  const node = slipTemplate.content.cloneNode(true);
  const card = node.querySelector(".slip-card");
  card.querySelector(".slip-serial").textContent = `SLIP #${String(rec.collection_id).padStart(4, "0")}`;

  const statusEl = card.querySelector(".slip-status");
  statusEl.textContent = rec.status;
  statusEl.classList.add(rec.status);

  card.querySelector(".slip-member").textContent = rec.member_name;
  card.querySelector(".slip-produce").textContent = rec.produce_name;
  card.querySelector(".slip-qty").textContent = `${rec.quantity} ${rec.unit}`;
  card.querySelector(".slip-rate").textContent = `₹${rec.rate}`;
  card.querySelector(".slip-amount").textContent = `₹${rec.amount.toFixed(2)}`;
  card.querySelector(".slip-date").textContent = `Collected ${rec.collection_date}`;
  card.querySelector(".slip-notes").textContent = rec.notes || "";

  const payBtn = card.querySelector(".btn-mark-paid");
  if (rec.status === "paid") {
    payBtn.textContent = "Paid";
    payBtn.disabled = true;
  } else {
    payBtn.addEventListener("click", async () => {
      payBtn.disabled = true;
      payBtn.textContent = "Updating…";
      try {
        const res = await fetch(`${API}/api/collections/${rec.collection_id}/mark-paid`, {
          method: "POST",
        });
        if (res.ok) {
          loadCollections();
        } else {
          payBtn.disabled = false;
          payBtn.textContent = "Mark as paid";
        }
      } catch {
        payBtn.disabled = false;
        payBtn.textContent = "Mark as paid";
      }
    });
  }

  return node;
}

// ---------------- Init ----------------
loadReferenceData();
updateAmountPreview();
loadCollections();
