/**
 * FARMALYTICS FARM CONTROL HUB — Application Logic V2
 * CRUD operations, sorting, filtering, alerts, export, bulk actions.
 */

const API_BASE_URL = window.FARMALYTICS_API_URL || window.FARMLYTICS_API_URL || "https://ki9sfdyfk2.execute-api.ap-south-1.amazonaws.com";
const USE_LOCAL_DATA = !API_BASE_URL;

// ============================================================
// State
// ============================================================
const state = {
    allItems: [],
    filteredItems: [],
    selectedIds: new Set(),
    lastKey: null,
    lastTimestamp: null,
    hasMore: true,
    loading: false,
    stats: null,
    searchQuery: "",
    filterStatus: "",
    filterLocation: "",
    sortCol: null,
    sortDir: "asc",
    alerts: [],
    currentPage: 1,
    pageSize: 50,
    refreshInterval: null,
    countdownTimer: null,
    countdownValue: 10,
    alertPage: 0,
    alertsPerPage: 50,
    treatedPage: 0,
    treatedPerPage: 50,
    allTreatedItems: []
};

// Make state accessible for charts.js
window.state = state;

// ============================================================
// DOM
// ============================================================
const REFRESH_INTERVAL_MS = 10000; // 10 seconds

const dom = {
    totalRecords: document.getElementById("totalRecords"),
    healthyCount: document.getElementById("healthyCount"),
    atRiskCount: document.getElementById("atRiskCount"),
    avgTemp: document.getElementById("avgTemp"),
    avgHeartbeat: document.getElementById("avgHeartbeat"),
    tableBody: document.getElementById("tableBody"),
    tableInfo: document.getElementById("tableInfo"),
    footerInfo: document.getElementById("footerInfo"),
    // Pagination
    paginationControls: document.getElementById("paginationControls"),
    prevPageBtn: document.getElementById("prevPageBtn"),
    nextPageBtn: document.getElementById("nextPageBtn"),
    pageInfo: document.getElementById("pageInfo"),
    searchInput: document.getElementById("searchInput"),
    filterStatus: document.getElementById("filterStatus"),
    filterLocation: document.getElementById("filterLocation"),
    selectAll: document.getElementById("selectAll"),
    bulkDeleteBtn: document.getElementById("bulkDeleteBtn"),
    selectedCount: document.getElementById("selectedCount"),
    // Modals
    addModal: document.getElementById("addModal"),
    addCattleBtn: document.getElementById("addCattleBtn"),
    addModalClose: document.getElementById("addModalClose"),
    addModalCancel: document.getElementById("addModalCancel"),
    addCattleForm: document.getElementById("addCattleForm"),
    editModal: document.getElementById("editModal"),
    editModalClose: document.getElementById("editModalClose"),
    editModalCancel: document.getElementById("editModalCancel"),
    editCattleForm: document.getElementById("editCattleForm"),
    healthyCard: document.getElementById("healthyCard"),
    atRiskCard: document.getElementById("atRiskCard"),
    detailModal: document.getElementById("detailModal"),
    modalTitle: document.getElementById("modalTitle"),
    modalBody: document.getElementById("modalBody"),
    modalClose: document.getElementById("modalClose"),
    // Alerts
    alertBellBtn: document.getElementById("alertBellBtn"),
    alertBadge: document.getElementById("alertBadge"),
    alertsPanel: document.getElementById("alertsPanel"),
    alertsToggle: document.getElementById("alertsToggle"),
    alertsList: document.getElementById("alertsList"),
    criticalAlerts: document.getElementById("criticalAlerts"),
    warningAlerts: document.getElementById("warningAlerts"),
    // Header
    sysTime: document.getElementById("sysTime"),
    exportBtn: document.getElementById("exportBtn"),
    // Form
    formTemp: document.getElementById("formTemp"),
    tempHint: document.getElementById("tempHint"),
    statusPreview: document.getElementById("statusPreview"),
    formTimestamp: document.getElementById("formTimestamp"),
    // Ring progress
    ringTotal: document.getElementById("ringTotal"),
    ringHealthy: document.getElementById("ringHealthy"),
    ringRisk: document.getElementById("ringRisk"),
    toastContainer: document.getElementById("toastContainer")
};

// ============================================================
// Toasts
// ============================================================
function showToast(message, type = "info") {
    const toast = document.createElement("div");
    toast.className = `toast ${type}`;
    toast.textContent = message;
    dom.toastContainer.appendChild(toast);
    setTimeout(() => toast.remove(), 4000);
}

// ============================================================
// API Functions
// ============================================================
async function fetchStats() {
    if (USE_LOCAL_DATA) return null;
    const res = await fetch(`${API_BASE_URL}/cattle/stats`);
    return res.ok ? await res.json() : null;
}

async function fetchRecentlyTreated() {
    if (USE_LOCAL_DATA) return [];
    try {
        const TOTAL_SEGMENTS = 10;
        const promises = [];
        for (let i = 0; i < TOTAL_SEGMENTS; i++) {
            const url = `${API_BASE_URL}/cattle/recent-treated?segment=${i}&totalSegments=${TOTAL_SEGMENTS}`;
            promises.push(fetch(url).then(res => res.ok ? res.json() : { items: [] }));
        }
        const results = await Promise.all(promises);
        let allItems = [];
        results.forEach(res => { if (res.items) allItems.push(...res.items); });
        // Sort by lastTreatedTimestamp descending
        allItems.sort((a, b) => (b.lastTreatedTimestamp || '').localeCompare(a.lastTreatedTimestamp || ''));
        return allItems;
    } catch (e) {
        console.error("Failed to fetch treated cattle:", e);
        return [];
    }
}

// Store treated items for modal lookup
const treatedItemsMap = {};

