// Mood faces/lines, audio paths, and runtime state variables
const KIP_MOODS = {
  happy:    { face: "( ^_^ )",  say: "Currents look smooth today." },
  sleeping: { face: "( u_u )",  say: "Drifting in the deep... wake me anytime." },
  tired:    { face: "( o_o )",  say: "I'm so tired..." },
  hungry:   { face: "( o_O )~", say: "I'm so hungry..." },
  feverish: { face: "( >_< )",  say: "I have a fever..." },
  scared:   { face: "( O_O )!", say: "Something weird is near my port!" },
  worried:  { face: "( ._. )?", say: "Currents feel odd... storm in 30 min?" },
  bored:    { face: "(- _ -)",  say: "I'm so bored..."},
};

const MP3_FILES = {
  happy:    "Sound/happy.mp3",
  sleeping: "Sound/sleep.mp3",
  tired:    "Sound/tired.mp3",
  hungry:   "Sound/hungry.mp3",
  feverish: "Sound/feverish.mp3",
  scared:   "Sound/scared.mp3",
  worried:  "Sound/worried.mp3",
};

const BGM_FILE = "Sound/bgm.mp3";
const BGM_VOLUME = 0.25;

const SLEEP_IDLE_MS = 3 * 60 * 1000; // 3 minutes
let idleSince = null;

const BORED_IDLE_MS = 30 * 1000 //30 seconds
let netIdleSince = null;

let currentAudio = null;
let lastMood = "";
let pendingMood = null;
let isPlayingMood = false;

let bgmAudio = null;
let bgmEnabled = true;
let bgmNeedsUnlock = false;

// Audio controls + browser autoplay unlock on first click/key
function syncBgmButton() {
  const btn = document.getElementById("bgm-toggle");
  if (!btn) return;
  btn.textContent = bgmEnabled ? "Music: ON" : "Music: OFF";
  btn.setAttribute("aria-pressed", String(bgmEnabled));
}

function startBgm() {
  if (!bgmEnabled) return;
  if (!bgmAudio) {
    bgmAudio = new Audio(BGM_FILE);
    bgmAudio.loop = true;
    bgmAudio.volume = BGM_VOLUME;
  }
  bgmAudio.play()
    .then(() => {
      bgmNeedsUnlock = false;
    })
    .catch((err) => {
      bgmNeedsUnlock = true;
      console.warn("BGM blocked or failed:", BGM_FILE, err);
    });
}

// Toggles background music on/off
function toggleBgm() {
  bgmEnabled = !bgmEnabled;
  syncBgmButton();

  if (!bgmEnabled) {
    bgmNeedsUnlock = false;
    if (bgmAudio) {
      bgmAudio.pause();
    }
    return;
  }
  startBgm();
}

// Stops any active mood sound, plays the new mood's MP3, or queues it if blocked
function playSound(mood) {
  if (!MP3_FILES[mood]) return;

  if (currentAudio) {
    currentAudio.pause();
    currentAudio.currentTime = 0;
    currentAudio = null;
  }

  const audio = new Audio(MP3_FILES[mood]);
  audio.volume = 0.7;
  currentAudio = audio;
  isPlayingMood = true;
  audio.onended = () => {
    isPlayingMood = false;
    if (currentAudio === audio) currentAudio = null;
  };

  audio.play()
    .then(() => {
      pendingMood = null;
    })
    .catch((err) => {
      isPlayingMood = false;
      pendingMood = mood;
      console.warn("Audio blocked or failed for", mood, MP3_FILES[mood], err);
    });
}

// Retries blocked mood audio and BGM once the user clicks or presses a key
function unlockAudio() {
  if (pendingMood && !isPlayingMood) {
    const moodToPlay = pendingMood;
    pendingMood = null;
    playSound(moodToPlay);
  }
  if (bgmEnabled && (bgmNeedsUnlock || !bgmAudio || bgmAudio.paused)) {
    startBgm();
  }
}
document.addEventListener("click", unlockAudio, { once: true });
document.addEventListener("keydown", unlockAudio, { once: true });

