// ==========================================
// 1. RENOVACIÓN DE SESIÓN (Sin Jinja)
// ==========================================
async function renovarSesion() {
    const refreshToken = localStorage.getItem('refresh_token');
    if (!refreshToken) return;
    try {
        // Usamos la ruta estática real en lugar de url_for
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

// ==========================================
// 2. PROTECCIÓN DE SALIDA DE PESTAÑA
// ==========================================
let salidaAutorizada = false;

document.querySelectorAll('form').forEach(form => {
    form.addEventListener('submit', function() {
        salidaAutorizada = true;
    });
});

document.querySelectorAll('.btn-salida').forEach(btn => {
    btn.addEventListener('click', function() {
        salidaAutorizada = true;
    });
});

window.addEventListener('beforeunload', function (e) {
    if (!salidaAutorizada) {
        e.preventDefault();
        e.returnValue = ''; 
    }
});

// ==========================================
// 3. DECISIONES DE RESURTIDO (Recibe solicitud_id como parámetro)
// ==========================================
function enviarDecision(order_id, tipo, solicitud_id) {
    const comentario = document.getElementById('comentario').value;

    if (!comentario || comentario.trim() === "") {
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

    // Construimos la URL con el order_id usando Template Literals de JS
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
        if (!response.ok) throw new Error('Error en el servidor');
        return response.json();
    })
    .then(data => {
        alert('✅ Éxito: Decisión registrada.');
        window.location.href = '/admin/solicitudes_resurtido';
    })
    .catch(err => alert("Error: " + err.message));
}

// ==========================================
// 4. APROBACIÓN DESDE LA TABLA 
// ==========================================
function aprobarSolicitud(solicitud_id, status_solicitado) {
    
    // Determinamos la acción basados en el número de status
    let decision = 'cambio_status';
    if (status_solicitado == 99) {
        decision = 'reapertura_caja';
    }

    // Ruta directa
    fetch("/admin/aprobar_solicitud", {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({ 
            solicitud_id: solicitud_id, 
            tipo_decision: decision 
        })
    })
    .then(r => {
        if (!r.ok) throw new Error("Error en el servidor");
        return r.json();
    })
    .then(res => {
        if(res.success) location.reload();
        else alert("Error: " + (res.error || "desconocido"));
    })
    .catch(err => alert("Error: " + err.message));
}

function autorizarResurtido(order_id) {
    window.location.href = `/admin/autorizar_resurtido/${order_id}`;
}