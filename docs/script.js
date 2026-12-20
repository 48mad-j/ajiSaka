const APK_DOWNLOAD_URL =
  "https://github.com/48mad-j/ajiSaka/releases/latest/download/AjiSaka_Misteri_Aksara_Medangkamulan.apk";
const PC_DOWNLOAD_URL =
  "https://github.com/48mad-j/ajiSaka/releases/latest/download/AjiSaka_Misteri_Aksara_Medangkamulan_Windows_x64.zip";

const AKSARA_LIST = [
  { name: "Ha", file: "aksara_01_ha_active.png", row: 1, meaning: "Ada utusan", note: "Dibaca 'ho' atau 'a' lembut (konsonan h ringan / vokal terbuka ala Jawa).", desc: "Aksara pembuka Hanacaraka; melambangkan awal kisah dua utusan setia Aji Saka." },
  { name: "Na", file: "aksara_02_na_active.png", row: 1, meaning: "Ada utusan", note: "Dibaca 'no' (nasal dental ringan; ujung lidah menyentuh pangkal gigi atas).", desc: "Bersama Ha membentuk ungkapan 'hana' (ada) pada baris pertama legenda." },
  { name: "Ca", file: "aksara_03_ca_active.png", row: 1, meaning: "Ada utusan", note: "Dibaca 'co' (bunyi 'c' jelas seperti kata 'cara', bukan 'ka').", desc: "Awal kata 'caraka' yang berarti utusan atau abdi pembawa pesan." },
  { name: "Ra", file: "aksara_04_ra_active.png", row: 1, meaning: "Ada utusan", note: "Dibaca 'ro' dengan getaran lidah jelas (alveolar bergetar).", desc: "Aksara ringkas di tengah kata 'caraka', diperkenalkan lewat puzzle batu dorong Level 1." },
  { name: "Ka", file: "aksara_05_ka_active.png", row: 1, meaning: "Ada utusan", note: "Dibaca 'ko' (konsonan velar tak bersuara, tegas di pangkal tenggorokan).", desc: "Penutup baris pertama Ha–Na–Ca–Ra–Ka ('Ada utusan')." },

  { name: "Da", file: "aksara_06_da_active.png", row: 2, meaning: "Saling berselisih", note: "DENTAL ('do' ringan): ujung lidah menyentuh pangkal gigi atas — berbeda dari Dha (retrofleks).", desc: "Pembuka baris kedua Da–Ta–Sa–Wa–La ('Saling berselisih')." },
  { name: "Ta", file: "aksara_07_ta_active.png", row: 2, meaning: "Saling berselisih", note: "DENTAL ('to' ringan): ujung lidah menyentuh gigi atas — berbeda dari Tha (retrofleks).", desc: "Bunyi dental ringan yang berpasangan kontras dengan Tha pada baris ke-4." },
  { name: "Sa", file: "aksara_08_sa_active.png", row: 2, meaning: "Saling berselisih", note: "Dibaca 'so' (bunyi desis 's' jernih di belakang gigi atas).", desc: "Bagian tengah dari baris kedua 'datasawala' di Desa Medangkamulan." },
  { name: "Wa", file: "aksara_09_wa_active.png", row: 2, meaning: "Saling berselisih", note: "Dibaca 'wo' lembut dengan kedua bibir sedikit membulat.", desc: "Melengkapi ungkapan 'sawala' yang bermakna berbeda pendapat atau berselisih." },
  { name: "La", file: "aksara_10_la_active.png", row: 2, meaning: "Saling berselisih", note: "Dibaca 'lo' (bunyi 'l' terang, ujung lidah menyentuh gusi atas).", desc: "Penutup baris kedua Da–Ta–Sa–Wa–La." },

  { name: "Pa", file: "aksara_11_pa_active.png", row: 3, meaning: "Sama-sama sakti", note: "Dibaca 'po' (bilabial tak bersuara; kedua bibir merapat lalu dilepas ringan).", desc: "Pembuka baris ketiga Pa–Dha–Ja–Ya–Nya ('Sama-sama sakti')." },
  { name: "Dha", file: "aksara_12_dha_active.png", row: 3, meaning: "Sama-sama sakti", note: "RETROFLEKS ('dho' berat/tebal): ujung lidah ditekuk sedikit ke langit-langit mulut — berbeda dari Da!", desc: "Bersama Pa membentuk kata 'padha' (sama-sama)." },
  { name: "Ja", file: "aksara_13_ja_active.png", row: 3, meaning: "Sama-sama sakti", note: "Dibaca 'jo' (konsonan palatal bersuara seperti pada kata 'jaya').", desc: "Awal kata 'jaya' yang berarti unggul, kuat, atau sakti." },
  { name: "Ya", file: "aksara_14_ya_active.png", row: 3, meaning: "Sama-sama sakti", note: "Dibaca 'yo' (semivokal palatal halus).", desc: "Memiliki tiga lengkungan khas; melengkapi kata 'jaya'." },
  { name: "Nya", file: "aksara_15_nya_active.png", row: 3, meaning: "Sama-sama sakti", note: "Dibaca 'nyo' (bunyi sengau palatal seperti 'ny' pada kata 'nyata').", desc: "Penutup baris ketiga Pa–Dha–Ja–Ya–Nya (sandi Jembatan Batu Level 2)." },

  { name: "Ma", file: "aksara_16_ma_active.png", row: 4, meaning: "Sama-sama menjadi mayat", note: "Dibaca 'mo' (nasal bilabial dengan bibir tertutup lalu terbuka).", desc: "Pembuka baris keempat Ma–Ga–Ba–Tha–Nga di arena Boss Level 3." },
  { name: "Ga", file: "aksara_17_ga_active.png", row: 4, meaning: "Sama-sama menjadi mayat", note: "Dibaca 'go' (konsonan velar bersuara mantap di belakang rongga mulut).", desc: "Bersama Ma membentuk ungkapan 'maga'." },
  { name: "Ba", file: "aksara_18_ba_active.png", row: 4, meaning: "Sama-sama menjadi mayat", note: "Dibaca 'bo' (bilabial bersuara mantap).", desc: "Awal kata 'bathanga' (jasad/mayat) dalam kisah kesetiaan Dora & Sembada." },
  { name: "Tha", file: "aksara_19_tha_active.png", row: 4, meaning: "Sama-sama menjadi mayat", note: "RETROFLEKS ('tho' berat/tebal): ujung lidah ditekuk ke langit-langit — berbeda dari Ta!", desc: "Pasangan retrofleks dari Ta yang menegaskan bunyi 'th' khas bahasa Jawa." },
  { name: "Nga", file: "aksara_20_nga_active.png", row: 4, meaning: "Sama-sama menjadi mayat", note: "Dibaca 'ngo' (bunyi sengau velar 'ng' seperti pada kata 'nganga').", desc: "Aksara ke-20 penutup seluruh 20 Aksara Jawa Nglegena." }
];

