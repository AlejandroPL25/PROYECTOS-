const labels = chartData.labels;
const tipo = chartData.tipo;
const ctx = document.getElementById('mainChart').getContext('2d');

// Helper para crear degradados
function getGradient(ctx, colorStart, colorEnd) {
    const gradient = ctx.createLinearGradient(0, 0, 0, 400);
    gradient.addColorStop(0, colorStart);
    gradient.addColorStop(1, colorEnd);
    return gradient;
}

const colorBlue = getGradient(ctx, 'rgba(13, 110, 253, 0.9)', 'rgba(13, 110, 253, 0.4)');
const colorGreen = getGradient(ctx, 'rgba(25, 135, 84, 0.9)', 'rgba(25, 135, 84, 0.4)');
const colorRed = getGradient(ctx, 'rgba(220, 53, 69, 0.9)', 'rgba(220, 53, 69, 0.4)');

if (tipo === "eficiencia") {
    new Chart(ctx, {
        type: 'bar',
        data: {
            labels: labels,
            datasets: [{
                label: "Horas Promedio por Pedido",
                data: chartData.promedios,
                backgroundColor: colorBlue,
                borderWidth: 0,
                borderRadius: 8,
                barPercentage: 0.6
            }]
        },
        options: chartOptions()
    });

} else if (tipo === "volumen") {
    new Chart(ctx, {
        type: 'bar',
        data: {
            labels: labels,
            datasets: [{
                label: "Pedidos Empacados y Terminados",
                data: chartData.totales,
                backgroundColor: colorGreen,
                borderWidth: 0,
                borderRadius: 8,
                barPercentage: 0.6
            }]
        },
        options: chartOptions()
    });

} else if (tipo === "desglose_cajas") {
    new Chart(ctx, {
        type: 'bar',
        data: {
            labels: labels,
            datasets: [
                {
                    label: "1 Caja (Accesorios pequeños)",
                    data: chartData.bultos_1,
                    backgroundColor: 'rgba(13, 202, 240, 0.85)',
                    borderRadius: { topLeft: 0, topRight: 0, bottomLeft: 6, bottomRight: 6 }
                },
                {
                    label: "2 a 3 Cajas/Pallets (Medianos)",
                    data: chartData.bultos_2_3,
                    backgroundColor: 'rgba(255, 193, 7, 0.85)',
                    borderRadius: 0
                },
                {
                    label: "4 o más (Sillas/Volumen grande)",
                    data: chartData.bultos_4_mas,
                    backgroundColor: 'rgba(220, 53, 69, 0.85)',
                    borderRadius: { topLeft: 6, topRight: 6, bottomLeft: 0, bottomRight: 0 }
                }
            ]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
                legend: { position: 'top' },
                tooltip: { mode: 'index', intersect: false }
            },
            scales: {
                x: { stacked: true, grid: { display: false } },
                y: { stacked: true, beginAtZero: true }
            }
        }
    });

} else if (tipo === "incidencias_operador") {
    new Chart(ctx, {
        type: 'bar',
        data: {
            labels: labels,
            datasets: [{
                label: "Total de Errores/Incidencias",
                data: chartData.incidencias,
                backgroundColor: colorRed,
                borderRadius: 8,
                barPercentage: 0.7
            }]
        },
        options: {
            ...chartOptions(),
            indexAxis: 'y',
            onClick: (event, elements, chart) => handleChartClick(event, elements, chart) // <--- Agrega esto
        }
    });

} else if (tipo === "incidencias_tipo" || tipo === "incidencias_area") {
    new Chart(ctx, {
        type: 'doughnut',
        data: {
            labels: labels,
            datasets: [{
                data: chartData.incidencias,
                borderWidth: 0,
                hoverOffset: 20,
                backgroundColor: ['#dc3545', '#ffc107', '#0dcaf0', '#20c997', '#0d6efd', '#6f42c1']
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            onClick: (event, elements, chart) => handleChartClick(event, elements, chart),
            cutout: '70%',
            plugins: {
                legend: {
                    position: 'right',
                    labels: { usePointStyle: true, padding: 25, font: { size: 14 } }
                }
            }
        }
    });
}

function chartOptions() {
    return {
        responsive: true,
        maintainAspectRatio: false,
        // Animación súper suave y lenta
        animation: {
            duration: 2000, // Tardan 2 segundos enteros en dibujarse
            easing: 'easeOutQuart' 
        },
        plugins: {
            legend: { display: true, position: 'top' }
        },
        scales: {
            y: { beginAtZero: true, grid: { color: '#f0f0f0' }, border: { dash: [4, 4] } },
            x: { grid: { display: false } }
        }
    };
}

// POP-UP (Drill-down con Paginación)

// Esta variable guarda qué rebanada/barra se clicó, para que al cambiar de página recordemos de qué estamos hablando.
let estadoModal = { tipo: null, etiqueta: null, inicio: null, fin: null, operador_id: null };

function handleChartClick(event, elements, chart) {
    if (!elements.length) return;
    if (!chartData.tipo.includes('incidencias')) return;

    const elementIndex = elements[0].index;
    const etiqueta = chart.data.labels[elementIndex];
    
    // Guardar el estado actual
    estadoModal = {
        tipo: chartData.tipo,
        etiqueta: etiqueta,
        inicio: chartData.inicio,
        fin: chartData.fin,
        operador_id: chartData.operador_id
    };

    // Inicializar Modal
    const modalEl = document.getElementById('modalDetalleGrafica');
    const modal = bootstrap.Modal.getInstance(modalEl) || new bootstrap.Modal(modalEl);
    
    document.getElementById('modalDetalleTitle').innerText = `Detalle: ${etiqueta}`;
    
    const colDinamica = document.getElementById('columnaDinamica');
    if (chartData.tipo === 'incidencias_tipo') colDinamica.innerText = 'Operador Involucrado';
    else colDinamica.innerText = 'Tipo de Error';

    modal.show();
    
    // Cargar la primera página
    cargarPaginaDetalles(1);
}

function cargarPaginaDetalles(page) {
    document.getElementById('loadingDetalles').classList.remove('d-none');
    document.getElementById('tablaDetalles').classList.add('d-none');
    document.getElementById('paginacionDetalles').classList.add('d-none');

    fetch('/admin/api/detalle_grafica', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ ...estadoModal, page: page })
    })
    .then(res => res.json())
    .then(data => {
        document.getElementById('loadingDetalles').classList.add('d-none');
        document.getElementById('tablaDetalles').classList.remove('d-none');
        
        const tbody = document.getElementById('bodyDetalles');
        
        if(data.success && data.data.length > 0) {
            tbody.innerHTML = data.data.map(row => `
                <tr>
                    <td class="ps-4 fw-bold text-primary">#${row.orden_surtido}</td>
                    <td><span class="badge bg-secondary">${estadoModal.tipo === 'incidencias_tipo' ? row.operador : row.tipo}</span></td>
                    <td class="small text-muted text-wrap" style="max-width: 300px;">${row.descripcion}</td>
                    <td class="small">${row.fecha}</td>
                </tr>
            `).join('');

            renderizarPaginacion(data.current_page, data.total_pages);
        } else {
            tbody.innerHTML = `<tr><td colspan="4" class="text-center text-muted py-5"><i class="bi bi-inbox fs-2 d-block mb-2"></i>No hay detalles disponibles</td></tr>`;
        }
    })
    .catch(err => console.error(err));
}

