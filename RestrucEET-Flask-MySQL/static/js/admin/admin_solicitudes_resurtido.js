// 1. RENOVACIÓN DE SESIÓN
async function renovarSesion() {
    const refreshToken = localStorage.getItem('refresh_token');
    if (!refreshToken) return;
    try {
        const response = await fetch('/api/refresh', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ refresh_token: refreshToken })
        });
        if (response.ok) {
            const data = await response.json();
            localStorage.setItem('access_token', data.access_token);
        }
    } catch (error) {
        console.error("Error renovando sesión");
    }
}
setInterval(renovarSesion, 10 * 60 * 1000);
document.addEventListener("DOMContentLoaded", renovarSesion);

// 2. DECISIONES DE RESURTIDO (Desde formulario individual)
function enviarDecision(order_id, tipo, solicitud_id) {
    const comentario = document.getElementById('comentario') ? document.getElementById('comentario').value : "Aprobado";

    if (tipo !== 'reapertura_caja' && (!comentario || comentario.trim() === "")) {
        alert("⚠️ Por favor, ingresa un comentario indicando el motivo de la decisión.");
        return;
    }

    if (!solicitud_id || solicitud_id === "" || solicitud_id === "None") {
        alert("❌ Error: No hay una solicitud pendiente vinculada a este pedido.");
        return;
    }

    const confirmacion = tipo === 'cierre_parcial' 
        ? "¿Confirmas habilitar el CIERRE PARCIAL? El operador solo podrá finalizar y pesar."
        : "¿Confirmas habilitar el RESURTIDO? El operador podrá seguir escaneando productos.";

    if(!confirm(confirmacion)) return;

    fetch(`/admin/autorizar_resurtido/${order_id}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ 
            solicitud_id: solicitud_id,
            comentario: comentario,
            tipo_decision: tipo 
        })
    })
    .then(response => {
        if (response.redirected && response.url.includes('/login')) {
            window.location.href = '/login';
            return;
        }
        if (!response.ok) throw new Error('Error en el servidor');
        return response.json();
    })
    .then(data => {
        if(data) {
            // Recargamos en lugar de redirigir para evitar parpadeos extraños si ya estamos en la página
            location.reload(); 
        }
    })
    .catch(err => alert("Error: " + err.message));
}

// 3. APROBACIÓN RÁPIDA DESDE LA TABLA 
function aprobarSolicitud(solicitud_id, status_solicitado) {
    
    // Cambiamos el alert() por un confirm estándar del navegador (para evitar aprobaciones accidentales)
    if(!confirm('¿Estás seguro de que deseas APROBAR esta solicitud operativa?')) return;

    let decision = 'cambio_status';
    if (status_solicitado == 99) {
        decision = 'reapertura_caja';
    }

    fetch("/admin/aprobar_solicitud", {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({ 
            solicitud_id: solicitud_id, 
            tipo_decision: decision 
        })
    })
    .then(response => {
        if (response.redirected && response.url.includes('/login')) {
            window.location.href = '/login';
            return;
        }
        if (!response.ok) throw new Error("Error en el servidor");
        return response.json();
    })
    .then(res => {
        if(res && res.success) location.reload();
        else if(res) alert("Error: " + (res.error || "desconocido"));
    })
    .catch(err => alert("Error: " + err.message));
}

function autorizarResurtido(order_id) {
    window.location.href = `/admin/autorizar_resurtido/${order_id}`;
}

// 4. MAGIA UI/UX: ANIMACIONES Y BUSCADOR
document.addEventListener("DOMContentLoaded", () => {
    
    // A. Animaciones en Cascada (UI)
    const uiElements = document.querySelectorAll('.animate-ui');
    uiElements.forEach(el => el.classList.add('animate-in'));

    const tableRows = document.querySelectorAll('.animate-row');
    tableRows.forEach((row) => {
        const index = row.style.getPropertyValue('--anim-order') || 0;
        row.style.animationDelay = `${index * 0.08}s`;
        row.classList.add('animate-in');
    });

    // B. Lógica Visual de la Barra de Búsqueda
    const searchInput = document.querySelector('input[name="q"]');
    const searchContainer = document.querySelector('.search-bar');

    if(searchInput) {
        if(searchContainer) {
            searchInput.addEventListener('focus', () => {
                searchContainer.style.transform = 'scale(1.02)';
                searchContainer.style.transition = 'transform 0.3s ease, box-shadow 0.3s ease';
            });
            searchInput.addEventListener('blur', () => {
                searchContainer.style.transform = 'scale(1)';
            });
        }

        // C. Filtro Local en la Tabla
        const tables = document.querySelectorAll('table');
        searchInput.addEventListener('keyup', function(e) {
            const term = e.target.value.toLowerCase();
            tables.forEach(table => {
                const rows = table.querySelectorAll('tbody tr');
                rows.forEach(row => {
                    const text = row.textContent.toLowerCase();
                    if (row.cells.length > 1) {
                        row.style.display = text.includes(term) ? '' : 'none';
                        // Reiniciamos animación para evitar parpadeos visuales feos al filtrar
                        row.style.animation = 'none'; 
                    }
                });
            });
        });
    }
});