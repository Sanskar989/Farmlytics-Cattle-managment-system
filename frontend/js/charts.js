/**
 * FARMALYTICS FARM CONTROL HUB — Charts V2 (Lab Theme)
 */

Chart.defaults.color = '#4a5568';
Chart.defaults.font.family = "'Inter', sans-serif";
Chart.defaults.font.size = 11;
Chart.defaults.plugins.legend.labels.usePointStyle = true;
Chart.defaults.plugins.legend.labels.pointStyleWidth = 8;
Chart.defaults.plugins.legend.labels.padding = 14;

let statusChart = null, locationChart = null, tempChart = null, trendChart = null;

// Trend history for live line chart (last 20 snapshots)
const trendHistory = {
    labels: [],
    healthy: [],
    atRisk: []
};


const tooltipStyle = {
    backgroundColor: 'rgba(5, 8, 17, 0.95)',
    titleFont: { size: 12, weight: '600' },
    bodyFont: { size: 11 },
    padding: 10,
    cornerRadius: 8,
    borderColor: 'rgba(6, 182, 212, 0.2)',
    borderWidth: 1
};

function createStatusChart(stats) {
    const ctx = document.getElementById('statusChart');
    if (!ctx) return;
    if (statusChart) statusChart.destroy();

    statusChart = new Chart(ctx, {
        type: 'doughnut',
        data: {
            labels: ['Healthy', 'At Risk'],
            datasets: [{
                data: [stats.healthy, stats.atRisk],
                backgroundColor: ['rgba(16, 185, 129, 0.8)', 'rgba(244, 63, 94, 0.8)'],
                borderColor: ['#10b981', '#f43f5e'],
                borderWidth: 2,
                hoverOffset: 6,
                spacing: 3
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            cutout: '72%',
            plugins: {
                legend: { position: 'bottom', labels: { padding: 16, font: { size: 12, weight: '500' } } },
                tooltip: {
                    ...tooltipStyle,
                    callbacks: {
                        label: ctx => {
                            const total = ctx.dataset.data.reduce((a, b) => a + b, 0);
                            return ` ${ctx.label}: ${ctx.raw.toLocaleString()} (${((ctx.raw / total) * 100).toFixed(1)}%)`;
                        }
                    }
                }
            }
        }
    });
}

function createLocationChart(stats) {
    const ctx = document.getElementById('locationChart');
    if (!ctx || !stats.locationBreakdown) return;
    if (locationChart) locationChart.destroy();

    const labels = Object.keys(stats.locationBreakdown).sort();
    const values = labels.map(l => stats.locationBreakdown[l]);
    const colors = ['#06b6d4', '#6366f1', '#8b5cf6', '#f59e0b', '#ec4899', '#10b981'];

    locationChart = new Chart(ctx, {
        type: 'bar',
        data: {
            labels,
            datasets: [{
                label: 'Count',
                data: values,
                backgroundColor: labels.map((_, i) => colors[i % colors.length] + 'aa'),
                borderColor: labels.map((_, i) => colors[i % colors.length]),
                borderWidth: 1,
                borderRadius: 6,
                borderSkipped: false,
                maxBarThickness: 28,
                categoryPercentage: 0.8,
                barPercentage: 0.85
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false }, tooltip: tooltipStyle },
            scales: {
                x: {
                    grid: { display: false },
                    ticks: { font: { size: 10, weight: '500' }, maxRotation: 45, minRotation: 25 }
                },
                y: {
                    beginAtZero: true,
                    grid: { color: 'rgba(40, 60, 100, 0.15)', drawBorder: false },
                    ticks: { font: { size: 10 }, callback: v => v.toLocaleString() }
                }
            }
        }
    });
}

function createTempChart(stats) {
    const ctx = document.getElementById('tempChart');
    if (!ctx) return;
    if (tempChart) tempChart.destroy();

    const ranges = [
        { label: '<37°C', min: -Infinity, max: 37 },
        { label: '37-38', min: 37, max: 38 },
        { label: '38-39', min: 38, max: 39 },
        { label: '39-39.5', min: 39, max: 39.5 },
        { label: '39.5-40', min: 39.5, max: 40 },
        { label: '40-41', min: 40, max: 41 },
        { label: '>41°C', min: 41, max: Infinity }
    ];

    const bins = {};
    ranges.forEach(r => { bins[r.label] = 0; });

    const items = (typeof state !== 'undefined' && state.allItems) ? state.allItems : [];
    items.forEach(item => {
        for (const r of ranges) {
            if (item.temperature >= r.min && item.temperature < r.max) { bins[r.label]++; break; }
        }
    });

    const bgColors = [
        'rgba(6, 182, 212, 0.65)',
        'rgba(16, 185, 129, 0.65)',
        'rgba(16, 185, 129, 0.65)',
        'rgba(245, 158, 11, 0.65)',
        'rgba(249, 115, 22, 0.65)',
        'rgba(244, 63, 94, 0.65)',
        'rgba(220, 38, 38, 0.65)'
    ];

    tempChart = new Chart(ctx, {
        type: 'bar',
        data: {
            labels: ranges.map(r => r.label),
            datasets: [{
                label: 'Count',
                data: ranges.map(r => bins[r.label]),
                backgroundColor: bgColors,
                borderColor: bgColors.map(c => c.replace('0.65', '1')),
                borderWidth: 1,
                borderRadius: 5,
                borderSkipped: false
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
                legend: { display: false },
                tooltip: {
                    ...tooltipStyle,
                    callbacks: {
                        title: ctx => `Temp: ${ctx[0].label}`,
                        label: ctx => ` ${ctx.raw.toLocaleString()} cattle`
                    }
                }
            },
            scales: {
                x: { grid: { display: false }, ticks: { font: { size: 10, weight: '500' }, maxRotation: 45 } },
                y: {
                    beginAtZero: true,
                    grid: { color: 'rgba(40, 60, 100, 0.15)', drawBorder: false },
                    ticks: { font: { size: 10 }, callback: v => v.toLocaleString() }
                }
            }
        }
    });
}

function createTrendChart(stats) {
    const ctx = document.getElementById('trendChart');
    if (!ctx) return;

    // Push initial data point
    const now = new Date();
    const label = now.getHours().toString().padStart(2,'0') + ':' + now.getMinutes().toString().padStart(2,'0') + ':' + now.getSeconds().toString().padStart(2,'0');
    trendHistory.labels.push(label);
    trendHistory.healthy.push(stats.healthy);
    trendHistory.atRisk.push(stats.atRisk);

    if (trendChart) trendChart.destroy();

    trendChart = new Chart(ctx, {
        type: 'line',
        data: {
            labels: trendHistory.labels,
            datasets: [
                {
                    label: 'Healthy',
                    data: trendHistory.healthy,
                    borderColor: '#10b981',
                    backgroundColor: 'rgba(16, 185, 129, 0.1)',
                    fill: true,
                    tension: 0.4,
                    borderWidth: 2,
                    pointRadius: 3,
                    pointBackgroundColor: '#10b981'
                },
                {
                    label: 'At Risk',
                    data: trendHistory.atRisk,
                    borderColor: '#f43f5e',
                    backgroundColor: 'rgba(244, 63, 94, 0.1)',
                    fill: true,
                    tension: 0.4,
                    borderWidth: 2,
                    pointRadius: 3,
                    pointBackgroundColor: '#f43f5e'
                }
            ]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            animation: { duration: 600 },
            plugins: {
                legend: { position: 'bottom', labels: { padding: 12, font: { size: 11, weight: '500' } } },
                tooltip: tooltipStyle
            },
            scales: {
                x: { grid: { display: false }, ticks: { font: { size: 9 }, maxTicksLimit: 10 } },
                y: {
                    beginAtZero: true,
                    grid: { color: 'rgba(40, 60, 100, 0.15)', drawBorder: false },
                    ticks: { font: { size: 10 }, callback: v => v.toLocaleString() }
                }
            }
        }
    });
}

// Called by app.js on each auto-refresh cycle
window.updateTrendChart = function(stats) {
    if (!stats) return;

    const now = new Date();
    const label = now.getHours().toString().padStart(2,'0') + ':' + now.getMinutes().toString().padStart(2,'0') + ':' + now.getSeconds().toString().padStart(2,'0');

    trendHistory.labels.push(label);
    trendHistory.healthy.push(stats.healthy);
    trendHistory.atRisk.push(stats.atRisk);

    // Keep only last 20 snapshots
    if (trendHistory.labels.length > 20) {
        trendHistory.labels.shift();
        trendHistory.healthy.shift();
        trendHistory.atRisk.shift();
    }

    if (trendChart) {
        trendChart.data.labels = trendHistory.labels;
        trendChart.data.datasets[0].data = trendHistory.healthy;
        trendChart.data.datasets[1].data = trendHistory.atRisk;
        trendChart.update('active');
    } else {
        createTrendChart(stats);
    }
};

window.initCharts = function(stats) {
    if (!stats) return;
    createStatusChart(stats);
    createLocationChart(stats);
    createTempChart(stats);
    createTrendChart(stats);
};