function renderizarPaginacion(actual, total) {
    if (total <= 1) return; // Ocultamos los botones si todo cabe en la primera página

    const ul = document.getElementById('ulPaginacion');
    ul.innerHTML = '';
    document.getElementById('paginacionDetalles').classList.remove('d-none');

    // Botón "Anterior"
    ul.innerHTML += `
        <li class="page-item ${actual === 1 ? 'disabled' : ''}">
            <button class="page-link" onclick="cargarPaginaDetalles(${actual - 1})">&laquo;</button>
        </li>
    `;

    // Botones de número
    for (let i = 1; i <= total; i++) {
        ul.innerHTML += `
            <li class="page-item ${i === actual ? 'active' : ''}">
                <button class="page-link" onclick="cargarPaginaDetalles(${i})">${i}</button>
            </li>
        `;
    }

    // Botón "Siguiente"
    ul.innerHTML += `
        <li class="page-item ${actual === total ? 'disabled' : ''}">
            <button class="page-link" onclick="cargarPaginaDetalles(${actual + 1})">&raquo;</button>
        </li>
    `;
}

document.addEventListener("DOMContentLoaded", () => {
    const uiElements = document.querySelectorAll('.card, .report-selector, .alert');
    
    uiElements.forEach((el, index) => {
        el.classList.add('animate-ui');
        
        // CAMBIOS: 
        // 1. Duración aumentada a 0.9s (casi un segundo para aparecer)
        // 2. Retraso aumentado a 0.2s (más tiempo de espera entre cada tarjeta)
        el.style.animation = `simpleFade 0.9s cubic-bezier(0.25, 0.8, 0.25, 1) ${index * 0.2}s forwards`;
    });
});