function initFireflies() {
  const host = document.getElementById("fireflies");
  if (!host) return;
  const count = 22;
  for (let i = 0; i < count; i++) {
    const dot = document.createElement("span");
    dot.className = "firefly";
    dot.style.left = `${(i * 4.7 + (i % 3) * 3) % 100}%`;
    dot.style.bottom = `${(i * 11) % 45}%`;
    dot.style.animationDuration = `${6 + (i % 6) * 1.4}s`;
    dot.style.animationDelay = `${-(i * 0.7)}s`;
    host.appendChild(dot);
  }
}

function initAksaraShowcase() {
  const grid = document.getElementById("aksaraGrid");
  const detailImg = document.getElementById("detailImg");
  const detailTitle = document.getElementById("detailTitle");
  const detailRowBadge = document.getElementById("detailRowBadge");
  const detailNote = document.getElementById("detailNote");
  const detailDesc = document.getElementById("detailDesc");
  if (!grid || !detailImg) return;

  const selectAksara = (idx) => {
    const item = AKSARA_LIST[idx];
    if (!item) return;
    grid.querySelectorAll(".aksara-tile").forEach((el, i) => {
      el.classList.toggle("active", i === idx);
      el.setAttribute("aria-pressed", i === idx ? "true" : "false");
    });
    detailImg.src = `assets/aksara/${item.file}`;
    detailImg.alt = `Aksara ${item.name}`;
    detailTitle.textContent = `Aksara ${item.name}`;
    detailRowBadge.textContent = `Baris ${item.row} — "${item.meaning}"`;
    detailNote.textContent = `Pelafalan: ${item.note}`;
    detailDesc.textContent = item.desc;
  };

  AKSARA_LIST.forEach((item, idx) => {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "aksara-tile";
    btn.setAttribute("role", "listitem");
    btn.innerHTML = `
      <img src="assets/aksara/${item.file}" alt="Aksara ${item.name}" class="pixel-art" loading="lazy" />
      <span>${item.name}</span>
    `;
    btn.addEventListener("click", () => selectAksara(idx));
    grid.appendChild(btn);
  });

  selectAksara(0);
}

function copyTextWithToast(url, successMsg) {
  navigator.clipboard.writeText(url).then(
    () => showToast(successMsg),
    () => {
      const ta = document.createElement("textarea");
      ta.value = url;
      document.body.appendChild(ta);
      ta.select();
      document.execCommand("copy");
      document.body.removeChild(ta);
      showToast(successMsg);
    }
  );
}

function initCopyLink() {
  const btn = document.getElementById("copyLinkBtn");
  if (btn) {
    btn.addEventListener("click", () => {
      copyTextWithToast(APK_DOWNLOAD_URL, "Link unduh APK Android berhasil disalin!");
    });
  }
  const pcBtn = document.getElementById("copyPcLinkBtn");
  if (pcBtn) {
    pcBtn.addEventListener("click", () => {
      copyTextWithToast(PC_DOWNLOAD_URL, "Link unduh PC Windows (ZIP) berhasil disalin!");
    });
  }
}

function initLightbox() {
  const box = document.getElementById("lightbox");
  const img = document.getElementById("lightboxImg");
  const cap = document.getElementById("lightboxCaption");
  const closeBtn = document.getElementById("lightboxClose");
  if (!box || !img || !closeBtn) return;

  const close = () => {
    box.hidden = true;
    document.body.style.overflow = "";
  };

  document.querySelectorAll("[data-lightbox]").forEach((card) => {
    card.addEventListener("click", () => {
      img.src = card.getAttribute("data-lightbox") || "";
      cap.textContent = card.getAttribute("data-caption") || "";
      box.hidden = false;
      document.body.style.overflow = "hidden";
    });
  });

  closeBtn.addEventListener("click", close);
  box.addEventListener("click", (e) => {
    if (e.target === box) close();
  });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && !box.hidden) close();
  });
}

let toastTimer = null;
function showToast(msg) {
  const toast = document.getElementById("toast");
  if (!toast) return;
  toast.textContent = msg;
  toast.hidden = false;
  if (toastTimer) clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    toast.hidden = true;
  }, 2600);
}

document.addEventListener("DOMContentLoaded", () => {
  initFireflies();
  initAksaraShowcase();
  initCopyLink();
  initLightbox();
});