function renderRecentlyTreated(items) {
    const list = document.getElementById('treatedList');
    const paginationEl = document.getElementById('treatedPagination');
    if (!list) return;

    // Store all treated items in state
    state.allTreatedItems = items || [];
    items.forEach(item => { treatedItemsMap[item.cattleId] = item; });

    // Update the header count
    const headerEl = document.querySelector('.treated-grid-panel .panel-header');
    if (headerEl) {
        headerEl.innerHTML = `<span class="panel-dot" style="background:var(--green);box-shadow:0 0 6px var(--green)"></span>💊 All Treated Cattle (${items.length.toLocaleString()})`;
    }

    renderTreatedPage();
}

function renderTreatedPage() {
    const list = document.getElementById('treatedList');
    const paginationEl = document.getElementById('treatedPagination');
    const items = state.allTreatedItems;
    if (!list) return;

    if (!items || items.length === 0) {
        list.innerHTML = '<div class="alert-empty">No treatments recorded yet</div>';
        if (paginationEl) paginationEl.style.display = 'none';
        return;
    }

    const perPage = state.treatedPerPage;
    const totalPages = Math.ceil(items.length / perPage);
    if (state.treatedPage >= totalPages) state.treatedPage = totalPages - 1;
    if (state.treatedPage < 0) state.treatedPage = 0;

    const start = state.treatedPage * perPage;
    const end = Math.min(start + perPage, items.length);
    const displayed = items.slice(start, end);

    list.innerHTML = displayed.map(item => {
        const treatedTime = item.lastTreatedTimestamp || 'Unknown';
        return `
            <div class="treated-item" onclick="openTreatedModal('${item.cattleId}')">
                <div class="treated-top">
                    <span class="treated-id">${item.cattleId}</span>
                    <span class="treated-badge">✅ Healed</span>
                </div>
                <div class="treated-details">
                    <span>📍 ${item.location || 'Unknown'}</span>
                    <span>🌡 ${item.temperature}°C</span>
                    <span>💓 ${item.heartbeat} bpm</span>
                </div>
                <div class="treated-time">🕐 Treated: ${treatedTime}</div>
            </div>`;
    }).join('');

    // Render pagination
    if (paginationEl) {
        paginationEl.style.display = 'flex';
        paginationEl.innerHTML = `
            <button class="alert-page-btn" id="treatedPrevBtn" ${state.treatedPage === 0 ? 'disabled' : ''}>◀ Prev</button>
            <span class="alert-page-info">Page ${state.treatedPage + 1} of ${totalPages} (${items.length.toLocaleString()} treated)</span>
            <button class="alert-page-btn" id="treatedNextBtn" ${state.treatedPage >= totalPages - 1 ? 'disabled' : ''}>Next ▶</button>
        `;
        document.getElementById('treatedPrevBtn')?.addEventListener('click', () => { state.treatedPage--; renderTreatedPage(); });
        document.getElementById('treatedNextBtn')?.addEventListener('click', () => { state.treatedPage++; renderTreatedPage(); });
    }

    list.scrollTop = 0;
}

function openTreatedModal(cattleId) {
    const item = treatedItemsMap[cattleId];
    if (!item) return;

    const ailment = item.ailment || 'Abnormal Vitals';
    const cure = item.cure || 'Vitals normalized to healthy range';
    const prevTemp = item.previousTemp || '—';
    const prevHR = item.previousHeartbeat || '—';
    const treatedTime = item.lastTreatedTimestamp || 'Unknown';

    const dom = { modalTitle: document.getElementById('modalTitle'), modalBody: document.getElementById('modalBody'), detailModal: document.getElementById('detailModal') };

    dom.modalTitle.textContent = `💊 ${cattleId} — Treatment Report`;
    dom.modalBody.innerHTML = `
        <div class="detail-grid">
            <div class="detail-item full" style="border-bottom:1px solid var(--border); padding-bottom:12px; margin-bottom:8px;">
                <span class="detail-label" style="color:var(--red);">🔴 PROBLEM DETECTED</span>
                <span class="detail-value" style="color:var(--amber); font-size:1.1rem; font-weight:700;">${ailment}</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Sick Temperature</span>
                <span class="detail-value" style="color:var(--red);">🌡 ${prevTemp}°C</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Sick Heartbeat</span>
                <span class="detail-value" style="color:var(--red);">💓 ${prevHR} bpm</span>
            </div>
            <div class="detail-item full" style="border-top:1px solid var(--border); border-bottom:1px solid var(--border); padding:12px 0; margin:8px 0;">
                <span class="detail-label" style="color:var(--green);">🟢 CURE APPLIED</span>
                <span class="detail-value" style="color:var(--green); font-size:1rem;">${cure}</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Current Temperature</span>
                <span class="detail-value healthy">🌡 ${item.temperature}°C</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Current Heartbeat</span>
                <span class="detail-value healthy">💓 ${item.heartbeat} bpm</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Location</span>
                <span class="detail-value">📍 ${item.location || 'Unknown'}</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Current Status</span>
                <span class="detail-value healthy">🟢 ${item.status || 'Healthy'}</span>
            </div>
            <div class="detail-item full">
                <span class="detail-label">Treatment Time</span>
                <span class="detail-value mono" style="font-size:0.9rem; color: var(--text-dim);">⏱ ${treatedTime}</span>
            </div>
        </div>
    `;
    dom.detailModal.classList.add("active");
}
window.openTreatedModal = openTreatedModal;

