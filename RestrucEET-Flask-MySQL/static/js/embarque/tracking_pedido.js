// Diccionario de textos amigables para mostrar al usuario
const DESCRIPCION_AMIGABLE = {
    'surtiendo': 'Surtiendo',
    'pendiente': 'Surtido',      // Ajuste: pendiente = Surtido
    'en curso': 'Empacando',     // Ajuste: en curso = Empacando
    'surtido': 'Empacado',       // Ajuste: surtido = Empacado
    'empacado': 'Empacado',
    'en camino': 'En camino',
    'en_camino': 'En camino',
    'entregado': 'Entregado',
    'cancelado': 'Cancelado',
    'con incidencia': 'Con incidencia',
    'incidencia': 'Con incidencia',
    'desconocido': 'Desconocido',
    'sin registros': 'Sin registros'
};

const NOMBRE_PAQUETERIA = {
    'almex': 'Almex',
    'estafeta': 'Estafeta',
    'local': 'Entrega local'
};

// Mismo formato que el panel de vendedores: dd/mm/aaaa hh:mm.
function formatearFechaHora(fecha) {
    if (!fecha) return null;

    // El backend ya manda formateadas las fechas locales (fechaUltimoMovimiento).
    if (/^\d{2}\/\d{2}\/\d{4}/.test(fecha)) return fecha;

    const partes = String(fecha).trim().replace('T', ' ').split(' ');
    const [anio, mes, dia] = (partes[0] || '').split('-');
    if (!anio || !mes || !dia) return null;

    const hora = (partes[1] || '').slice(0, 5);
    return hora ? `${dia}/${mes}/${anio} ${hora}` : `${dia}/${mes}/${anio}`;
}

function formatearStatus(status) {
    const clave = (status || '').toLowerCase().trim();

    if (DESCRIPCION_AMIGABLE[clave]) {
        return DESCRIPCION_AMIGABLE[clave];
    }

    return clave
        .replace(/_/g, ' ')
        .replace(/\b\w/g, letra => letra.toUpperCase());
}

document.getElementById('searchForm').addEventListener('submit', async function(e) {
    e.preventDefault();

    const termino = document.getElementById('orden_surtido').value.trim();
    const errorAlert = document.getElementById('searchError');
    const btnText = document.getElementById('btnText');
    const btnSpinner = document.getElementById('btnSpinner');

    if (!termino) return;

    errorAlert.classList.add('d-none');
    btnText.innerText = "Buscando...";
    btnSpinner.classList.remove('d-none');

    try {
        // Ahora consultamos /buscar/, que decide internamente si hay
        // 1 guía (regresa tracking directo), varias (regresa lista),
        // o ninguna (cae a la lógica original: local / 404).
        const urlApi = `/api/tracking/buscar/${termino}`;
        const respuesta = await fetch(urlApi);
        const datos = await respuesta.json();

        if (!respuesta.ok || !datos.success) {
            throw new Error(datos.message || 'No se encontró ninguna orden con ese número.');
        }

        // Caso: varias guías asociadas -> mostramos lista para elegir
        if (datos.multiple) {
            mostrarListaGuias(datos.guias, datos.orden_surtido, termino);
            return;
        }

        // Caso: una sola guía (o envío local) -> tracking directo
        mostrarResultadoTracking(datos, termino);

    } catch (error) {
        console.error("Hubo un error al consultar la API:", error);
        errorAlert.innerText = error.message || "No se encontró ninguna orden con ese número.";
        errorAlert.classList.remove('d-none');
    } finally {
        btnText.innerText = "Buscar";
        btnSpinner.classList.add('d-none');
    }
});

function mostrarListaGuias(guias, ordenSurtido, terminoBusqueda) {
    const container = document.getElementById('guiaListContainer');
    container.innerHTML = '';

    guias.forEach(g => {
        const nombrePaqueteria = NOMBRE_PAQUETERIA[g.paqueteria] || g.paqueteria || 'Paquetería';
        const facturaTexto = g.factura ? ` · Factura ${g.factura}` : '';

        const item = document.createElement('button');
        item.type = 'button';
        item.className = 'list-group-item list-group-item-action d-flex justify-content-between align-items-center py-3';
        item.innerHTML = `
            <span>
                <i class="bi bi-truck me-2 text-primary"></i>
                <span class="fw-semibold font-monospace">${g.guia}</span>
                <span class="text-muted small d-block ms-4">${nombrePaqueteria}${facturaTexto}</span>
            </span>
            <i class="bi bi-chevron-right text-muted"></i>
        `;
        item.addEventListener('click', () => rastrearGuiaSeleccionada(g.guia, ordenSurtido));
        container.appendChild(item);
    });

    document.getElementById('section-search').classList.add('d-none');
    document.getElementById('section-guia-list').classList.remove('d-none');
}