// Applies the chosen mood to CSS colors/animations, SVG parts, text, and sound
function setMood(mood) {
  const moodChanged = mood !== lastMood;
  lastMood = mood;

  document.body.className = mood;
  document.getElementById("mood").textContent = mood.toUpperCase();
  document.getElementById("face").textContent = KIP_MOODS[mood].face;
  document.getElementById("say").textContent  = KIP_MOODS[mood].say;
  document.querySelectorAll(".face, .acc").forEach(el =>
    el.classList.toggle("show", el.dataset.mood === mood));

  if (moodChanged) {
    playSound(mood);
  }
}

// Use day background from 06:00 to 17:59, and night background from 18:00 to 05:59
function updateBackground(now = new Date()) {
  const hour = now.getHours();
  const isDay = hour >= 6 && hour < 18;
  const bg = document.getElementById("bg-layer");
  if (!bg) return;

  bg.classList.toggle("day", isDay);
  bg.classList.toggle("night", !isDay);
}

// ===== Tabs & Embedded 1h Report =====
const reportFrame = document.getElementById("report-frame");

function fitReport() {
  if (!reportFrame) return;
  try {
    reportFrame.style.height = "100vh"; // reset first, so it can also shrink
    const h = reportFrame.contentDocument.documentElement.scrollHeight;
    reportFrame.style.height = Math.max(h, window.innerHeight) + "px"; // never smaller than the screen
  } catch { /* ignore */ }
}

function loadReport() {
  if (!reportFrame) return;
  reportFrame.src = "report.html?t=" + Date.now();
}

function showTab(tabName, clickedBtn) {
  document.querySelectorAll(".tab-panel").forEach(p => p.classList.remove("active"));
  document.querySelectorAll(".tab-btn").forEach(b => b.classList.remove("active"));

  const panel = document.getElementById("tab-" + tabName);
  if (panel) panel.classList.add("active");
  if (clickedBtn) clickedBtn.classList.add("active");

  const isReport = tabName === "report";
  const pageWrap = document.querySelector(".page-wrap");
  if (pageWrap) pageWrap.classList.toggle("report-mode", isReport);
  if (isReport) {
    loadReport();
    fitReport();
  }
}

// Returns to the live pet tab and patches the embedded report's background and back link
function backToKip() {
  showTab("live", document.querySelector(".tab-btn"));
}

if (reportFrame) {
  reportFrame.addEventListener("load", () => {
    try {
      const doc = reportFrame.contentDocument;
      doc.documentElement.style.background = "transparent";
      doc.body.style.background = "transparent";
      const innerBg = doc.getElementById("bg-layer");
      if (innerBg) innerBg.style.display = "none";

      doc.querySelectorAll("a").forEach((a) => {
        if (/back/i.test(a.textContent)) {
          a.href = "#";
          a.onclick = (ev) => { ev.preventDefault(); backToKip(); };
        }
      });
    } catch { /* ignore */ }

    fitReport();
    setTimeout(fitReport, 300);
  });
}


window.addEventListener("resize", fitReport);

document.addEventListener("keydown", (e) => {
  if (e.key === "Escape" && document.querySelector(".page-wrap.report-mode")) backToKip();
});

// Keep the report fresh while it is open
setInterval(() => {
  if (document.querySelector(".page-wrap.report-mode")) loadReport();
}, 60000);