async function fetchCattleList(limit = 200) {
    if (USE_LOCAL_DATA) return null;

    if (limit === 'all') {
        try {
            const TOTAL_SEGMENTS = 20;
            const promises = [];
            for (let i = 0; i < TOTAL_SEGMENTS; i++) {
                const chunkUrl = `${API_BASE_URL}/cattle/list?segment=${i}&totalSegments=${TOTAL_SEGMENTS}`;
                promises.push(fetch(chunkUrl).then(res => {
                    if (!res.ok) throw new Error(`HTTP error! status: ${res.status}`);
                    return res.json();
                }));
            }
            const results = await Promise.all(promises);
            
            let allItems = [];
            results.forEach(res => {
                if (res.items) allItems.push(...res.items);
            });
            
            // Globally sort merged payload (descending by timestamp)
            allItems.sort((a, b) => b.timestamp.localeCompare(a.timestamp));
            
            return { items: allItems, hasMore: false };
            
        } catch (err) {
            console.error("Error fetching chunked cattle list:", err);
            return null;
        }
    }

    let url = `${API_BASE_URL}/cattle/list?limit=${limit}`;
    if (state.lastKey) {
        url += `&lastKey=${encodeURIComponent(state.lastKey)}&lastTimestamp=${encodeURIComponent(state.lastTimestamp)}`;
    }

    try {
        const response = await fetch(url);
        if (!response.ok) throw new Error(`HTTP error! status: ${response.status}`);
        return await response.json();
    } catch (err) {
        console.error("Error fetching API list:", err);
        return null;
    }
}

async function apiAddCattle(data) {
    let item;
    if (USE_LOCAL_DATA) {
        // Local mode: add to array directly
        const temp = parseFloat(data.temperature);
        item = {
            ...data,
            age: parseFloat(data.age),
            temperature: temp,
            heartbeat: parseFloat(data.heartbeat),
            status: temp < 39.5 ? "Healthy" : "At Risk",
            timestamp: data.timestamp || new Date().toISOString().replace("T", " ").slice(0, 19)
        };
    } else {
        try {
            const res = await fetch(`${API_BASE_URL}/cattle`, {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify(data)
            });
            console.log("POST /cattle response status:", res.status);
            if (!res.ok) {
                const errText = await res.text();
                console.error("POST /cattle error body:", errText);
                return null;
            }
            const result = await res.json();
            console.log("POST /cattle result:", result);
            item = result.item;
        } catch (err) {
            console.error("POST /cattle fetch exception:", err);
            return null;
        }
    }
    
    // Instantly update the UI data
    if (item) {
        state.allItems.unshift(item);
    }
    return item;
}

async function apiDeleteCattle(cattleId, timestamp) {
    if (USE_LOCAL_DATA) {
        state.allItems = state.allItems.filter(i => !(i.cattleId === cattleId && i.timestamp === timestamp));
        return true;
    }
    const res = await fetch(`${API_BASE_URL}/cattle?cattleId=${encodeURIComponent(cattleId)}&timestamp=${encodeURIComponent(timestamp)}`, {
        method: "DELETE"
    });
    if (res.ok) {
        state.allItems = state.allItems.filter(i => !(i.cattleId === cattleId && i.timestamp === timestamp));
        return true;
    }
    return false;
}

async function apiUpdateCattle(data) {
    if (USE_LOCAL_DATA) {
        showToast("Updates not supported in local mode", "warning");
        return null;
    }
    try {
        const res = await fetch(`${API_BASE_URL}/cattle`, {
            method: "PUT",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify(data)
        });
        if (res.ok) {
            const json = await res.json();
            const updatedItem = json.item;
            state.allItems = state.allItems.map(i => (i.cattleId === data.cattleId && i.timestamp === data.timestamp) ? updatedItem : i);
            return updatedItem;
        }
        showToast(`Backend rejected request: ${res.status}`, "error");
        return null;
    } catch (err) {
        console.error("apiUpdateCattle network error:", err);
        showToast(`Network Error: ${err.message}`, "error");
        return null;
    }
}

// ============================================================
// Manual Alert (Bell Button)
// ============================================================
async function triggerManualAlert(item) {
    if (USE_LOCAL_DATA) {
        showToast(`Alert sent for ${item.cattleId} (local mode)`, "info");
        return;
    }
    try {
        const res = await fetch(`${API_BASE_URL}/cattle/alert`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                cattleId: item.cattleId,
                location: item.location,
                temperature: item.temperature,
                heartbeat: item.heartbeat,
                timestamp: item.timestamp,
                status: item.status
            })
        });
        if (res.ok) {
            showToast(`Alert email sent for ${item.cattleId}!`, "success");
        } else {
            showToast(`Failed to send alert for ${item.cattleId}`, "error");
        }
    } catch (err) {
        showToast(`Alert error: ${err.message}`, "error");
    }
}

// ============================================================
// CSV Fallback
// ============================================================
async function loadLocalCSV() {
    try {
        let res = await fetch("../cattle_farmlytics_dataset.csv");
        if (!res.ok) res = await fetch("cattle_farmlytics_dataset.csv");
        if (!res.ok) throw new Error("not found");
        return parseCSV(await res.text());
    } catch { return generateSampleData(); }
}

function parseCSV(text) {
    const lines = text.trim().split("\n");
    const items = [];
    for (let i = 1; i < lines.length; i++) {
        const v = lines[i].split(",").map(s => s.trim());
        if (v.length < 7) continue;
        items.push({
            cattleId: v[0], timestamp: v[1], location: v[2],
            age: parseFloat(v[3]), temperature: parseFloat(v[4]),
            heartbeat: parseFloat(v[5]), status: v[6]
        });
    }
    return items;
}