async function rastrearGuiaSeleccionada(guia, ordenSurtido) {
    try {
        const respuesta = await fetch(`/api/tracking/${guia}`);
        const datos = await respuesta.json();

        if (!respuesta.ok || !datos.success || !datos.data || datos.data.descriptionEvent === "Sin registros") {
            throw new Error(datos.message || 'El número de guía no existe o aún no tiene movimientos.');
        }

        document.getElementById('section-guia-list').classList.add('d-none');
        mostrarResultadoTracking(datos, ordenSurtido);

    } catch (error) {
        console.error("Error al rastrear la guía seleccionada:", error);
        alert(error.message || "No se pudo obtener el rastreo de esa guía.");
    }
}

function mostrarResultadoTracking(datos, ordenReferencia) {
    if (!datos.data || datos.data.descriptionEvent === "Sin registros") {
        throw new Error('El número de guía no existe o aún no tiene movimientos.');
    }

    const ultimoEvento = datos.data;
    const trackingReal = datos.TrackingNumber;

    document.getElementById('lbl-os').innerText = `ORDEN #${ordenReferencia} (Guía: ${trackingReal})`;

    const badgePaqueteria = document.getElementById('lbl-paqueteria');
    const textPaqueteria = document.getElementById('text-paqueteria');
    
    // Asume que tu backend envía 'proveedor' o 'paqueteria' en la raíz de 'datos'
    const proveedorRaw = datos.proveedor || datos.paqueteria || ultimoEvento.paqueteria || null;

    // Mientras el pedido sigue en piso (Surtiendo / Surtido / Empacando /
    // Empacado) nadie le ha asignado paquetería todavía: el backend responde
    // paqueteria_asignada=false y no mostramos ningún badge, en vez de
    // pintar "Entrega local" por defecto.
    if (datos.paqueteria_asignada === false) {
        badgePaqueteria.hidden = true;
    } else if (proveedorRaw) {
        // Usamos tu diccionario NOMBRE_PAQUETERIA si está definido, si no, usamos el texto crudo
        const proveedorLegible = NOMBRE_PAQUETERIA[proveedorRaw.toLowerCase()] || proveedorRaw.toUpperCase();
        textPaqueteria.innerText = proveedorLegible;
        badgePaqueteria.hidden = false;
    } else {
        badgePaqueteria.hidden = true; // Lo ocultamos si no hay dato
    }

    // El destino viene de la dirección de envío de la orden (datos.destino).
    // officeLocation solo aplica cuando la paquetería lo reporta, y ninguno de
    // los endpoints que consumimos lo trae, por eso siempre caía en
    // "Ubicación no disponible".
    let destinoTexto = datos.destino || ultimoEvento.destino || "Ubicación no disponible";
    if (ultimoEvento.officeLocation && ultimoEvento.officeLocation.officeCity) {
        destinoTexto = `${ultimoEvento.officeLocation.officeCity}, ${ultimoEvento.officeLocation.officeState || ""}`;
    }
    document.getElementById('lbl-destino').innerText = destinoTexto;

    const fechaCruda = ultimoEvento.dateLastEvent || "";
    const fechaLimpia = fechaCruda.split('T')[0] || "En Tránsito";
    document.getElementById('lbl-fecha-entrega').innerText = fechaLimpia;

    // Usamos statusDetalle (texto crudo del ENUM) cuando existe -es
    // el caso de pedidos locales-, y si no, caemos de vuelta al
    // descriptionEvent homologado (caso Estafeta/Almex).
    const descripcionCruda = ultimoEvento.statusDetalle || ultimoEvento.descriptionEvent || "";
    const descripcionHomologada = descripcionCruda.toLowerCase().trim();
    let estadoTraducido = "Surtiendo";

    document.getElementById('lbl-cliente').innerText = "Cliente de RestrucEET Logística";

    if (descripcionHomologada.includes('pendiente')) {
        estadoTraducido = 'Surtido';
    } else if (descripcionHomologada.includes('en curso')) {
        estadoTraducido = 'Empacando';
    } else if (descripcionHomologada.includes('surtido')) {
        estadoTraducido = 'Empacado';
    } else if (descripcionHomologada.includes('empacado')) {
        estadoTraducido = 'Empacado';
    } else if (descripcionHomologada.includes('surtiendo')) {
        estadoTraducido = 'Surtiendo';
    } else if (descripcionHomologada === 'en_camino' || descripcionHomologada === 'en camino' || descripcionHomologada === 'enviado') {
        estadoTraducido = 'En camino';
    } else if (descripcionHomologada === 'entregado') {
        estadoTraducido = 'Entregado';
        const referencia = ultimoEvento.referenceEvent || "";
        if (referencia.toLowerCase().includes('recibio')) {
            document.getElementById('lbl-cliente').innerText = referencia.toUpperCase();
        }
    } else if (descripcionHomologada === 'cancelado') {
        estadoTraducido = 'Cancelado';
    }

    ajustarStepper(estadoTraducido);

    // Fecha y hora en que se selló el estado actual. Para pedidos locales la
    // manda ya formateada el backend (fechaUltimoMovimiento); para paqueterías
    // se usa la fecha del último evento reportado.
    const fechaMovimiento = formatearFechaHora(
        ultimoEvento.fechaUltimoMovimiento || ultimoEvento.dateLastEvent
    );
    const sufijoFecha = fechaMovimiento ? ` · ${fechaMovimiento}` : '';

    document.getElementById('lbl-status-desc').innerText =
        `Último movimiento: ${formatearStatus(descripcionCruda)}${sufijoFecha}`;

    document.getElementById('section-search').classList.add('d-none');
    document.getElementById('section-guia-list').classList.add('d-none');
    document.getElementById('section-tracking').classList.remove('d-none');
}

