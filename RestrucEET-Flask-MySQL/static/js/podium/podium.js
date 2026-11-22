function initializeLeaderboard(data) {
    if (!data || data.length === 0) return;

    // Función para formatear números con comas (Ej: 1,500)
    const formatNumber = (num) => new Intl.NumberFormat('en-US').format(num);

    const normalized = data.map(item => ({
        name: `${item.nombre ?? ''} ${item.apellido ?? ''}`.trim(),
        score: item.puntaje_total ?? 0,
        avatar: '👤'
    }));

    // 1. ASIGNAR DATOS AL PODIO (SOLO EL GANADOR)
    const winner = normalized[0];

    const nameEl = document.getElementById('winner-name');
    const scoreEl = document.getElementById('winner-score');

    if (nameEl) nameEl.textContent = winner.name;
    if (scoreEl) scoreEl.textContent = formatNumber(winner.score);

    // 2. GENERAR TABLA CON TODOS LOS PARTICIPANTES
    const tableBody = document.getElementById('leaderboard-rows');

    if (tableBody) {
        tableBody.innerHTML = '';

        normalized.forEach((player, index) => {
            const position = index + 1;

            let badgeClass = 'rank-other';
            let rankDisplay = position;

            // Asignar colores y emojis a los top 3
            if (position === 1) {
                badgeClass = 'rank-1';
                rankDisplay = '🥇';
            } else if (position === 2) {
                badgeClass = 'rank-2';
                rankDisplay = '🥈';
            } else if (position === 3) {
                badgeClass = 'rank-3';
                rankDisplay = '🥉';
            }

            const row = document.createElement('tr');
            row.className = 'table-row-animate';

            row.innerHTML = `
                <td class="ps-3 ps-md-4">
                    <span class="rank-badge ${badgeClass} shadow-sm">${rankDisplay}</span>
                </td>
                <td>
                    <div class="d-flex align-items-center gap-3">
                        <div class="bg-light rounded-circle d-flex align-items-center justify-content-center border shadow-sm" style="width: 40px; height: 40px; font-size: 1.2rem;">
                            ${player.avatar}
                        </div>
                        <span class="fw-bold text-dark" style="font-size: 1.05rem;">${player.name}</span>
                    </div>
                </td>
                <td class="text-end pe-3 pe-md-4 fw-black text-primary" style="font-size: 1.1rem;">
                    ${formatNumber(player.score)} <span class="text-muted fs-7 fw-normal">pts</span>
                </td>
            `;

            tableBody.appendChild(row);
        });
    }

    // 3. ANIMACIONES
    setTimeout(() => {
        const podium = document.getElementById('first-place-podium');
        if (podium) podium.classList.add('reveal');
    }, 100);

    setTimeout(() => {
        const rows = document.querySelectorAll('.table-row-animate');
        rows.forEach((row, index) => {
            setTimeout(() => {
                row.classList.add('reveal');
            }, index * 100); // Animación en cascada más rápida
        });
    }, 600);

    setTimeout(() => {
        triggerConfettiCelebration();
    }, 800);
}

function triggerConfettiCelebration() {
    const duration = 3500;
    const end = Date.now() + duration;

    (function frame() {
        confetti({
            particleCount: 4,
            angle: 60,
            spread: 55,
            origin: { x: 0, y: 0.8 },
            colors: ['#ffc107', '#17a2b8', '#ffffff', '#e2e3e5']
        });

        confetti({
            particleCount: 4,
            angle: 120,
            spread: 55,
            origin: { x: 1, y: 0.8 },
            colors: ['#ffc107', '#17a2b8', '#ffffff', '#e2e3e5']
        });

        if (Date.now() < end) {
            requestAnimationFrame(frame);
        }
    })();
}

// FETCH BACKEND (Sin cambios lógicos, solo estéticos en caso de error)
async function loadData() {
    const rutaBackend = '/operador/podium';

    try {
        const response = await fetch(rutaBackend);
        if (!response.ok) throw new Error(`Error de servidor (Status: ${response.status})`);
        
        const realData = await response.json();
        initializeLeaderboard(realData);

    } catch (error) {
        console.error("❌ Hubo un problema al cargar los datos del podio:", error);
        const nameEl = document.getElementById('winner-name');
        if (nameEl) {
            nameEl.textContent = "Datos no disponibles";
            nameEl.className = "fw-bold mb-1 text-danger";
        }
        const podium = document.getElementById('first-place-podium');
        if (podium) podium.classList.add('reveal');
    }
}

if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', loadData);
} else {
    loadData();
}

// ==========================================
// LÓGICA DE MODO OSCURO / CLARO
// ==========================================
document.addEventListener('DOMContentLoaded', () => {
    const themeToggleBtn = document.getElementById('theme-toggle');
    const themeIcon = document.getElementById('theme-icon');
    const body = document.body;

    // 1. Revisar si ya hay un tema guardado en el navegador
    const currentTheme = localStorage.getItem('theme');
    if (currentTheme === 'dark') {
        body.classList.add('dark-mode');
        themeIcon.classList.replace('bi-moon-fill', 'bi-sun-fill');
        themeIcon.classList.add('text-warning'); // Sol amarillo
    }

    // 2. Evento de clic en el botón
    if (themeToggleBtn) {
        themeToggleBtn.addEventListener('click', () => {
            body.classList.toggle('dark-mode');
            
            if (body.classList.contains('dark-mode')) {
                // Cambiar a Oscuro
                localStorage.setItem('theme', 'dark');
                themeIcon.classList.replace('bi-moon-fill', 'bi-sun-fill');
                themeIcon.classList.add('text-warning');
            } else {
                // Cambiar a Claro
                localStorage.setItem('theme', 'light');
                themeIcon.classList.replace('bi-sun-fill', 'bi-moon-fill');
                themeIcon.classList.remove('text-warning');
            }
        });
    }
});