function generateSampleData() {
    const locs = ["Barn A", "Barn A - Sector 1", "Barn A - Sector 2", "Barn B", "Field North", "Field South", "Maternity Ward", "Medical Paddock", "North Pasture", "Open Pasture", "South Pasture"];
    return Array.from({ length: 500 }, (_, i) => {
        const temp = 36.5 + Math.random() * 5;
        return {
            cattleId: `CATTLE_${String(i + 1).padStart(4, "0")}`,
            timestamp: new Date(Date.now() - Math.random() * 86400000 * 70).toISOString().replace("T", " ").slice(0, 19),
            location: locs[Math.floor(Math.random() * locs.length)],
            age: Math.round(Math.random() * 14 * 100) / 100,
            temperature: Math.round(temp * 100) / 100,
            heartbeat: Math.round((40 + Math.random() * 80) * 100) / 100,
            status: temp < 39.5 ? "Healthy" : "At Risk"
        };
    });
}

// ============================================================
// Compute Stats
// ============================================================
function computeStats(items) {
    const total = items.length;
    if (!total) return null;
    const healthy = items.filter(i => i.status === "Healthy").length;
    const atRisk = total - healthy;
    const avgTemp = items.reduce((s, i) => s + i.temperature, 0) / total;
    const avgHR = items.reduce((s, i) => s + i.heartbeat, 0) / total;
    const locations = {};
    items.forEach(i => { locations[i.location] = (locations[i.location] || 0) + 1; });
    return { totalRecords: total, healthy, atRisk, avgTemperature: Math.round(avgTemp * 100) / 100, avgHeartbeat: Math.round(avgHR * 100) / 100, locationBreakdown: locations };
}

// ============================================================
// Render Stats
// ============================================================
function renderStats(stats) {
    if (!stats) return;
    state.stats = stats;
    animateNum(dom.totalRecords, stats.totalRecords);
    animateNum(dom.healthyCount, stats.healthy);
    animateNum(dom.atRiskCount, stats.atRisk);
    dom.avgTemp.textContent = `${stats.avgTemperature}°C`;
    dom.avgHeartbeat.textContent = `${stats.avgHeartbeat} bpm`;

    // Ring progress
    const healthyPct = stats.totalRecords ? (stats.healthy / stats.totalRecords) * 100 : 0;
    const riskPct = stats.totalRecords ? (stats.atRisk / stats.totalRecords) * 100 : 0;
    if (dom.ringTotal) dom.ringTotal.style.strokeDashoffset = "0";
    if (dom.ringHealthy) dom.ringHealthy.style.strokeDashoffset = String(100 - healthyPct);
    if (dom.ringRisk) dom.ringRisk.style.strokeDashoffset = String(100 - riskPct);
}

function animateNum(el, target) {
    const dur = 800, start = performance.now();
    (function upd(now) {
        const p = Math.min((now - start) / dur, 1);
        const e = 1 - Math.pow(1 - p, 3);
        el.textContent = Math.round(target * e).toLocaleString();
        if (p < 1) requestAnimationFrame(upd);
    })(start);
}

// ============================================================
// Populate Location Filter
// ============================================================
function populateLocationFilter() {
    const locs = [...new Set(state.allItems.map(i => i.location))].sort();
    dom.filterLocation.innerHTML = '<option value="">All Locations</option>' +
        locs.map(l => `<option value="${l}">${l}</option>`).join("");
}

// ============================================================
// Filter + Sort + Search
// ============================================================
function applyFilters() {
    let items = [...state.allItems];

    // Status filter
    if (state.filterStatus) items = items.filter(i => i.status === state.filterStatus);
    // Location filter
    if (state.filterLocation) items = items.filter(i => i.location === state.filterLocation);
    // Search
    if (state.searchQuery) {
        const q = state.searchQuery.toUpperCase();
        items = items.filter(i =>
            i.cattleId.toUpperCase().includes(q) ||
            i.location.toUpperCase().includes(q) ||
            i.status.toUpperCase().includes(q)
        );
    }
    // Sort
    if (state.sortCol) {
        items.sort((a, b) => {
            let va = a[state.sortCol], vb = b[state.sortCol];
            if (typeof va === "number") return state.sortDir === "asc" ? va - vb : vb - va;
            va = String(va).toLowerCase(); vb = String(vb).toLowerCase();
            return state.sortDir === "asc" ? va.localeCompare(vb) : vb.localeCompare(va);
        });
    }

    state.filteredItems = items;
    state.currentPage = 1;
    renderTable();
}