function ajustarStepper(status) {
    const steps = [1, 2, 3, 4, 5, 6];
    steps.forEach(s => {
        document.getElementById(`step-${s}`).classList.remove('completed', 'active', 'cancelado-icon');
    });

    const progressBar = document.getElementById('progressBar');
    const titulo = document.getElementById('lbl-status-titulo');
    const desc = document.getElementById('lbl-status-desc');

    progressBar.classList.remove('cancelado');

    if (status === 'Surtiendo') {
        document.getElementById('step-1').classList.add('active');
        progressBar.style.setProperty('--step-progress', '0%');
        titulo.innerText = "Estado Actual: Surtiendo pedido";
        desc.innerText = "Nuestro equipo se encuentra recolectando los artículos de tu orden.";
    }
    else if (status === 'Surtido') {
        document.getElementById('step-1').classList.add('completed');
        document.getElementById('step-2').classList.add('active');
        progressBar.style.setProperty('--step-progress', '20%');
        titulo.innerText = "Estado Actual: Pedido Surtido";
        desc.innerText = "Todos los artículos han sido recolectados y están listos para pasar a empaque.";
    }
    else if (status === 'Empacando') {
        document.getElementById('step-1').classList.add('completed');
        document.getElementById('step-2').classList.add('completed');
        document.getElementById('step-3').classList.add('active');
        progressBar.style.setProperty('--step-progress', '40%');
        titulo.innerText = "Estado Actual: Empacando";
        desc.innerText = "Estamos empaquetando cuidadosamente tu pedido para protegerlo durante el viaje.";
    }
    else if (status === 'Empacado') {
        document.getElementById('step-1').classList.add('completed');
        document.getElementById('step-2').classList.add('completed');
        document.getElementById('step-3').classList.add('completed');
        document.getElementById('step-4').classList.add('active');
        progressBar.style.setProperty('--step-progress', '60%');
        titulo.innerText = "Estado Actual: Pedido Empacado";
        desc.innerText = "La orden está 100% empacada, etiquetada y esperando la recolección de paquetería.";
    }
    else if (status === 'En camino') {
        document.getElementById('step-1').classList.add('completed');
        document.getElementById('step-2').classList.add('completed');
        document.getElementById('step-3').classList.add('completed');
        document.getElementById('step-4').classList.add('completed');
        document.getElementById('step-5').classList.add('active');
        progressBar.style.setProperty('--step-progress', '80%');
        titulo.innerText = "Estado Actual: En camino";
        desc.innerText = "¡El pedido está en camino! La paquetería lo ha recolectado y se encuentra en tránsito.";
    }
    else if (status === 'Entregado') {
        steps.forEach(s => document.getElementById(`step-${s}`).classList.add('completed'));
        progressBar.style.setProperty('--step-progress', '100%');
        titulo.innerText = "Estado Actual: Entregado Exitosamente";
        desc.innerText = "El pedido ha llegado a su destino final y fue entregado exitosamente al cliente.";
    }
    else if (status === 'Cancelado') {
        document.getElementById('step-1').classList.add('completed');
        document.getElementById('step-2').classList.add('cancelado-icon');
        progressBar.classList.add('cancelado');
        progressBar.style.setProperty('--step-progress', '20%'); 
        titulo.innerText = "Estado Actual: Pedido Cancelado";
        desc.innerText = "Este pedido fue cancelado y no continuará su proceso de entrega.";
    }
}

function regresarBusqueda() {
    document.getElementById('orden_surtido').value = '';
    document.getElementById('section-tracking').classList.add('d-none');
    document.getElementById('section-guia-list').classList.add('d-none');
    document.getElementById('section-search').classList.remove('d-none');
}