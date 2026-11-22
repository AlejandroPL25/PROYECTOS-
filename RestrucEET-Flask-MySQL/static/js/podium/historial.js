// Variable global para almacenar los datos crudos del servidor
let historialCompleto = [];

document.addEventListener('DOMContentLoaded', () => {
    cargarHistorialDesdeServidor();

    const periodSelect = document.getElementById('periodSelect');
    if (periodSelect) {
        periodSelect.addEventListener('change', (e) => {
            filtrarYMostrarTabla(e.target.value);
        });
    }
});

/**
 * Petición al backend para obtener todo el universo de registros
 */
async function cargarHistorialDesdeServidor() {
    const tableBody = document.getElementById('history-rows');
    if (tableBody) {
        tableBody.innerHTML = `<tr><td colspan="4" class="text-center py-4 text-muted">Cargando historial...</td></tr>`;
    }

    const rutaBackend = '/operador/historial'; // Asegura que coincida con tu blueprint

    try {
        const response = await fetch(rutaBackend);

        if (!response.ok) {
            throw new Error(`Error de servidor (Status: ${response.status})`);
        }

        historialCompleto = await response.json();
        
        // 1. Poblado dinámico del SELECT basado en los datos reales de la DB
        inicializarSelectorPeriodos(historialCompleto);

    } catch (error) {
        console.error("❌ Hubo un problema al cargar el historial:", error);
        if (tableBody) {
            tableBody.innerHTML = `<tr><td colspan="4" class="text-center py-4 text-danger">Error al cargar los datos del servidor.</td></tr>`;
        }
    }
}

/**
 * Extrae los periodos únicos de los datos y llena el elemento <select>
 */
function inicializarSelectorPeriodos(datos) {
    const select = document.getElementById('periodSelect');
    if (!select) return;

    select.innerHTML = '';

    if (!datos || datos.length === 0) {
        const option = document.createElement('option');
        option.textContent = "No hay periodos disponibles";
        select.appendChild(option);
        filtrarYMostrarTabla("");
        return;
    }

    // Mapear combinaciones únicas de inicio y fin para evitar duplicados en el menú
    const periodosUnicos = [];
    const mapeoControl = new Set();

    datos.forEach(item => {
        const llave = `${item.periodo_inicio}|${item.periodo_fin}`;
        if (!mapeoControl.has(llave)) {
            mapeoControl.add(llave);
            periodosUnicos.push({
                inicio: item.periodo_inicio,
                fin: item.periodo_fin,
                llave: llave
            });
        }
    });

    const meses = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];

    // Formatear las opciones del Select (Ej: "15 Jun 2026 al 14 Jul 2026")
    periodosUnicos.forEach(p => {
        const dateIn = new Date(p.inicio + 'T00:00:00');
        const dateOut = new Date(p.fin + 'T00:00:00');

        const label = `${dateIn.getDate()} ${meses[dateIn.getMonth()]} ${dateIn.getFullYear()} al ${dateOut.getDate()} ${meses[dateOut.getMonth()]} ${dateOut.getFullYear()}`;

        const option = document.createElement('option');
        option.value = p.llave;
        option.textContent = label;
        select.appendChild(option);
    });

    // Mostrar por defecto el primer periodo de la lista (el más reciente debido al ORDER BY del SP)
    if (periodosUnicos.length > 0) {
        filtrarYMostrarTabla(periodosUnicos[0].llave);
    }
}

/**
 * Filtra el array global y actualiza el DOM de la tabla
 */
function filtrarYMostrarTabla(periodoLlave) {
    const tableBody = document.getElementById('history-rows');
    if (!tableBody) return;

    tableBody.innerHTML = '';

    if (!periodoLlave) {
        tableBody.innerHTML = `<tr><td colspan="4" class="text-center py-4 text-muted">No hay registros para mostrar.</td></tr>`;
        return;
    }

    const [fechaInicio, fechaFin] = periodoLlave.split('|');

    // Filtrar únicamente los renglones correspondientes a las fechas seleccionadas
    const registrosFiltrados = historialCompleto.filter(item => 
        item.periodo_inicio === fechaInicio && item.periodo_fin === fechaFin
    );

    if (registrosFiltrados.length === 0) {
        tableBody.innerHTML = `<tr><td colspan="4" class="text-center py-4 text-muted">No hay registros para este periodo.</td></tr>`;
        return;
    }

    // Ordenar internamente en el frontend por puntaje del periodo (de mayor a menor)
    registrosFiltrados.sort((a, b) => b.puntaje_periodo - a.puntaje_periodo);

    // Inyectar renglones
    registrosFiltrados.forEach((item, index) => {
        const row = document.createElement('tr');
        row.className = 'table-row-animate';

        const posicion = index + 1;
        const nombreCompleto = `${item.nombre ?? ''} ${item.apellido ?? ''}`.trim();

        row.innerHTML = `
            <td class="ps-4 fw-bold text-muted">${posicion}</td>
            <td>
                <div class="d-flex align-items-center gap-3">
                    <span class="avatar-icon shadow-sm">👤</span>
                    <span class="fw-semibold text-dark">${nombreCompleto}</span>
                </div>
            </td>
            <td class="text-center text-secondary font-monospace">${Number(item.puntaje_periodo).toFixed(0)} pts</td>
            <td class="text-end pe-4 fw-bold text-primary fs-5">${Number(item.puntaje_acumulado).toFixed(0)} pts</td>
        `;

        tableBody.appendChild(row);
    });

    // Ejecutar animación de cascada visual
    setTimeout(() => {
        const rows = document.querySelectorAll('.table-row-animate');
        rows.forEach((row, index) => {
            setTimeout(() => {
                row.classList.add('reveal');
            }, index * 60);
        });
    }, 50);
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