// ============================================================
// Render Table
// ============================================================
function renderTable() {
    const items = state.filteredItems;
    if (!items.length) {
        dom.tableBody.innerHTML = '<tr><td colspan="9" style="text-align:center;padding:50px;color:var(--text-muted);">No records match your filters</td></tr>';
        dom.tableInfo.textContent = "0";
        dom.footerInfo.textContent = "No records";
        dom.paginationControls.style.display = "none";
        return;
    }

    const totalPages = Math.ceil(items.length / state.pageSize);
    if (state.currentPage > totalPages) state.currentPage = totalPages;
    if (state.currentPage < 1) state.currentPage = 1;

    const startIdx = (state.currentPage - 1) * state.pageSize;
    const endIdx = startIdx + state.pageSize;
    const pageItems = items.slice(startIdx, endIdx);

    dom.tableBody.innerHTML = pageItems.map(item => {
        const isRisk = item.status !== "Healthy";
        const checked = state.selectedIds.has(`${item.cattleId}::${item.timestamp}`) ? "checked" : "";
        return `
        <tr data-id="${item.cattleId}" data-ts="${item.timestamp}">
            <td><input type="checkbox" class="row-check" data-key="${item.cattleId}::${item.timestamp}" ${checked}></td>
            <td class="cell-id">${item.cattleId}</td>
            <td>${item.timestamp}</td>
            <td>${item.location}</td>
            <td>${item.age}</td>
            <td class="cell-temp ${isRisk ? 'elevated' : 'normal'}">${item.temperature}°C</td>
            <td class="cell-hr">${item.heartbeat}</td>
            <td><span class="status-badge ${isRisk ? 'at-risk' : 'healthy'}">${item.status}</span></td>
            <td class="row-actions">
                ${isRisk ? '<button class="action-btn alert-send-btn" title="Send Alert Email" style="color:#f59e0b;"><svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9"/><path d="M13.73 21a2 2 0 0 1-3.46 0"/></svg></button>' : ''}
                <button class="action-btn view-btn" title="View details"><svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/><circle cx="12" cy="12" r="3"/></svg></button>
                <button class="action-btn delete delete-btn" title="Delete"><svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/></svg></button>
            </td>
        </tr>`;
    }).join("");

    dom.tableInfo.textContent = items.length.toLocaleString();
    dom.footerInfo.textContent = `Showing ${startIdx + 1} - ${Math.min(endIdx, items.length)} of ${items.length.toLocaleString()} latest records`;

    if (dom.paginationControls) {
        dom.paginationControls.style.display = totalPages > 1 ? "flex" : "none";
        if (dom.pageInfo) dom.pageInfo.textContent = `Page ${state.currentPage} of ${totalPages}`;
        if (dom.prevPageBtn) dom.prevPageBtn.disabled = state.currentPage === 1;
        if (dom.nextPageBtn) dom.nextPageBtn.disabled = state.currentPage === totalPages;
    }

    // Event listeners
    dom.tableBody.querySelectorAll(".view-btn").forEach(btn => {
        btn.addEventListener("click", (e) => {
            e.stopPropagation();
            const row = btn.closest("tr");
            const item = state.allItems.find(i => i.cattleId === row.dataset.id && i.timestamp === row.dataset.ts);
            if (item) openDetailModal(item);
        });
    });

    dom.tableBody.querySelectorAll(".delete-btn").forEach(btn => {
        btn.addEventListener("click", (e) => {
            e.stopPropagation();
            const row = btn.closest("tr");
            deleteSingle(row.dataset.id, row.dataset.ts);
        });
    });

    dom.tableBody.querySelectorAll(".row-check").forEach(cb => {
        cb.addEventListener("change", () => {
            if (cb.checked) state.selectedIds.add(cb.dataset.key);
            else state.selectedIds.delete(cb.dataset.key);
            updateBulkUI();
        });
    });

    dom.tableBody.querySelectorAll("tr[data-id]").forEach(row => {
        row.addEventListener("dblclick", () => {
            const item = state.allItems.find(i => i.cattleId === row.dataset.id && i.timestamp === row.dataset.ts);
            if (item) openDetailModal(item);
        });
    });

    // Alert bell buttons
    dom.tableBody.querySelectorAll(".alert-send-btn").forEach(btn => {
        btn.addEventListener("click", async (e) => {
            e.stopPropagation();
            const row = btn.closest("tr");
            const item = state.allItems.find(i => i.cattleId === row.dataset.id && i.timestamp === row.dataset.ts);
            if (item) await triggerManualAlert(item);
        });
    });
}

// ============================================================
// Selection / Bulk
// ============================================================
function updateBulkUI() {
    const count = state.selectedIds.size;
    dom.selectedCount.textContent = count;
    dom.bulkDeleteBtn.disabled = count === 0;
}

async function bulkDelete() {
    if (!state.selectedIds.size) return;
    const count = state.selectedIds.size;
    if (!confirm(`Delete ${count} selected record(s)? This cannot be undone.`)) return;

    let deleted = 0;
    for (const key of state.selectedIds) {
        const [cattleId, timestamp] = key.split("::");
        const ok = await apiDeleteCattle(cattleId, timestamp);
        if (ok) deleted++;
    }
    state.selectedIds.clear();
    updateBulkUI();
    await refreshData();
    showToast(`Deleted ${deleted} record(s)`, "success");
}

// ============================================================
// Single Delete
// ============================================================
async function deleteSingle(cattleId, timestamp) {
    if (!confirm(`Delete ${cattleId}?`)) return;
    const ok = await apiDeleteCattle(cattleId, timestamp);
    if (ok) {
        showToast(`${cattleId} deleted`, "success");
        await refreshData();
    } else {
        showToast("Delete failed", "error");
    }
}

// ============================================================
// Add Cattle
// ============================================================
function openAddModal() {
    dom.addModal.classList.add("active");
    dom.formTimestamp.value = new Date().toISOString().replace("T", " ").slice(0, 19);
    dom.statusPreview.className = "form-status-preview";
    dom.statusPreview.textContent = "Status will be computed from temperature";
}

function closeAddModal() {
    dom.addModal.classList.remove("active");
    dom.addCattleForm.reset();
}

async function handleAddCattle(e) {
    e.preventDefault();
    // Auto-generate a random cattle ID
    const autoId = "CATTLE_" + Array.from(crypto.getRandomValues(new Uint8Array(4))).map(b => b.toString(16).padStart(2, '0')).join('').toUpperCase();
    const data = {
        cattleId: autoId,
        location: document.getElementById("formLocation").value,
        age: document.getElementById("formAge").value,
        temperature: document.getElementById("formTemp").value,
        heartbeat: document.getElementById("formHeartbeat").value,
        timestamp: dom.formTimestamp.value
    };

    const item = await apiAddCattle(data);
    if (item) {
        showToast(`${data.cattleId} registered successfully`, "success");
        closeAddModal();
        await refreshData();
    } else {
        showToast("Failed to add cattle", "error");
    }
}