// Chooses Kip's mood from live system stats using priority order (feverish > hungry > tired > sleeping > happy)
function pickMoodFromVitals(data) {
  const now = Date.now();
  if (data.cpu != null && data.sleep_cpu != null && data.cpu <= data.sleep_cpu) {
    if (idleSince === null) {
      idleSince = now;
    }
  } else {
    idleSince = null;
  }

  if (data.net_down === 0 && data.net_up === 0){
    if (netIdleSince === null) netIdleSince = now;
  } else {
    netIdleSince = null;
  }
  

  if (data.temp != null && data.temp !== -1 && data.temp_fever != null && data.temp >= data.temp_fever) {
    return "feverish";
  }
  const highDown = data.net_down != null && data.net_down_high != null && data.net_down >= data.net_down_high;
  const highUp = data.net_up != null && data.net_up_high != null && data.net_up >= data.net_up_high;
  if (highDown || highUp) {
    return "feverish";
  }
  if (data.disk != null && data.disk_hungry != null && data.disk >= data.disk_hungry) {
    return "hungry";
  }
  if ((data.cpu != null && data.cpu_tired != null && data.cpu >= data.cpu_tired) ||
      (data.load != null && data.load_tired != null && data.load >= data.load_tired) ||
      (data.mem != null && data.mem_tired != null && data.mem >= data.mem_tired)) {
    return "tired";
  }
  if (idleSince !== null && (now - idleSince) >= SLEEP_IDLE_MS) {
    return "sleeping";
  }
  if (netIdleSince !== null && (now - netIdleSince) >= BORED_IDLE_MS){
    return "bored";
  }
  return "happy";
}

let wasAlertMood = false;

function syncMoodReset(finalMood, data) {
  const isAlert =
    finalMood === "scared" ||
    finalMood === "worried" ||
    finalMood === "feverish" ||
    finalMood === "hungry" ||
    finalMood === "bored" ||
    finalMood === "tired";
  if (wasAlertMood && !isAlert) {
    idleSince = Date.now(); // start a fresh 3-minute idle countdown from happy
  }
  wasAlertMood = isAlert;
}

// Check vitals and time first, then decide background and mood
async function syncEnvironmentAndMood() {
  const now = new Date();
  let vitalsData = null;

  let isScared = false;
  let isWorried = false;

  try {
    const res = await fetch("status.json?t=" + Date.now(), { cache: "no-store" });
    if (res.ok) {
      vitalsData = await res.json();
    }
  } catch {
    // Keep vitalsData null if status.json hasn't been created yet
  }

  try {
    const gRes = await fetch("guard.json?t=" + Date.now(), { cache: "no-store" });
    if (gRes.ok) {
      const gData = await gRes.json();
      isScared = Boolean(gData.scared);
    }
  } catch {
    // Ignore if guard.json isn't present
  }

  try {
    const pRes = await fetch("prediction.json?t=" + Date.now(), { cache: "no-store" });
    if (pRes.ok) {
      const pData = await pRes.json();
      isWorried = Boolean(pData.worried);
    }
  } catch {
    // Ignore if prediction.json isn't present
  }

  updateBackground(now);
  const vitalsMood = vitalsData ? pickMoodFromVitals(vitalsData) : "happy";
  let finalMood = vitalsMood;
  if (vitalsMood === "feverish" || vitalsMood === "hungry" || vitalsMood === "tired") {
    finalMood = vitalsMood;
  } else if (isScared) {
    finalMood = "scared";
  } else if (isWorried) {
    finalMood = "worried";
  } else {
    finalMood = vitalsMood;
  }

  setMood(finalMood);
  return vitalsData;
}