// ============================================================
// Edit Modal
// ============================================================
function openEditModal(cattleId, timestamp) {
    const item = state.allItems.find(i => i.cattleId === cattleId && i.timestamp === timestamp);
    if (!item) return;

    document.getElementById("editCattleId").value = item.cattleId;
    document.getElementById("editTimestamp").value = item.timestamp;
    document.getElementById("editLocation").value = item.location;
    document.getElementById("editAge").value = item.age;
    document.getElementById("editTemp").value = item.temperature;
    document.getElementById("editHeartbeat").value = item.heartbeat;
    
    document.getElementById("editStatusPreview").textContent = "Status mathematically computed on save";
    document.getElementById("editStatusPreview").className = "form-status-preview";

    dom.detailModal.classList.remove("active");
    dom.editModal.classList.add("active");
}

function closeEditModal() {
    dom.editModal.classList.remove("active");
    dom.editCattleForm.reset();
}

async function handleEditCattle(e) {
    e.preventDefault();
    const data = {
        cattleId: document.getElementById("editCattleId").value,
        timestamp: document.getElementById("editTimestamp").value,
        location: document.getElementById("editLocation").value,
        age: parseFloat(document.getElementById("editAge").value),
        temperature: parseFloat(document.getElementById("editTemp").value),
        heartbeat: parseFloat(document.getElementById("editHeartbeat").value)
    };

    const updatedItem = await apiUpdateCattle(data);
    if (updatedItem) {
        showToast(`${data.cattleId} updated successfully`, "success");
        closeEditModal();
        await refreshData();
    } else {
        showToast("Failed to update cattle", "error");
    }
}

// ============================================================
// Detail Modal
// ============================================================
function openDetailModal(item) {
    const isRisk = item.status !== "Healthy";
    const tempPct = Math.min(((item.temperature - 36) / (42 - 36)) * 100, 100);

    dom.modalTitle.textContent = `🔬 ${item.cattleId}`;
    dom.modalBody.innerHTML = `
        <div class="detail-grid">
            <div class="detail-item">
                <span class="detail-label">Status</span>
                <span class="detail-value ${isRisk ? 'risk' : 'healthy'}">${isRisk ? '🔴' : '🟢'} ${item.status}</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Location</span>
                <span class="detail-value">📍 ${item.location}</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Age</span>
                <span class="detail-value">${item.age} years</span>
            </div>
            <div class="detail-item">
                <span class="detail-label">Heartbeat</span>
                <span class="detail-value" style="color: var(--pink);">💓 ${item.heartbeat} bpm</span>
            </div>
            <div class="detail-item full">
                <span class="detail-label">Temperature</span>
                <div class="temp-bar-wrap">
                    <span class="detail-value mono" style="min-width:70px">${item.temperature}°C</span>
                    <div class="temp-bar">
                        <div class="temp-fill ${isRisk ? 'high' : 'ok'}" style="width: ${tempPct}%"></div>
                    </div>
                </div>
            </div>
            <div class="detail-item full">
                <span class="detail-label">Last Scan</span>
                <span class="detail-value mono" style="font-size:0.9rem; color: var(--text-dim);">⏱ ${item.timestamp}</span>
            </div>
        </div>
        <div class="form-actions" style="margin-top:24px; display:flex; gap:12px;">
            <button class="toolbar-btn" style="flex:1" onclick="openEditModal('${item.cattleId}','${item.timestamp}')">
                ✏️ Edit Record
            </button>
            <button class="toolbar-btn btn-danger" style="flex:1" onclick="deleteSingle('${item.cattleId}','${item.timestamp}'); document.getElementById('detailModal').classList.remove('active');">
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/></svg>
                Delete Record
            </button>
        </div>
    `;
    dom.detailModal.classList.add("active");
}

// ============================================================
// Alerts Engine
// ============================================================
function generateAlerts() {
    const alerts = [];

    state.allItems.forEach(item => {
        if (item.temperature >= 40.5) {
            alerts.push({ type: "critical", cattleId: item.cattleId, msg: `Critical temp: ${item.temperature}°C`, location: item.location, timestamp: item.timestamp });
        } else if (item.temperature >= 39.5) {
            alerts.push({ type: "warning", cattleId: item.cattleId, msg: `Elevated temp: ${item.temperature}°C`, location: item.location, timestamp: item.timestamp });
        }
        if (item.heartbeat > 100) {
            alerts.push({ type: "warning", cattleId: item.cattleId, msg: `High HR: ${item.heartbeat} bpm`, location: item.location, timestamp: item.timestamp });
        }
        if (item.heartbeat < 30) {
            alerts.push({ type: "critical", cattleId: item.cattleId, msg: `Low HR: ${item.heartbeat} bpm`, location: item.location, timestamp: item.timestamp });
        }
    });

    // Sort: critical first
    alerts.sort((a, b) => (a.type === "critical" ? -1 : 1) - (b.type === "critical" ? -1 : 1));
    state.alerts = alerts;

    const critical = alerts.filter(a => a.type === "critical").length;
    const warning = alerts.filter(a => a.type === "warning").length;

    dom.criticalAlerts.textContent = critical;
    dom.warningAlerts.textContent = warning;

    const totalAlerts = critical + warning;
    dom.alertBadge.textContent = totalAlerts;
    dom.alertBadge.classList.toggle("hidden", totalAlerts === 0);

    // Render alerts with pagination — show ALL alerts
    if (!alerts.length) {
        dom.alertsList.innerHTML = '<div class="alert-empty">✅ No alerts — all cattle healthy</div>';
        return;
    }

    renderAlertPage();
}

function renderAlertPage() {
    const alerts = state.alerts;
    const perPage = state.alertsPerPage;
    const totalPages = Math.ceil(alerts.length / perPage);
    if (state.alertPage >= totalPages) state.alertPage = totalPages - 1;
    if (state.alertPage < 0) state.alertPage = 0;

    const start = state.alertPage * perPage;
    const end = Math.min(start + perPage, alerts.length);
    const displayed = alerts.slice(start, end);

    // Render alert items into the scrollable list
    dom.alertsList.innerHTML = displayed.map(a => `
        <div class="alert-item ${a.type}" data-id="${a.cattleId}">
            <div class="alert-item-id">${a.cattleId}</div>
            <div class="alert-item-msg">${a.msg}</div>
            <div class="alert-item-meta">📍 ${a.location}</div>
        </div>
    `).join("");

    // Render pagination into the fixed footer container
    const paginationEl = document.getElementById('alertsPagination');
    if (paginationEl) {
        paginationEl.style.display = 'flex';
        paginationEl.innerHTML = `
            <button class="alert-page-btn" id="alertPrevBtn" ${state.alertPage === 0 ? 'disabled' : ''}>◀ Prev</button>
            <span class="alert-page-info">Page ${state.alertPage + 1} of ${totalPages} (${alerts.length.toLocaleString()} alerts)</span>
            <button class="alert-page-btn" id="alertNextBtn" ${state.alertPage >= totalPages - 1 ? 'disabled' : ''}>Next ▶</button>
        `;

        document.getElementById('alertPrevBtn')?.addEventListener('click', () => { state.alertPage--; renderAlertPage(); });
        document.getElementById('alertNextBtn')?.addEventListener('click', () => { state.alertPage++; renderAlertPage(); });
    }

    // Scroll alerts list to top on page change
    dom.alertsList.scrollTop = 0;

    // Wire up click-to-detail
    dom.alertsList.querySelectorAll(".alert-item").forEach(el => {
        el.addEventListener("click", () => {
            const item = state.allItems.find(i => i.cattleId === el.dataset.id);
            if (item) openDetailModal(item);
        });
    });
}

// ============================================================
// Column Sorting
// ============================================================
function setupSorting() {
    document.querySelectorAll("th.sortable").forEach(th => {
        th.addEventListener("click", () => {
            const col = th.dataset.col;
            if (state.sortCol === col) {
                state.sortDir = state.sortDir === "asc" ? "desc" : "asc";
            } else {
                state.sortCol = col;
                state.sortDir = "asc";
            }
            // Update visual
            document.querySelectorAll("th.sortable").forEach(h => h.classList.remove("asc", "desc"));
            th.classList.add(state.sortDir);
            applyFilters();
        });
    });
}