// Read status.json and alerts.log to fill the left sidebar
async function updateSidebar() {
  const data = await syncEnvironmentAndMood();

  if (data) {
    // Live values
    if (data.cpu != null) {
      const cpuVal = document.getElementById("cpu-val");
      const cpuBar = document.getElementById("cpu-bar");
      if (cpuVal) cpuVal.textContent = data.cpu + "%";
      if (cpuBar) cpuBar.style.width = Math.min(100, Math.max(0, data.cpu)) + "%";
    }
    if (data.mem != null) {
      const memVal = document.getElementById("mem-val");
      const memBar = document.getElementById("mem-bar");
      if (memVal) memVal.textContent = data.mem + "%";
      if (memBar) memBar.style.width = Math.min(100, Math.max(0, data.mem)) + "%";
    }
    if (data.disk != null) {
      const diskVal = document.getElementById("disk-val");
      const diskBar = document.getElementById("disk-bar");
      if (diskVal) diskVal.textContent = data.disk + "%";
      if (diskBar) diskBar.style.width = Math.min(100, Math.max(0, data.disk)) + "%";
    }
    if (data.load != null) {
      const loadVal = document.getElementById("load-val");
      if (loadVal) loadVal.textContent = data.load;
    }
    if (data.net_down != null || data.net_up != null) {
      const netVal = document.getElementById("net-val");
      if (netVal) {
        netVal.textContent = `↓ ${data.net_down ?? 0} / ↑ ${data.net_up ?? 0} KB/s`;
      }
    }
    if (data.temp != null) {
      const tempVal = document.getElementById("temp-val");
      if (tempVal) {
        tempVal.textContent = data.temp === -1 ? "N/A (-1)" : data.temp + "°C";
      }
    }

    // Threshold detail lines from config.sh
    if (data.cpu_tired != null) {
      const cpuDetail = document.getElementById("cpu-detail");
      if (cpuDetail) cpuDetail.textContent = "Tired threshold: " + data.cpu_tired + "%";
    }
    if (data.mem_tired != null) {
      const memDetail = document.getElementById("mem-detail");
      if (memDetail) memDetail.textContent = "Tired threshold: " + data.mem_tired + "%";
    }
    if (data.disk_hungry != null) {
      const diskDetail = document.getElementById("disk-detail");
      if (diskDetail) diskDetail.textContent = "Hungry threshold: " + data.disk_hungry + "%";
    }
    if (data.load_tired != null) {
      const loadDetail = document.getElementById("load-detail");
      if (loadDetail) loadDetail.textContent = "Tired limit: " + data.load_tired;
    }
    if (data.net_down_high != null || data.net_up_high != null) {
      const netDetail = document.getElementById("net-detail");
      if (netDetail) {
        netDetail.textContent = `Limit: ↓${data.net_down_high ?? "--"} / ↑${data.net_up_high ?? "--"} KB/s`;
      }
    }
    if (data.temp_fever != null) {
      const tempDetail = document.getElementById("temp-detail");
      if (tempDetail) {
        tempDetail.textContent = "Fever limit: " + data.temp_fever + "°C (-1 = VM/none)";
      }
    }
  }

  // Read last 5 lines of alerts.log
  try {
    const alertRes = await fetch("alerts.log?t=" + Date.now(), { cache: "no-store" });
    if (alertRes.ok) {
      const text = await alertRes.text();
      const lines = text.trim().split("\n").filter(Boolean).slice(-5).reverse();
      const list = document.getElementById("alerts-list");
      if (lines.length > 0 && list) {
        list.innerHTML = "";
        lines.forEach(line => {
          const li = document.createElement("li");
          li.className = "alert-item";
          li.textContent = line;
          list.appendChild(li);
        });
      }
    }
  } catch {
    // Keep "No alerts yet" if alerts.log doesn't exist yet
  }
}

async function updatePrediction() {
  const box = document.getElementById("forecast-box");
  if (!box) return;
  try {
    const res = await fetch("prediction.json?t=" + Date.now(), { cache: "no-store" });
    if (!res.ok) throw new Error("not found");
    const p = await res.json();
    const status = p.worried ? "Worried" : "Calm";
    box.innerHTML =
      `<strong>${status}</strong> · 30-min CPU guess: <strong>${p.predicted_cpu}%</strong><br>` +
      `Worst day: ${p.worst_day}<br>` +
      `<small>${p.reason}</small>`;
  } catch {
    box.textContent = "Waiting for prediction.json...";
  }
}

syncBgmButton();
startBgm();

updatePrediction();
setInterval(updatePrediction, 5000);

updateSidebar();
setInterval(updateSidebar, 2000);