// ============================================================
// CSV Export
// ============================================================
function exportCSV() {
    const items = state.filteredItems.length ? state.filteredItems : state.allItems;
    const headers = ["cattleId", "timestamp", "location", "age", "temperature", "heartbeat", "status"];
    const csv = [headers.join(",")].concat(
        items.map(i => headers.map(h => i[h]).join(","))
    ).join("\n");

    const blob = new Blob([csv], { type: "text/csv" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `farmalytics_cattle_export_${new Date().toISOString().slice(0, 10)}.csv`;
    a.click();
    URL.revokeObjectURL(url);
    showToast(`Exported ${items.length} records`, "info");
}
// ============================================================
// Temp Preview in Add Form
// ============================================================
function setupTempPreview() {
    if (!dom.formTemp) return;
    dom.formTemp.addEventListener("input", () => {
        const val = parseFloat(dom.formTemp.value);
        if (isNaN(val)) {
            dom.statusPreview.className = "form-status-preview";
            dom.statusPreview.textContent = "Status will be computed from temperature";
            dom.tempHint.className = "form-hint";
            dom.tempHint.textContent = "Normal: 36.5 – 39.5°C";
            return;
        }
        if (val < 39.5) {
            dom.statusPreview.className = "form-status-preview healthy";
            dom.statusPreview.textContent = "🟢 Status: Healthy";
            dom.tempHint.className = "form-hint";
        } else {
            dom.statusPreview.className = "form-status-preview at-risk";
            dom.statusPreview.textContent = "🔴 Status: At Risk — Temperature elevated!";
            dom.tempHint.className = "form-hint warning";
            dom.tempHint.textContent = "⚠️ Above normal range!";
        }
    });
}

// ============================================================
// Clock
// ============================================================
function updateClock() {
    dom.sysTime.textContent = new Date().toLocaleString("en-IN", {
        day: "2-digit", month: "short", year: "numeric",
        hour: "2-digit", minute: "2-digit", second: "2-digit", hour12: false
    });
}

// ============================================================
// Refresh Data
// ============================================================
async function refreshData(preloadedStats = null) {
    let stats = preloadedStats;
    if (USE_LOCAL_DATA) {
        stats = computeStats(state.allItems);
    } else if (!stats) {
        stats = await fetchStats();
    }
    if (stats) {
        renderStats(stats);
        if (typeof window.initCharts === "function") window.initCharts(stats);
    }
    
    populateLocationFilter();
    applyFilters();
    generateAlerts();
}

// ============================================================
// Init
// ============================================================
async function init() {
    updateClock();
    setInterval(updateClock, 1000);

    // Events
    dom.searchInput.addEventListener("input", () => { state.searchQuery = dom.searchInput.value.trim(); applyFilters(); });
    dom.filterStatus.addEventListener("change", () => { state.filterStatus = dom.filterStatus.value; applyFilters(); });
    dom.filterLocation.addEventListener("change", () => { state.filterLocation = dom.filterLocation.value; applyFilters(); });
    dom.selectAll.addEventListener("change", () => {
        const checked = dom.selectAll.checked;
        state.selectedIds.clear();
        if (checked) state.filteredItems.forEach(i => state.selectedIds.add(`${i.cattleId}::${i.timestamp}`));
        dom.tableBody.querySelectorAll(".row-check").forEach(cb => { cb.checked = checked; });
        updateBulkUI();
    });
    dom.bulkDeleteBtn.addEventListener("click", bulkDelete);
    dom.addCattleBtn.addEventListener("click", openAddModal);
    dom.addModalClose.addEventListener("click", closeAddModal);
    dom.addModalCancel.addEventListener("click", closeAddModal);
    dom.addCattleForm.addEventListener("submit", handleAddCattle);
    
    dom.editModalClose.addEventListener("click", closeEditModal);
    dom.editModalCancel.addEventListener("click", closeEditModal);
    dom.editCattleForm.addEventListener("submit", handleEditCattle);

    dom.modalClose.addEventListener("click", () => dom.detailModal.classList.remove("active"));
    dom.detailModal.addEventListener("click", e => { if (e.target === dom.detailModal) dom.detailModal.classList.remove("active"); });
    dom.addModal.addEventListener("click", e => { if (e.target === dom.addModal) closeAddModal(); });
    dom.editModal.addEventListener("click", e => { if (e.target === dom.editModal) closeEditModal(); });
    dom.exportBtn.addEventListener("click", exportCSV);
    dom.alertsToggle.addEventListener("click", () => {
        dom.alertsPanel.classList.toggle("collapsed");
        dom.alertsToggle.textContent = dom.alertsPanel.classList.contains("collapsed") ? "▶" : "◀";
    });
    dom.alertBellBtn.addEventListener("click", () => {
        if (dom.alertsPanel.classList.contains("collapsed")) {
            dom.alertsPanel.classList.remove("collapsed");
            dom.alertsToggle.textContent = "◀";
        }
    });

    // Top Card Clickable Filters
    if (dom.healthyCard) {
        dom.healthyCard.addEventListener("click", () => {
            dom.filterStatus.value = "Healthy";
            state.filterStatus = "Healthy";
            applyFilters();
        });
    }
    if (dom.atRiskCard) {
        dom.atRiskCard.addEventListener("click", () => {
            dom.filterStatus.value = "At Risk";
            state.filterStatus = "At Risk";
            applyFilters();
        });
    }
    
    // Pagination
    if (dom.prevPageBtn) {
        dom.prevPageBtn.addEventListener("click", () => {
            if (state.currentPage > 1) {
                state.currentPage--;
                renderTable();
            }
        });
    }
    if (dom.nextPageBtn) {
        dom.nextPageBtn.addEventListener("click", () => {
            const totalPages = Math.ceil(state.filteredItems.length / state.pageSize);
            if (state.currentPage < totalPages) {
                state.currentPage++;
                renderTable();
            }
        });
    }

    document.addEventListener("keydown", e => {
        if (e.key === "Escape") { dom.detailModal.classList.remove("active"); closeAddModal(); }
    });

    setupSorting();
    setupTempPreview();

    try {
        let initialStats = null;
        if (USE_LOCAL_DATA) {
            state.allItems = await loadLocalCSV();
            state.hasMore = false;
        } else {
            // Fetch 500 initial items to flesh out the table, but fetch true stats securely
            const [statsData, listData] = await Promise.all([fetchStats(), fetchCattleList('all')]);
            if (statsData) initialStats = statsData;
            if (listData?.items) {
                state.allItems = listData.items;
                state.lastKey = listData.lastKey || null;
                state.lastTimestamp = listData.lastTimestamp || null;
                state.hasMore = listData.hasMore;
            }
        }
        await refreshData(initialStats);
        showToast(`${state.allItems.length.toLocaleString()} records loaded out of ${initialStats ? initialStats.totalRecords : state.allItems.length} total DB entries`, "success");

        // Fetch and render recently treated
        const treated = await fetchRecentlyTreated();
        renderRecentlyTreated(treated);

    } catch (err) {
        console.error(err);
        showToast("Failed to initialize", "error");
    }

    // ============================================================
    // Auto-Refresh Loop (every 30 seconds)
    // ============================================================
    startAutoRefresh();
}

function startAutoRefresh() {
    const countdownEl = document.getElementById('countdownText');

    // Countdown ticker
    state.countdownValue = 10;
    if (state.countdownTimer) clearInterval(state.countdownTimer);
    state.countdownTimer = setInterval(() => {
        state.countdownValue--;
        if (countdownEl) countdownEl.textContent = `${state.countdownValue}s`;
        if (state.countdownValue <= 0) state.countdownValue = 10;
    }, 1000);

    // Actual data refresh
    if (state.refreshInterval) clearInterval(state.refreshInterval);
    state.refreshInterval = setInterval(async () => {
        state.countdownValue = 10;
        if (countdownEl) countdownEl.textContent = '10s';
        try {
            const [statsData, listData] = await Promise.all([fetchStats(), fetchCattleList('all')]);
            if (listData?.items) {
                state.allItems = listData.items;
                state.lastKey = listData.lastKey || null;
                state.lastTimestamp = listData.lastTimestamp || null;
                state.hasMore = listData.hasMore;
            }
            await refreshData(statsData);

            // Update trend chart with new snapshot
            if (statsData && window.updateTrendChart) {
                window.updateTrendChart(statsData);
            }

            // Refresh recently treated panel
            const treated = await fetchRecentlyTreated();
            renderRecentlyTreated(treated);

            console.log(`[Auto-Refresh] ${new Date().toLocaleTimeString()} — data refreshed`);
        } catch (err) {
            console.error('[Auto-Refresh] Error:', err);
        }
    }, REFRESH_INTERVAL_MS);
}

async function loadMore() {
    // Disabled for pagination
}

// Make handlers globally accessible for modal button inline clicks
window.deleteSingle = deleteSingle;
window.openEditModal = openEditModal;

document.addEventListener("DOMContentLoaded", init);
